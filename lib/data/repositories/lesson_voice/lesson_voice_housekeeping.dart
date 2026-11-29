import '../../../domain/models/training/training_course.dart';
import '../../../domain/use_cases/voice_chapter_retention.dart';
import '../training/course_training_repository.dart';
import 'lesson_voice_repository.dart';

/// A arrumação da voz baixada, nas entradas baratas (o app abriu, um
/// capítulo abriu): tira a voz dos capítulos que a [VoiceChapterRetention]
/// manda tirar e coleta o cache. A lista de lições vem da última lida no
/// aparelho (`cachedOutline`); sem ela, só coleta. Não lança.
class LessonVoiceHousekeeping {
  LessonVoiceHousekeeping(
    this._voice,
    this._training, {
    required this._courses,
  });

  final LessonVoiceRepository _voice;
  final TrainingRepository _training;
  final List<TrainingCourse> _courses;
  static const _retention = VoiceChapterRetention();

  Future<void> run({String? openChapter}) async {
    try {
      await _run(openChapter);
    } on Object {
      // A arrumação é só economia de disco: a próxima entrada tenta de novo.
    }
  }

  Future<void> _run(String? openChapter) async {
    final installed = await _voice.installedChapters();
    if (installed.isEmpty) {
      await _voice.collect();
      return;
    }
    final chapters = <({String id, List<String> lessons})>[];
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
      chapters.addAll([
        for (final MapEntry(:key, :value) in byChapter.entries)
          (id: key, lessons: value),
      ]);
      completed.addAll((await _training.load(course)).completedLessons.keys);
    }
    final remove = _retention.toRemove(
      installed: installed,
      chapters: chapters,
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
