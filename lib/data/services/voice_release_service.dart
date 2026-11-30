import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Falha de download da voz (o repositório traduz para o estado da tela).
class VoicePackException implements Exception {
  const VoicePackException(this.kind);

  /// `network`, `corrupt`, `storage`, `unavailable`, `denied` (sem direito
  /// ao capítulo), `unsupported` (manifesto de formato mais novo) ou
  /// `expired` (URL pré-assinada vencida: a instalação pede outra à
  /// `liberarVoz` uma vez e, se vencer de novo, falha como `network`).
  final String kind;

  @override
  String toString() => 'VoicePackException($kind)';
}

/// O que a `liberarVoz` devolve para um capítulo (contrato voz-r2, seção
/// Function): o manifesto e os pacotes por SHA-256, com URLs pré-assinadas de
/// 15 minutos.
typedef VoiceRelease = ({
  int version,
  int bytes,
  ({String sha256, int bytes, String url}) manifest,
  Map<String, String> packs,
});

final _sha = RegExp(r'^[0-9a-f]{64}$');

/// Lê a saída da `liberarVoz`; formato fora do contrato lança `corrupt`.
VoiceRelease parseVoiceRelease(Object? data) {
  const corrupt = VoicePackException('corrupt');
  bool url(Object? u) =>
      u is String && (u.startsWith('https://') || u.startsWith('http://'));
  if (data is! Map) throw corrupt;
  final manifest = data['manifesto'];
  final packs = data['pacotes'];
  if (manifest is! Map ||
      manifest['sha256'] is! String ||
      !_sha.hasMatch(manifest['sha256'] as String) ||
      manifest['bytes'] is! int ||
      !url(manifest['url']) ||
      packs is! Map) {
    throw corrupt;
  }
  final out = <String, String>{};
  for (final MapEntry(:key, :value) in packs.entries) {
    if (key is! String || !_sha.hasMatch(key) || !url(value)) throw corrupt;
    out[key] = value as String;
  }
  return (
    version: data['versao'] is int ? data['versao'] as int : 0,
    bytes: data['bytes'] is int ? data['bytes'] as int : 0,
    manifest: (
      sha256: manifest['sha256'] as String,
      bytes: manifest['bytes'] as int,
      url: manifest['url'] as String,
    ),
    packs: out,
  );
}

/// Quem libera a voz de um capítulo (a `onCall` `liberarVoz` no app; um
/// fake no teste). Lança [VoicePackException].
abstract interface class VoiceReleaseSource {
  Future<VoiceRelease> release({
    required String chapter,
    required String language,
    required String voice,
  });
}

/// O download de uma URL liberada. Lança [VoicePackException]; acima de
/// [limit] bytes é `corrupt`.
abstract interface class VoiceObjectDownload {
  Future<Uint8List> get(String url, {required int limit});
}

/// O download por HTTP (o mesmo `package:http` do resto do app).
class HttpVoiceObjectDownload implements VoiceObjectDownload {
  HttpVoiceObjectDownload({
    http.Client? client,
    this.timeout = const Duration(seconds: 60),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  @override
  Future<Uint8List> get(String url, {required int limit}) async {
    final http.Response response;
    try {
      response = await _client.get(Uri.parse(url)).timeout(timeout);
    } on SocketException {
      throw const VoicePackException('network');
    } on TimeoutException {
      throw const VoicePackException('network');
    } on http.ClientException {
      throw const VoicePackException('network');
    } on FormatException {
      throw const VoicePackException('corrupt');
    }
    // 403: a URL de 15 min venceu; a instalação pede outra à Function.
    if (response.statusCode == 403) {
      throw const VoicePackException('expired');
    }
    if (response.statusCode == 404) {
      throw const VoicePackException('unavailable');
    }
    if (response.statusCode != 200) {
      throw const VoicePackException('network');
    }
    if (response.bodyBytes.length > limit) {
      throw const VoicePackException('corrupt');
    }
    return response.bodyBytes;
  }
}
