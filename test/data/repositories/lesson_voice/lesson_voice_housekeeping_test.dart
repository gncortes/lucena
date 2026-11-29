import 'package:flutter_test/flutter_test.dart';
import 'package:lucena/data/repositories/lesson_voice/lesson_voice_housekeeping.dart';
import 'package:lucena/domain/models/lesson_voice.dart';
import 'package:lucena/domain/models/training/training_content.dart';
import 'package:lucena/domain/models/training/training_course.dart';
import 'package:lucena/domain/models/training/training_resources.dart';
import 'package:lucena/domain/models/training/training_state.dart';
import 'package:lucena/domain/use_cases/voice_chapter_retention.dart';

import '../../../../testing/fakes/fake_course_training_repository.dart';
import '../../../../testing/fakes/fake_lesson_voice_repository.dart';

TrainingLesson _lesson(String id, String chapter, {bool published = true}) =>
    TrainingLesson(
      id: id,
      kind: TrainingLessonKind.theme,
      title: id,
      groupId: chapter,
      published: published,
    );

void main() {
  group('VoiceChapterRetention', () {
    const retention = VoiceChapterRetention();
    final chapters = [
      (id: 'c1', lessons: ['c1.a', 'c1.b']),
      (id: 'c2', lessons: ['c2.a']),
      (id: 'c3', lessons: ['c3.a']),
      (id: 'c4', lessons: ['c4.a']),
    ];

    test('sem capítulo aberto, sai só o concluído', () {
      expect(
        retention.toRemove(
          installed: {'c1', 'c2', 'outro'},
          chapters: chapters,
          completed: {'c1.a', 'c1.b', 'c2.x'},
          removeCompleted: true,
        ),
        {'c1'},
      );
    });

    test('capítulo pela metade não conta como concluído', () {
      expect(
        retention.toRemove(
          installed: {'c1'},
          chapters: chapters,
          completed: {'c1.a'},
          removeCompleted: true,
        ),
        isEmpty,
      );
    });

    test('com o capítulo aberto, ficam só ele e o seguinte; o aberto fica '
        'mesmo concluído', () {
      expect(
        retention.toRemove(
          installed: {'c1', 'c2', 'c3', 'c4', 'outro'},
          chapters: chapters,
          completed: {'c2.a', 'c1.a', 'c1.b'},
          removeCompleted: true,
          open: 'c2',
        ),
        {'c1', 'c4'},
      );
    });

    test('preferência desligada: nada sai sozinho', () {
      expect(
        retention.toRemove(
          installed: {'c1', 'c4'},
          chapters: chapters,
          completed: {'c1.a', 'c1.b'},
          removeCompleted: false,
          open: 'c2',
        ),
        isEmpty,
      );
    });
  });

  group('LessonVoiceHousekeeping', () {
    late FakeLessonVoiceRepository voice;
    late FakeTrainingRepository training;

    setUp(() {
      voice = FakeLessonVoiceRepository(
        states: {
          'pilares.c1': const VoicePackReady(),
          'pilares.c2': const VoicePackReady(),
          'pilares.c3': const VoicePackReady(),
        },
      );
      training = FakeTrainingRepository(
        states: {
          TrainingCourse.pilares: TrainingState(
            course: TrainingCourse.pilares,
            installSeed: 'semente-de-teste',
            completedLessons: const {
              'pilares.c1.a': '2026-11-28',
              'pilares.c1.b': '2026-11-28',
            },
          ),
        },
      );
      training.outline[TrainingCourse.pilares] = TrainingResources(
        lessons: [
          _lesson('pilares.c1.a', 'pilares.c1'),
          _lesson('pilares.c1.b', 'pilares.c1'),
          _lesson('pilares.c1.nova', 'pilares.c1', published: false),
          _lesson('pilares.c2.a', 'pilares.c2'),
          _lesson('pilares.c3.a', 'pilares.c3'),
        ],
      );
    });

    LessonVoiceHousekeeping housekeeping() => LessonVoiceHousekeeping(
      voice,
      training,
      courses: const [TrainingCourse.pilares],
    );

    test('no início do app, sai a voz do capítulo concluído', () async {
      await housekeeping().run();
      expect(voice.removed, ['pilares.c1']);
    });

    test('ao abrir o capítulo concluído, a voz dele fica', () async {
      await housekeeping().run(openChapter: 'pilares.c1');
      expect(voice.removed, ['pilares.c3']);
    });

    test('ao abrir o c2, ficam o c2 e o c3', () async {
      await housekeeping().run(openChapter: 'pilares.c2');
      expect(voice.removed, ['pilares.c1']);
    });

    test('sem a lista de lições guardada, só coleta', () async {
      training.outline.clear();
      await housekeeping().run();
      expect(voice.removed, isEmpty);
      expect(voice.collects, 1);
    });

    test('com a preferência desligada, nada sai', () async {
      voice.removeCompleted = false;
      await housekeeping().run(openChapter: 'pilares.c3');
      expect(voice.removed, isEmpty);
    });
  });
}
