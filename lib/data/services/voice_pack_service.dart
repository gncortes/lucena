import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../../domain/models/lesson_video.dart';
import 'voice_release_service.dart';

export 'voice_release_service.dart';

/// O áudio da fala é achado pela chave (`sha1(idioma \n voz \n texto)[:16]`,
/// `LessonVideoConverter.audioKey`): `audio/<idioma>/<voz>/<chave>.opus`.
/// Nada fora disso é aceito.
bool isVoiceAudioPath(String path) => _audioPath.hasMatch(path);

final _audioPath = RegExp(
  r'^audio/([a-z]{2}(?:_[A-Z]{2})?)/([a-z0-9_-]+)/([0-9a-f]{16})\.opus$',
);
final _sha = RegExp(r'^[0-9a-f]{64}$');
final _key = RegExp(r'^[0-9a-f]{16}$');

/// Uma fala do manifesto: onde ela está dentro do pacote da lição.
typedef VoiceLine = ({
  String key,
  int off,
  int len,
  String sha256,
  VoiceClip? clip,
});

/// Uma lição do manifesto: o pacote (as falas concatenadas) e as falas.
typedef VoiceLesson = ({
  String id,
  String packSha,
  int packBytes,
  List<VoiceLine> lines,
});

/// O manifesto do capítulo (formato 2, contrato voz-r2).
typedef VoiceManifest = ({
  String chapter,
  String language,
  String voice,
  List<VoiceLesson> lessons,
});

/// Baixa, corta e guarda a voz dos capítulos (formato 2, contrato voz-r2).
///
/// No disco (`<suporte>/voz/`):
/// - `fala/<idioma>/<voz>/<chave>.opus`: uma fala por chave, sem versão
///   (texto igual, áudio igual: capítulos dividem falas);
/// - `capitulos/<idioma>.<voz>.<capítulo>.json`: o manifesto instalado, a
///   marca de pronto; `.pendente` enquanto baixa (protege as falas já
///   cortadas da coleta, para retomar);
/// - `pacotes/<sha256>.ogg`: o pacote de uma lição, só até ser cortado.
///
/// Tudo é escrito em `.part` e renomeado depois de conferido pelo SHA-256.
class VoicePackService {
  VoicePackService({
    required this.source,
    required this.objects,
    required this.directory,
    this.freeBytes,
  });

  final VoiceReleaseSource source;
  final VoiceObjectDownload objects;
  final Future<Directory> Function() directory;

  /// O espaço livre no disco da pasta (nulo: não se sabe, baixa sem checar).
  final Future<int?> Function(String path)? freeBytes;

  /// A folga sobre os `bytes` da liberação antes de baixar (10%).
  static const spaceMargin = 1.1;

  /// Falas em uso por um tocador (`idioma/voz/chave` → quantos seguram): a
  /// coleta não as apaga, mesmo fora de toda marca, até serem soltas.
  final _held = <String, int>{};

  static const maxManifestBytes = 1 << 20;
  static const maxPackBytes = 64 << 20;
  static final _id = RegExp(r'^[a-zA-Z0-9_.-]+$');

  /// Instalações em andamento neste processo: a coleta não mexe em pacotes
  /// nem em `.part` enquanto houver uma.
  var _installing = 0;

  Future<Directory> _root() async =>
      Directory('${(await directory()).path}/voz');

  Future<File> _marker(String language, String voice, String chapter) async =>
      File('${(await _root()).path}/capitulos/$language.$voice.$chapter.json');

  Future<File> _pending(String language, String voice, String chapter) async =>
      File('${(await _marker(language, voice, chapter)).path}.pendente');

  Future<File> _line(String language, String voice, String key) async =>
      File('${(await _root()).path}/fala/$language/$voice/$key.opus');

  Future<File> _pack(String sha) async =>
      File('${(await _root()).path}/pacotes/$sha.ogg');

  void _checkIds(String language, String voice, String chapter) {
    for (final id in [language, voice, chapter]) {
      if (!_id.hasMatch(id) || id.startsWith('.')) {
        throw ArgumentError.value(id, 'id');
      }
    }
  }

  /// Lê um manifesto; fora do contrato (ou de outro capítulo) é `corrupt`.
  static VoiceManifest parseManifest(
    Uint8List raw, {
    String? chapter,
    String? language,
    String? voice,
  }) {
    const corrupt = VoicePackException('corrupt');
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(raw));
    } on FormatException {
      throw corrupt;
    }
    // Formato mais novo que o app: tentar de novo não resolve, só atualizar.
    if (json is Map && json['formato'] is int && (json['formato'] as int) > 2) {
      throw const VoicePackException('unsupported');
    }
    if (json is! Map ||
        json['formato'] != 2 ||
        json['capitulo'] is! String ||
        json['idioma'] is! String ||
        json['voz'] is! String ||
        json['licoes'] is! List ||
        (chapter != null && json['capitulo'] != chapter) ||
        (language != null && json['idioma'] != language) ||
        (voice != null && json['voz'] != voice)) {
      throw corrupt;
    }
    final lessons = <VoiceLesson>[];
    for (final l in json['licoes'] as List) {
      if (l is! Map ||
          l['licao'] is! String ||
          l['pacote'] is! Map ||
          l['falas'] is! List) {
        throw corrupt;
      }
      final pack = l['pacote'] as Map;
      final packSha = pack['sha256'];
      final packBytes = pack['bytes'];
      if (packSha is! String ||
          !_sha.hasMatch(packSha) ||
          packBytes is! int ||
          packBytes <= 0 ||
          packBytes > maxPackBytes) {
        throw corrupt;
      }
      final lines = <VoiceLine>[];
      for (final f in l['falas'] as List) {
        if (f is! Map) throw corrupt;
        final key = f['chave'], off = f['off'], len = f['len'];
        final sha = f['sha256'];
        if (key is! String ||
            !_key.hasMatch(key) ||
            off is! int ||
            len is! int ||
            off < 0 ||
            len <= 0 ||
            off + len > packBytes ||
            sha is! String ||
            !_sha.hasMatch(sha)) {
          throw corrupt;
        }
        lines.add((
          key: key,
          off: off,
          len: len,
          sha256: sha,
          clip: _clip(f['ms'], f['palavras']),
        ));
      }
      lessons.add((
        id: l['licao'] as String,
        packSha: packSha,
        packBytes: packBytes,
        lines: lines,
      ));
    }
    return (
      chapter: json['capitulo'] as String,
      language: json['idioma'] as String,
      voice: json['voz'] as String,
      lessons: lessons,
    );
  }

  /// Os tempos da fala: `ms` e `palavras` como `[ini, fim, texto]`. Sem `ms`,
  /// nulo (a fala toca com o tempo estimado); palavra fora do formato sai.
  static VoiceClip? _clip(Object? ms, Object? words) {
    if (ms is! num || ms <= 0) return null;
    return VoiceClip(
      length: Duration(milliseconds: ms.round()),
      words: [
        if (words is List)
          for (final w in words)
            if (w is List &&
                w.length == 3 &&
                w[0] is num &&
                w[1] is num &&
                w[2] is String)
              (
                text: w[2] as String,
                from: Duration(milliseconds: (w[0] as num).round()),
                to: Duration(milliseconds: (w[1] as num).round()),
              ),
      ],
    );
  }

  Future<VoiceManifest?> _read(File marker) async {
    try {
      if (!await marker.exists()) return null;
      return parseManifest(await marker.readAsBytes());
    } on VoicePackException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  /// A fala está no disco com o tamanho do manifesto; com [verify], também
  /// com o SHA-256 (leitura local: arquivo do mesmo tamanho e outro conteúdo,
  /// como outro bitrate ou estragado, conta como faltando).
  Future<bool> _hasLine(
    String language,
    String voice,
    VoiceLine line, {
    bool verify = false,
  }) async {
    final file = await _line(language, voice, line.key);
    if (!await file.exists() || await file.length() != line.len) return false;
    if (!verify) return true;
    return sha256.convert(await file.readAsBytes()).toString() == line.sha256;
  }

  Future<bool> _complete(VoiceManifest manifest, {bool verify = false}) async {
    for (final lesson in manifest.lessons) {
      for (final line in lesson.lines) {
        if (!await _hasLine(
          manifest.language,
          manifest.voice,
          line,
          verify: verify,
        )) {
          return false;
        }
      }
    }
    return true;
  }

  /// O manifesto que o capítulo tem no aparelho: a marca de pronto ou, no
  /// meio do download, a pendente.
  Future<VoiceManifest?> _current(
    String language,
    String voice,
    String chapter,
  ) async =>
      await _read(await _marker(language, voice, chapter)) ??
      await _read(await _pending(language, voice, chapter));

  /// O capítulo está completo no aparelho: a marca gravada e cada fala com o
  /// tamanho do manifesto (o hash foi conferido ao cortar).
  Future<bool> installed(String language, String voice, String chapter) async {
    _checkIds(language, voice, chapter);
    final manifest = await _read(await _marker(language, voice, chapter));
    return manifest != null && await _complete(manifest);
  }

  /// Os capítulos com voz no aparelho para [language] e [voice]: com a marca
  /// de pronto ou só com a pendente (download interrompido ou abandonado,
  /// que a arrumação também pode tirar).
  Future<Set<String>> chapters(String language, String voice) async {
    final dir = Directory('${(await _root()).path}/capitulos');
    if (!await dir.exists()) return {};
    final prefix = '$language.$voice.';
    String? chapter(String name) {
      if (!name.startsWith(prefix)) return null;
      for (final suffix in ['.json', '.json.pendente']) {
        if (name.endsWith(suffix)) {
          return name.substring(prefix.length, name.length - suffix.length);
        }
      }
      return null;
    }

    return {
      await for (final e in dir.list())
        if (e is File) ?chapter(e.uri.pathSegments.last),
    };
  }

  /// As falas da lição [lessonId] estão todas no disco (cortadas e
  /// conferidas), mesmo com o resto do capítulo ainda baixando: a aula dela
  /// já pode tocar.
  Future<bool> lessonReady(
    String language,
    String voice,
    String chapter,
    String lessonId,
  ) async {
    _checkIds(language, voice, chapter);
    final manifest = await _current(language, voice, chapter);
    if (manifest == null) return false;
    for (final lesson in manifest.lessons) {
      if (lesson.id != lessonId) continue;
      for (final line in lesson.lines) {
        if (!await _hasLine(language, voice, line)) return false;
      }
      return true;
    }
    return false;
  }

  /// Baixa (ou atualiza) a voz do capítulo pela `liberarVoz`: confere o
  /// espaço livre, o manifesto, baixa por lição ([firstLesson] primeiro) só o
  /// pacote das lições com falas faltando (ou com outro SHA-256), corta e
  /// confere cada fala, apaga o pacote e grava a marca no fim. Com a marca do
  /// mesmo manifesto e tudo no lugar, não baixa nada. URL vencida (403) pede
  /// outra liberação uma vez. [progress] recebe (lições prontas, total).
  /// Lança [VoicePackException].
  Future<void> install(
    String language,
    String voice,
    String chapter, {
    String? firstLesson,
    void Function(int done, int total)? progress,
  }) async {
    _checkIds(language, voice, chapter);
    _installing++;
    try {
      await _install(language, voice, chapter, firstLesson, progress);
    } on FileSystemException catch (error) {
      if ([28, 112].contains(error.osError?.errorCode)) {
        throw const VoicePackException('storage');
      }
      rethrow;
    } finally {
      _installing--;
    }
    await collect();
  }

  Future<void> _install(
    String language,
    String voice,
    String chapter,
    String? firstLesson,
    void Function(int done, int total)? progress,
  ) async {
    Future<VoiceRelease> fresh() =>
        source.release(chapter: chapter, language: language, voice: voice);
    var release = await fresh();
    // URL de 15 min vencida no meio (403): pede outra liberação uma vez por
    // objeto; vencida de novo é rede.
    Future<Uint8List> get(String Function(VoiceRelease) url, int limit) async {
      try {
        return await objects.get(url(release), limit: limit);
      } on VoicePackException catch (error) {
        if (error.kind != 'expired') rethrow;
      }
      release = await fresh();
      try {
        return await objects.get(url(release), limit: limit);
      } on VoicePackException catch (error) {
        if (error.kind == 'expired') {
          throw const VoicePackException('network');
        }
        rethrow;
      }
    }

    final marker = await _marker(language, voice, chapter);
    if (await marker.exists() &&
        sha256.convert(await marker.readAsBytes()).toString() ==
            release.manifest.sha256) {
      final current = await _read(marker);
      if (current != null && await _complete(current, verify: true)) return;
    }
    // Sem espaço para o capítulo (com folga): falha antes de gravar nada.
    final space = freeBytes;
    if (space != null && release.bytes > 0) {
      final free = await space((await directory()).path);
      if (free != null && free < release.bytes * spaceMargin) {
        throw const VoicePackException('storage');
      }
    }
    final raw = await get((r) => r.manifest.url, maxManifestBytes);
    if (raw.length != release.manifest.bytes ||
        sha256.convert(raw).toString() != release.manifest.sha256) {
      throw const VoicePackException('corrupt');
    }
    final manifest = parseManifest(
      raw,
      chapter: chapter,
      language: language,
      voice: voice,
    );
    // A marca pendente cita as falas já cortadas: a coleta não as apaga e o
    // download interrompido recomeça da lição que faltou.
    final pending = await _pending(language, voice, chapter);
    await _writeAtomic(pending, raw);

    final lessons = [
      ...manifest.lessons.where((l) => l.id == firstLesson),
      ...manifest.lessons.where((l) => l.id != firstLesson),
    ];
    var done = 0;
    progress?.call(done, lessons.length);
    for (final lesson in lessons) {
      final missing = [
        for (final line in lesson.lines)
          if (!await _hasLine(language, voice, line, verify: true)) line,
      ];
      if (missing.isNotEmpty) {
        final pack = await _fetchPack(
          lesson,
          (limit) => get((r) {
            final url = r.packs[lesson.packSha];
            if (url == null) throw const VoicePackException('corrupt');
            return url;
          }, limit),
        );
        for (final line in missing) {
          final bytes = Uint8List.sublistView(
            pack,
            line.off,
            line.off + line.len,
          );
          if (sha256.convert(bytes).toString() != line.sha256) {
            throw const VoicePackException('corrupt');
          }
          await _writeAtomic(await _line(language, voice, line.key), bytes);
        }
        final file = await _pack(lesson.packSha);
        if (await file.exists()) await file.delete();
      }
      progress?.call(++done, lessons.length);
    }
    await _writeAtomic(marker, raw);
    if (await pending.exists()) await pending.delete();
  }

  /// O pacote da lição: o que ficou no disco de uma tentativa interrompida,
  /// se confere; senão, baixado pela URL liberada.
  Future<Uint8List> _fetchPack(
    VoiceLesson lesson,
    Future<Uint8List> Function(int limit) download,
  ) async {
    final file = await _pack(lesson.packSha);
    if (await file.exists() && await file.length() == lesson.packBytes) {
      final kept = await file.readAsBytes();
      if (sha256.convert(kept).toString() == lesson.packSha) return kept;
    }
    final bytes = await download(maxPackBytes);
    if (bytes.length != lesson.packBytes ||
        sha256.convert(bytes).toString() != lesson.packSha) {
      throw const VoicePackException('corrupt');
    }
    await _writeAtomic(file, bytes);
    return bytes;
  }

  Future<void> _writeAtomic(File file, List<int> bytes) async {
    await file.parent.create(recursive: true);
    final part = File('${file.path}.part');
    await part.writeAsBytes(bytes, flush: true);
    await part.rename(file.path);
  }

  /// Os tempos de cada fala do capítulo, pela chave do áudio: todas com o
  /// capítulo instalado; no meio do download, só as que já estão no disco
  /// (a lição pronta toca antes das outras). Fala sem `ms` fica de fora
  /// (tempo estimado).
  Future<Map<String, VoiceClip>> clips(
    String language,
    String voice,
    String chapter,
  ) async {
    _checkIds(language, voice, chapter);
    final manifest = await _current(language, voice, chapter);
    if (manifest == null) return const {};
    final whole = await installed(language, voice, chapter);
    return {
      for (final lesson in manifest.lessons)
        for (final line in lesson.lines)
          if (whole || await _hasLine(language, voice, line))
            line.key: ?line.clip,
    };
  }

  /// O caminho no disco do áudio `audio/<idioma>/<voz>/<chave>.opus` de uma
  /// fala que o manifesto do capítulo (pronto ou pendente) cita, ou nulo se
  /// não está lá.
  Future<String?> chapterFile(String chapter, String path) async {
    final match = _audioPath.firstMatch(path);
    if (match == null) return null;
    final (language, voice, key) = (match[1]!, match[2]!, match[3]!);
    _checkIds(language, voice, chapter);
    final manifest = await _current(language, voice, chapter);
    final line = manifest?.lessons
        .expand((l) => l.lines)
        .where((l) => l.key == key)
        .firstOrNull;
    if (line == null || !await _hasLine(language, voice, line)) return null;
    return (await _line(language, voice, key)).path;
  }

  /// O caminho no disco do áudio `audio/<idioma>/<voz>/<chave>.opus`, ou
  /// nulo se não está lá.
  Future<String?> file(String path) async {
    final match = _audioPath.firstMatch(path);
    if (match == null) return null;
    final file = await _line(match[1]!, match[2]!, match[3]!);
    return await file.exists() ? file.path : null;
  }

  /// Segura a fala de [path] (`audio/<idioma>/<voz>/<chave>.opus`) para um
  /// tocador: a coleta não a apaga até [unhold].
  void hold(String path) {
    if (_heldId(path) case final id?) _held[id] = (_held[id] ?? 0) + 1;
  }

  /// Solta a fala segurada por [hold]; a próxima coleta a leva, se nenhuma
  /// marca a cita.
  void unhold(String path) {
    final id = _heldId(path);
    if (id == null) return;
    final count = (_held[id] ?? 0) - 1;
    count > 0 ? _held[id] = count : _held.remove(id);
  }

  static String? _heldId(String path) {
    final match = _audioPath.firstMatch(path);
    return match == null ? null : '${match[1]}/${match[2]}/${match[3]}';
  }

  /// Tira a voz do capítulo (a marca e, pela coleta, as falas que só ele
  /// usava). O texto do capítulo fica.
  Future<void> remove(String language, String voice, String chapter) async {
    _checkIds(language, voice, chapter);
    for (final f in [
      await _marker(language, voice, chapter),
      await _pending(language, voice, chapter),
    ]) {
      if (await f.exists()) await f.delete();
    }
    await collect();
  }

  /// Tira a voz de todos os capítulos.
  Future<void> removeAll() async {
    final dir = Directory('${(await _root()).path}/capitulos');
    if (await dir.exists()) await dir.delete(recursive: true);
    await collect();
  }

  /// A coleta do cache: apaga a fala que nenhuma marca (pronta ou pendente)
  /// cita, os pacotes e `.part` órfãos, a marca ilegível e a pasta antiga
  /// `voice/` do formato 1. Não lança: o que não sai fica para a próxima.
  Future<void> collect() async {
    try {
      await _collect();
    } on FileSystemException {
      // Arquivo em uso ou sumido no meio: a próxima coleta tenta de novo.
    }
  }

  Future<void> _collect() async {
    final base = await directory();
    final legacy = Directory('${base.path}/voice');
    if (await legacy.exists()) await legacy.delete(recursive: true);

    final root = await _root();
    final keep = <String>{};
    final packs = <String>{};
    final marks = Directory('${root.path}/capitulos');
    if (await marks.exists()) {
      await for (final e in marks.list()) {
        if (e is! File) continue;
        final name = e.uri.pathSegments.last;
        if (name.endsWith('.part')) {
          if (_installing == 0) await e.delete();
          continue;
        }
        final manifest = await _read(e);
        if (manifest == null) {
          await e.delete();
          continue;
        }
        for (final lesson in manifest.lessons) {
          if (name.endsWith('.pendente')) packs.add(lesson.packSha);
          for (final line in lesson.lines) {
            keep.add('${manifest.language}/${manifest.voice}/${line.key}');
          }
        }
      }
    }

    final lines = Directory('${root.path}/fala');
    if (await lines.exists()) {
      await for (final e in lines.list(recursive: true)) {
        if (e is! File) continue;
        final rel = e.path.substring(lines.path.length + 1);
        if (rel.endsWith('.part')) {
          if (_installing == 0) await e.delete();
          continue;
        }
        final id = rel.endsWith('.opus')
            ? rel.substring(0, rel.length - '.opus'.length)
            : rel;
        if (!keep.contains(id) && !_held.containsKey(id)) await e.delete();
      }
    }

    final packDir = Directory('${root.path}/pacotes');
    if (_installing == 0 && await packDir.exists()) {
      await for (final e in packDir.list()) {
        if (e is! File) continue;
        final name = e.uri.pathSegments.last;
        final sha = name.endsWith('.ogg')
            ? name.substring(0, name.length - '.ogg'.length)
            : null;
        if (sha == null || !packs.contains(sha)) await e.delete();
      }
    }
  }
}
