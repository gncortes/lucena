import 'dart:async';

import 'package:lucena/data/repositories/lesson_voice/lesson_voice_repository.dart';
import 'package:lucena/domain/models/lesson_video.dart';

/// A voz dos capítulos em memória: o teste diz o estado de cada capítulo e o
/// que o próximo download devolve.
class FakeLessonVoiceRepository implements LessonVoiceRepository {
  FakeLessonVoiceRepository({
    Map<String, VoicePackState>? states,
    this.on = true,
    Map<String, VoiceClip>? clips,
  }) : states = states ?? {},
       clipsByKey = clips ?? {};

  /// Os tempos das falas de todo capítulo pronto, pela chave do áudio.
  final Map<String, VoiceClip> clipsByKey;

  final Map<String, VoicePackState> states;

  /// O resultado do próximo download (padrão: pronto).
  VoicePackState nextDownload = const VoicePackReady();
  final downloads = <String>[];
  final firstLessons = <String?>[];

  /// Os downloads calados (pré-carga do próximo capítulo).
  final silentDownloads = <String>[];

  /// As lições (`<capítulo>.<parte>`) com as falas no aparelho, além das de
  /// todo capítulo pronto.
  final readyLessons = <String>{};

  /// Os áudios entregues pelo [audioFile] e ainda não soltos.
  final held = <String>[];
  final removed = <String>[];

  /// Capítulos só com o manifesto `.pendente` (download interrompido).
  final pending = <String>{};
  var collects = 0;
  bool removeCompleted = true;
  bool on;
  final _changes = StreamController<(String, VoicePackState)>.broadcast();

  @override
  Future<VoicePackState> state(String chapterId) async =>
      states[chapterId] ?? const VoicePackMissing();

  @override
  Stream<VoicePackState> watch(String chapterId) {
    // Sem async*: cancelar não espera o gerador (trava o tearDown do widget).
    StreamSubscription<(String, VoicePackState)>? changes;
    late final StreamController<VoicePackState> out;
    out = StreamController<VoicePackState>(
      onListen: () {
        out.add(states[chapterId] ?? const VoicePackMissing());
        changes = _changes.stream
            .where((c) => c.$1 == chapterId)
            .listen((c) => out.add(c.$2));
      },
      onCancel: () => changes?.cancel(),
    );
    return out.stream;
  }

  /// Muda o estado do capítulo e avisa quem assiste (o download de outra
  /// entrada andando ou terminando).
  void emit(String chapterId, VoicePackState state) {
    states[chapterId] = state;
    _changes.add((chapterId, state));
  }

  @override
  Future<VoicePackState> download(
    String chapterId, {
    String? firstLesson,
    bool silent = false,
  }) async {
    downloads.add(chapterId);
    firstLessons.add(firstLesson);
    if (silent) silentDownloads.add(chapterId);
    if (silent && nextDownload is VoicePackFailed) return nextDownload;
    emit(chapterId, nextDownload);
    return nextDownload;
  }

  bool _hasAudio(String chapterId) =>
      states[chapterId] is VoicePackReady ||
      readyLessons.any((l) => l.startsWith('$chapterId.'));

  @override
  Future<bool> lessonReady(String chapterId, String lessonId) async =>
      states[chapterId] is VoicePackReady || readyLessons.contains(lessonId);

  @override
  Future<String?> audioFile(String chapterId, String audioPath) async {
    if (!_hasAudio(chapterId)) return null;
    held.add(audioPath);
    return '/fake/$audioPath';
  }

  @override
  Future<void> releaseAudio(Iterable<String> audioPaths) async {
    for (final path in audioPaths) {
      held.remove(path);
    }
  }

  @override
  Future<Map<String, VoiceClip>> clips(String chapterId) async =>
      _hasAudio(chapterId) ? clipsByKey : const {};

  @override
  Future<bool> voiceOn() async => on;

  @override
  Future<void> setVoiceOn({required bool on}) async => this.on = on;

  @override
  Future<Set<String>> installedChapters() async => {
    for (final MapEntry(:key, :value) in states.entries)
      if (value is VoicePackReady) key,
    ...pending,
  };

  @override
  Future<void> remove(String chapterId) async {
    removed.add(chapterId);
    pending.remove(chapterId);
    emit(chapterId, const VoicePackMissing());
  }

  @override
  Future<void> removeAll() async {
    for (final chapterId in [...states.keys]) {
      await remove(chapterId);
    }
  }

  @override
  Future<void> collect() async => collects++;

  @override
  Future<bool> removeCompletedOn() async => removeCompleted;

  @override
  Future<void> setRemoveCompleted({required bool on}) async =>
      removeCompleted = on;
}
