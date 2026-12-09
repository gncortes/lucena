import 'dart:async';
import 'dart:io';

import '../../../domain/models/lesson_video.dart';
import '../../services/preferences_service.dart';
import '../../services/voice_pack_service.dart';
import 'lesson_voice_repository.dart';

/// A voz baixada pelo [VoicePackService] (a `liberarVoz` e o R2, contrato
/// voz-r2) e as preferências no aparelho. Sem serviço (sem Firebase), todo
/// capítulo fica "Sem áudio" e baixar falha como indisponível.
class DownloadedLessonVoiceRepository implements LessonVoiceRepository {
  DownloadedLessonVoiceRepository(
    this._packs,
    this._preferences, {
    required this._language,
    this.voice = 'viktor',
  });

  final VoicePackService? _packs;
  final PreferencesService _preferences;
  final Future<String> Function() _language;

  /// A voz do professor (provisória, decisão 9: trocar a voz troca só os
  /// arquivos).
  final String voice;

  static const voiceKey = 'lessonVideo.voice';
  static const removeCompletedKey = 'lessonVideo.voice.removeCompleted';

  final _controllers = <String, StreamController<VoicePackState>>{};
  final _running = <String, Future<VoicePackState>>{};
  final _last = <String, VoicePackState>{};

  StreamController<VoicePackState> _controller(String chapterId) =>
      _controllers.putIfAbsent(chapterId, StreamController.broadcast);

  void _emit(String chapterId, VoicePackState state) {
    _last[chapterId] = state;
    _controller(chapterId).add(state);
  }

  @override
  Future<VoicePackState> state(String chapterId) async {
    if (_last[chapterId] case final VoicePackDownloading s) return s;
    final packs = _packs;
    if (packs != null &&
        await packs.installed(await _language(), voice, chapterId)) {
      return const VoicePackReady();
    }
    if (_last[chapterId] case final VoicePackFailed s) return s;
    return const VoicePackMissing();
  }

  @override
  Stream<VoicePackState> watch(String chapterId) {
    // Ouve as mudanças antes de ler o estado: nada se perde no meio.
    StreamSubscription<VoicePackState>? changes;
    late final StreamController<VoicePackState> out;
    VoicePackState? previous;
    void add(VoicePackState state) {
      if (state == previous) return;
      previous = state;
      out.add(state);
    }

    out = StreamController<VoicePackState>(
      onListen: () {
        final pending = <VoicePackState>[];
        var live = false;
        changes = _controller(chapterId).stream.listen((state) {
          live ? add(state) : pending.add(state);
        });
        unawaited(
          state(chapterId).then((current) {
            if (pending.isEmpty) add(current);
            pending.forEach(add);
            live = true;
          }),
        );
      },
      onCancel: () => changes?.cancel(),
    );
    return out.stream;
  }

  @override
  Future<VoicePackState> download(
    String chapterId, {
    String? firstLesson,
    bool silent = false,
  }) => _running.putIfAbsent(chapterId, () async {
    try {
      return await _download(chapterId, firstLesson, silent: silent);
    } finally {
      unawaited(_running.remove(chapterId));
    }
  });

  Future<VoicePackState> _download(
    String chapterId,
    String? firstLesson, {
    required bool silent,
  }) async {
    final packs = _packs;
    if (packs == null) {
      const failed = VoicePackFailed(VoicePackFailure.unavailable);
      if (!silent) _emit(chapterId, failed);
      return failed;
    }
    final language = await _language();
    // Já pronto: a atualização corre calada e, se falhar, a voz instalada
    // continua tocando.
    final ready = await packs.installed(language, voice, chapterId);
    VoicePackState result;
    try {
      await packs.install(
        language,
        voice,
        chapterId,
        firstLesson: firstLesson,
        progress: ready
            ? null
            : (done, total) =>
                  _emit(chapterId, VoicePackDownloading(done, total)),
      );
      result = const VoicePackReady();
    } on VoicePackException catch (error) {
      result = VoicePackFailed(switch (error.kind) {
        'network' || 'expired' => VoicePackFailure.network,
        'corrupt' => VoicePackFailure.corrupt,
        'storage' => VoicePackFailure.storage,
        'denied' => VoicePackFailure.denied,
        'unsupported' => VoicePackFailure.unsupported,
        _ => VoicePackFailure.unavailable,
      });
    } on FileSystemException {
      result = const VoicePackFailed(VoicePackFailure.storage);
    } on Object {
      // Erro que ninguém previu: conta como rede (tentar de novo pode
      // resolver), não como falta de espaço.
      result = const VoicePackFailed(VoicePackFailure.network);
    }
    if (ready && result is VoicePackFailed) {
      result = await packs.installed(language, voice, chapterId)
          ? const VoicePackReady()
          : result;
    }
    if (silent && result is VoicePackFailed) {
      // Pré-carga calada: a falha não vira aviso; o capítulo fica como o
      // disco diz (sem voz, ou com o que já foi cortado).
      _last.remove(chapterId);
      final now = await state(chapterId);
      _emit(chapterId, now);
      _last.remove(chapterId);
      return result;
    }
    _emit(chapterId, result);
    return result;
  }

  @override
  Future<Set<String>> installedChapters() async {
    final packs = _packs;
    if (packs == null) return const {};
    return packs.chapters(await _language(), voice);
  }

  @override
  Future<void> remove(String chapterId) async {
    final packs = _packs;
    if (packs == null || _running.containsKey(chapterId)) return;
    await packs.remove(await _language(), voice, chapterId);
    _emit(chapterId, const VoicePackMissing());
  }

  @override
  Future<void> removeAll() async {
    final packs = _packs;
    if (packs == null) return;
    await packs.removeAll();
    for (final chapterId in [..._controllers.keys]) {
      if (!_running.containsKey(chapterId)) {
        _emit(chapterId, const VoicePackMissing());
      }
    }
  }

  @override
  Future<void> collect() async => _packs?.collect();

  @override
  Future<bool> lessonReady(String chapterId, String lessonId) async {
    final packs = _packs;
    if (packs == null) return false;
    return packs.lessonReady(await _language(), voice, chapterId, lessonId);
  }

  @override
  Future<String?> audioFile(String chapterId, String audioPath) async {
    final packs = _packs;
    if (packs == null) return null;
    final file = await packs.chapterFile(chapterId, audioPath);
    if (file != null) packs.hold(audioPath);
    return file;
  }

  @override
  Future<void> releaseAudio(Iterable<String> audioPaths) async {
    final packs = _packs;
    if (packs == null) return;
    audioPaths.forEach(packs.unhold);
  }

  @override
  Future<Map<String, VoiceClip>> clips(String chapterId) async {
    final packs = _packs;
    if (packs == null) return const {};
    return packs.clips(await _language(), voice, chapterId);
  }

  @override
  Future<bool> voiceOn() async => await _preferences.getBool(voiceKey) ?? true;

  @override
  Future<void> setVoiceOn({required bool on}) =>
      _preferences.setBool(voiceKey, value: on);

  @override
  Future<bool> removeCompletedOn() async =>
      await _preferences.getBool(removeCompletedKey) ?? true;

  @override
  Future<void> setRemoveCompleted({required bool on}) =>
      _preferences.setBool(removeCompletedKey, value: on);
}
