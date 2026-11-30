import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:lucena/data/services/voice_release_service.dart';

/// A `liberarVoz` e o R2 em memória (contrato voz-r2): [publish] monta o
/// pacote de cada lição com as falas concatenadas e o manifesto do capítulo;
/// [release] devolve as URLs e [get] serve os objetos. Falhas sob pedido.
class FakeVoiceServer implements VoiceReleaseSource, VoiceObjectDownload {
  static const host = 'https://r2.teste';

  final objects = <String, Uint8List>{};
  final _releases = <String, VoiceRelease>{};

  /// URLs que caem sem internet.
  final failing = <String>{};

  /// URLs vencidas (403) sempre; [expireOnce], só no primeiro pedido.
  final expired = <String>{};
  final expireOnce = <String>{};

  /// URLs que só respondem quando o teste completa o [Completer].
  final holds = <String, Completer<void>>{};

  /// Erro qualquer (fora do contrato) da `liberarVoz`.
  Object? releaseError;

  /// O tipo de falha da `liberarVoz` (ex.: `denied`); nulo, libera.
  String? releaseFailure;

  /// As URLs pedidas, na ordem.
  final requests = <String>[];
  var releases = 0;

  static String sha(List<int> bytes) => sha256.convert(bytes).toString();

  /// Publica o capítulo: [lessons] é lição → (chave → bytes da fala), na
  /// ordem. [lineSha] troca o hash publicado de uma chave (fala corrompida).
  /// Devolve a URL do pacote de cada lição.
  Map<String, String> publish(
    String chapter,
    Map<String, Map<String, List<int>>> lessons, {
    String language = 'pt',
    String voice = 'viktor',
    Map<String, String> lineSha = const {},
    int version = 1,
    int format = 2,
    Object? kbps = 24,
  }) {
    final packs = <String, String>{};
    final lessonUrls = <String, String>{};
    final manifestLessons = <Map<String, Object?>>[];
    for (final MapEntry(key: lesson, value: lines) in lessons.entries) {
      final pack = <int>[];
      final falas = <Map<String, Object?>>[];
      for (final MapEntry(:key, :value) in lines.entries) {
        falas.add({
          'chave': key,
          'off': pack.length,
          'len': value.length,
          'sha256': lineSha[key] ?? sha(value),
          'ms': 1000 + value.length,
          'palavras': [
            [0, 300, 'Fala'],
            [300, 700, key],
          ],
        });
        pack.addAll(value);
      }
      final packSha = sha(pack);
      final url = '$host/voz/$language/$voice/pacotes/$packSha.ogg';
      objects[url] = Uint8List.fromList(pack);
      packs[packSha] = url;
      lessonUrls[lesson] = url;
      manifestLessons.add({
        'licao': lesson,
        'pacote': {'sha256': packSha, 'bytes': pack.length},
        'falas': falas,
      });
    }
    final manifest = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'formato': format,
          'capitulo': chapter,
          'idioma': language,
          'voz': voice,
          'kbps': ?kbps,
          'licoes': manifestLessons,
        }),
      ),
    );
    final manifestSha = sha(manifest);
    final url = '$host/voz/$language/$voice/capitulos/$chapter.$manifestSha';
    objects[url] = manifest;
    _releases['$language/$voice/$chapter'] = (
      version: version,
      bytes: [
        for (final l in manifestLessons) (l['pacote']! as Map)['bytes'] as int,
      ].fold(0, (a, b) => a + b),
      manifest: (sha256: manifestSha, bytes: manifest.length, url: url),
      packs: packs,
    );
    return lessonUrls;
  }

  @override
  Future<VoiceRelease> release({
    required String chapter,
    required String language,
    required String voice,
  }) async {
    releases++;
    if (releaseError case final error?) throw error;
    if (releaseFailure case final kind?) throw VoicePackException(kind);
    final release = _releases['$language/$voice/$chapter'];
    if (release == null) throw const VoicePackException('unavailable');
    return release;
  }

  @override
  Future<Uint8List> get(String url, {required int limit}) async {
    requests.add(url);
    if (holds[url] case final hold?) await hold.future;
    if (failing.contains(url)) throw const VoicePackException('network');
    if (expired.contains(url) || expireOnce.remove(url)) {
      throw const VoicePackException('expired');
    }
    final bytes = objects[url];
    if (bytes == null) throw const VoicePackException('unavailable');
    if (bytes.length > limit) throw const VoicePackException('corrupt');
    return bytes;
  }
}
