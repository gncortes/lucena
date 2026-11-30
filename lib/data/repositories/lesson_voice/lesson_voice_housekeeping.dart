import '../../../domain/models/training/training_course.dart';
import '../../../domain/use_cases/voice_chapter_retention.dart';
import '../../services/network_kind_service.dart';
import '../training/course_training_repository.dart';
import 'lesson_voice_repository.dart';

/// A arrumação da voz baixada, nas entradas baratas (o app abriu, um
/// capítulo abriu): tira a voz dos capítulos que a [VoiceChapterRetention]
/// manda tirar e coleta o cache; com o capítulo aberto pronto, pré-carrega a
/// voz do seguinte (só em Wi-Fi ou cabo, calada). A lista de lições vem da
/// última lida no aparelho (`cachedOutline`); sem ela, só coleta. Não lança.
class LessonVoiceHousekeeping {
  LessonVoiceHousekeeping(
    this._voice,
    this._training, {
    required this._courses,
    this._network = const UnknownNetworkKindService(),
  });

  final LessonVoiceRepository _voice;
  final TrainingRepository _training;
  final List<TrainingCourse> _courses;
  final NetworkKindService _network;
  static const _retention = VoiceChapterRetention();

  Future<void> run({String? openChapter}) async {
    try {
      await _run(openChapter);
    } on Object {
      // A arrumação é só economia de disco: a próxima entrada tenta de novo.
    }
  }

  /// Abrir o capítulo pelo portão (E1): arruma, baixa (ou atualiza) a voz
  /// dele e, pronta, pré-carrega a do seguinte.
  Future<VoicePackState> open(String chapterId, {String? firstLesson}) async {
    await run(openChapter: chapterId);
    final state = await _voice.download(chapterId, firstLesson: firstLesson);
    if (state is VoicePackReady) await prefetchNext(chapterId);
    return state;
  }

  /// Abrir o capítulo por outra entrada (a rota da aula em vídeo): arruma e,
  /// com a voz dele pronta, pré-carrega a do seguinte. Não baixa a dele (a
  /// aula oferece "Baixar a voz").
  Future<void> entered(String chapterId) async {
    await run(openChapter: chapterId);
    try {
      if (await _voice.state(chapterId) is VoicePackReady) {
        await prefetchNext(chapterId);
      }
    } on Object {
      // Pré-carga é só conforto.
    }
  }

  /// Baixa calado a voz do capítulo seguinte a [chapterId] (fim do capítulo
  /// ou o atual ficou pronto): só em rede sem custo por MB, com direito a
  /// ele, sem falha que tentar de novo não resolve; a falha é engolida e não
  /// vira aviso. A lição primeiro é a primeira publicada dele.
  Future<void> prefetchNext(String chapterId) async {
    try {
      if (!(await _network.current()).unmetered) return;
      final (:courses, completed: _) = await _outline();
      final next = _retention.next(courses, chapterId);
      if (next == null) return;
      final now = await _voice.state(next);
      if (now is VoicePackReady || now is VoicePackDownloading) return;
      if (now case VoicePackFailed(:final reason) when !reason.retryable) {
        return;
      }
      final first = courses
          .expand((c) => c)
          .firstWhere((c) => c.id == next)
          .lessons
          .firstOrNull;
      await _voice.download(next, firstLesson: first, silent: true);
    } on Object {
      // Pré-carga é só conforto: o capítulo baixa ao ser aberto.
    }
  }

  Future<({List<List<VoiceChapter>> courses, Set<String> completed})>
  _outline() async {
    final courses = <List<VoiceChapter>>[];
    final completed = <String>{};
    for (final course in _courses) {
      final outline = await _training.cachedOutline(course);
      if (outline == null) continue;
      final byChapter = <String, List<String>>{};
      for (final lesson in outline.lessons) {
        if (!lesson.visible || lesson.groupId.isEmpty) continue;
        final ids = byChapter.putIfAbsent(lesson.groupId, () => []);
        if (lesson.published) ids.add(lesson.id);
      }
      courses.add([
        for (final MapEntry(:key, :value) in byChapter.entries)
          (
            id: key,
            lessons: value,
            entitled: value.any((l) => !outline.lockedLessons.contains(l)),
          ),
      ]);
      completed.addAll((await _training.load(course)).completedLessons.keys);
    }
    return (courses: courses, completed: completed);
  }

  Future<void> _run(String? openChapter) async {
    final installed = await _voice.installedChapters();
    if (installed.isEmpty) {
      await _voice.collect();
      return;
    }
    final (:courses, :completed) = await _outline();
    final remove = _retention.toRemove(
      installed: installed,
      courses: courses,
      completed: completed,
      removeCompleted: await _voice.removeCompletedOn(),
      open: openChapter,
    );
    for (final chapter in remove) {
      await _voice.remove(chapter);
    }
    if (remove.isEmpty) await _voice.collect();
  }
}
