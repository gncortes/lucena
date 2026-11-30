import 'package:flutter_test/flutter_test.dart';
import 'package:lucena/data/repositories/lesson_voice/lesson_voice_housekeeping.dart';
import 'package:lucena/domain/models/lesson_voice.dart';
import 'package:lucena/domain/models/training/training_content.dart';
import 'package:lucena/domain/models/training/training_course.dart';
import 'package:lucena/domain/models/training/training_resources.dart';
import 'package:lucena/domain/models/training/training_state.dart';
import 'package:lucena/domain/models/network_kind.dart';
import 'package:lucena/domain/use_cases/voice_chapter_retention.dart';

import '../../../../testing/fakes/fake_course_training_repository.dart';
import '../../../../testing/fakes/fake_lesson_voice_repository.dart';
import '../../../../testing/fakes/fake_network_kind_service.dart';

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
      [
        (id: 'c1', lessons: ['c1.a', 'c1.b'], entitled: true),
        (id: 'c2', lessons: ['c2.a'], entitled: true),
        (id: 'c3', lessons: ['c3.a'], entitled: true),
        (id: 'c4', lessons: ['c4.a'], entitled: true),
      ],
    ];

    test('sem capítulo aberto, sai só o concluído', () {
      expect(
        retention.toRemove(
          installed: {'c1', 'c2', 'outro'},
          courses: chapters,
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
          courses: chapters,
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
          courses: chapters,
          completed: {'c2.a', 'c1.a', 'c1.b'},
          removeCompleted: true,
          open: 'c2',
        ),
        {'c1', 'c4'},
      );
    });

    test('V12: o seguinte do último capítulo é o primeiro do curso seguinte '
        'só com direito a ele', () {
      List<List<VoiceChapter>> two({required bool entitled}) => [
        [
          (id: 'a1', lessons: ['a1.x'], entitled: true),
          (id: 'a2', lessons: ['a2.x'], entitled: true),
        ],
        [
          (id: 'b1', lessons: ['b1.x'], entitled: entitled),
          (id: 'b2', lessons: ['b2.x'], entitled: true),
        ],
      ];
      expect(retention.next(two(entitled: true), 'a2'), 'b1');
      expect(retention.next(two(entitled: false), 'a2'), isNull);
      expect(
        retention.toRemove(
          installed: {'a1', 'b1', 'b2'},
          courses: two(entitled: false),
          completed: const {},
          removeCompleted: true,
          open: 'a2',
        ),
        {'a1', 'b1', 'b2'},
      );
    });

    test('V12: capítulo aberto que nenhum curso conhece não apaga nada', () {
      expect(
        retention.toRemove(
          installed: {'c1', 'c4'},
          courses: chapters,
          completed: {'c1.a', 'c1.b'},
          removeCompleted: true,
          open: 'pawns.test',
        ),
        isEmpty,
      );
    });

    test('preferência desligada: nada sai sozinho', () {
      expect(
        retention.toRemove(
          installed: {'c1', 'c4'},
          courses: chapters,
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

    test(
      'V5: capítulo só com o .pendente fora da margem sai na arrumação',
      () async {
        voice.states['pilares.c3'] = const VoicePackDownloading(0, 1);
        voice.pending.add('pilares.c3');
        await housekeeping().run(openChapter: 'pilares.c1');
        expect(voice.removed, contains('pilares.c3'));
      },
    );

    test('com a preferência desligada, nada sai', () async {
      voice.removeCompleted = false;
      await housekeeping().run(openChapter: 'pilares.c3');
      expect(voice.removed, isEmpty);
    });

    group('V13: pré-carga do capítulo seguinte', () {
      LessonVoiceHousekeeping on(NetworkKind kind) => LessonVoiceHousekeeping(
        voice,
        training,
        courses: const [TrainingCourse.pilares],
        network: FakeNetworkKindService(kind),
      );

      setUp(() {
        voice.states
          ..clear()
          ..['pilares.c1'] = const VoicePackReady();
        training.outline[TrainingCourse.pilares] = TrainingResources(
          lessons: [
            _lesson('pilares.c1.a', 'pilares.c1'),
            _lesson('pilares.c2.rascunho', 'pilares.c2', published: false),
            _lesson('pilares.c2.a', 'pilares.c2'),
            _lesson('pilares.c2.b', 'pilares.c2'),
            _lesson('pilares.c3.a', 'pilares.c3'),
          ],
          lockedLessons: const ['pilares.c3.a'],
        );
      });

      test('no Wi-Fi, abrir o capítulo pronto baixa calado o seguinte, '
          'pela primeira lição dele', () async {
        await on(NetworkKind.wifi).open('pilares.c1');
        expect(voice.silentDownloads, ['pilares.c2']);
        expect(voice.firstLessons.last, 'pilares.c2.a');
      });

      test('no cabo também; no fim do capítulo, idem', () async {
        await on(NetworkKind.ethernet).prefetchNext('pilares.c1');
        expect(voice.silentDownloads, ['pilares.c2']);
      });

      test('em dado móvel ou rede desconhecida, nada', () async {
        await on(NetworkKind.mobile).open('pilares.c1');
        await on(NetworkKind.unknown).open('pilares.c1');
        await on(NetworkKind.none).prefetchNext('pilares.c1');
        expect(voice.silentDownloads, isEmpty);
      });

      test('sem direito ao seguinte, nada', () async {
        await on(NetworkKind.wifi).prefetchNext('pilares.c2');
        expect(voice.silentDownloads, isEmpty);
      });

      test('capítulo aberto sem voz pronta não pré-carrega', () async {
        voice.nextDownload = const VoicePackFailed(VoicePackFailure.network);
        await on(NetworkKind.wifi).open('pilares.c1');
        expect(voice.silentDownloads, isEmpty);
      });

      test('falha que tentar de novo não resolve não é repetida', () async {
        voice.states['pilares.c2'] = const VoicePackFailed(
          VoicePackFailure.denied,
        );
        await on(NetworkKind.wifi).prefetchNext('pilares.c1');
        expect(voice.silentDownloads, isEmpty);
      });

      test('a falha da pré-carga é engolida e não vira estado', () async {
        voice.nextDownload = const VoicePackFailed(VoicePackFailure.storage);
        await on(NetworkKind.wifi).prefetchNext('pilares.c1');
        expect(voice.silentDownloads, ['pilares.c2']);
        expect(await voice.state('pilares.c2'), isA<VoicePackMissing>());
      });

      test('pela rota da aula: com a voz pronta, pré-carrega sem baixar a do '
          'aberto', () async {
        await on(NetworkKind.wifi).entered('pilares.c1');
        expect(voice.downloads, ['pilares.c2']);
      });
    });
  });
}
