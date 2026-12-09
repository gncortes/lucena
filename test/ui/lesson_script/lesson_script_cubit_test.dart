import 'dart:async';
import 'dart:convert';

import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucena/data/repositories/opponent/opponent_repository.dart';
import 'package:lucena/domain/models/endgame_lesson.dart';
import 'package:lucena/domain/models/game_setup.dart';
import 'package:lucena/domain/models/kpk_outcome.dart';
import 'package:lucena/domain/models/lesson.dart';
import 'package:lucena/domain/models/lesson_script.dart';
import 'package:lucena/routing/launch_location.dart';
import 'package:lucena/routing/routes.dart';
import 'package:lucena/ui/core/sound/game_sounds.dart';
import 'package:lucena/ui/lesson_script/view_models/lesson_script_cubit.dart';

import '../../../testing/fakes/fake_analytics_repository.dart';
import '../../../testing/fakes/fake_kpk_repository.dart';
import '../../../testing/fakes/fake_lesson_script_repository.dart';
import '../../../testing/fakes/fake_lesson_source.dart';
import '../../../testing/fakes/fake_now.dart';
import '../../../testing/fakes/fake_opponent_repository.dart';
import '../../../testing/fakes/fake_settings_repository.dart';
import '../../../testing/fakes/fake_sound_repository.dart';
import '../../../testing/script_fixture.dart';

const _lessonId = 'pawns.test';
const _partId = 'distant';

/// Um timer que só dispara quando o teste manda.
class _FakeTimer implements Timer {
  _FakeTimer(this.duration, this.callback);

  final Duration duration;
  final void Function() callback;
  bool _active = true;

  void fire() {
    if (!_active) return;
    _active = false;
    callback();
  }

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;

  @override
  void cancel() => _active = false;
}

class _Rig {
  _Rig._(this.cubit, this.source, this.oracle, this.now, this.timers);

  final LessonScriptCubit cubit;
  final FakeLessonSource source;
  final FakeKpkOracle oracle;
  final FakeNow now;
  final List<_FakeTimer> timers;

  /// Os timers da demonstração ainda armados.
  List<_FakeTimer> get pending => [
    for (final t in timers)
      if (t.isActive) t,
  ];

  /// O tempo do passo acaba: a demonstração passa sozinha.
  Future<void> elapse() async {
    final timer = pending.single;
    now.advance(timer.duration);
    timer.fire();
    await Future<void>.delayed(Duration.zero);
  }

  LessonScriptState get s => cubit.state;

  Future<void> next() => cubit.onAction(ScriptAction.continuar);

  Future<void> times(int n) async {
    for (var i = 0; i < n; i++) {
      await next();
    }
  }

  /// Joga o primeiro lance legal (em ordem de UCI) do lado que pode mover.
  Future<void> anyMove() async {
    final position = Chess.fromSetup(Setup.parseFen(s.fen));
    final ucis = <String>[];
    position.legalMoves.forEach((from, tos) {
      for (final to in tos.squares) {
        ucis.add(NormalMove(from: from, to: to).uci);
      }
    });
    ucis.sort();
    await cubit.onMove(ucis.first);
  }

  static Future<_Rig> open({
    Map<String, dynamic>? json,
    FakeKpkOracle? oracle,
    int stage = 0,
    ScriptDelay? delay,
    List<Reference> refs = const [],
    OpponentRepository? opponent,
    GameSounds? sounds,
    LessonCheckpoint? checkpoint,
    bool Function(List<String>)? fits,
    FakeAnalyticsRepository? analytics,
    String? origin,
    bool endgame = true,
    bool fresh = true,
    bool partDone = false,
  }) async {
    final source = FakeLessonSource(refs: refs, endgame: endgame)
      ..fresh = fresh
      ..partDone = partDone;
    if (checkpoint != null) source.checkpoints.add(checkpoint);
    final kpk = oracle ?? FakeKpkOracle();
    final now = FakeNow(DateTime(2026, 10, 14, 9));
    final timers = <_FakeTimer>[];
    final cubit = LessonScriptCubit(
      lessonId: _lessonId,
      partId: _partId,
      scriptPath: 'roteiro.json',
      language: 'pt',
      scripts: FakeLessonScriptRepository(
        json == null ? scriptFixture() : LessonScript.fromJson(json),
        scriptTexts(json),
      ),
      kpk: FakeKpkRepository(kpk),
      source: source,
      initialStage: stage,
      delay: delay ?? (_) async {},
      now: now,
      timer: (duration, callback) {
        final timer = _FakeTimer(duration, callback);
        timers.add(timer);
        return timer;
      },
      opponent: opponent,
      sounds: sounds,
      analytics: analytics ?? FakeAnalyticsRepository(),
      origin: origin,
    );
    addTearDown(cubit.close);
    if (fits != null) cubit.setSpeechFits(fits);
    await cubit.start();
    return _Rig._(cubit, source, kpk, now, timers);
  }
}

/// Toca em Continuar até a pergunta do 1º exemplo da etapa 1.
Future<void> _toQuestion(_Rig r) async {
  for (var i = 0; i < 5 && r.s.phase != ScriptPhase.pergunta; i++) {
    await r.next();
  }
  expect(r.s.phase, ScriptPhase.pergunta);
}

/// Um roteiro de uma etapa só, com um exemplo de pergunta em que o aluno
/// (pretas, empatar) pode capturar o peão: `g3g2` é um lance fora do roteiro
/// que mantém o empate.
Map<String, dynamic> _captureJson({String goal = 'empatar'}) {
  const fen = '8/8/8/8/8/6k1/6P1/4K3 b - - 0 1';
  const after = '8/8/8/8/8/8/6k1/4K3 w - - 0 1';
  Map<String, dynamic> step(String f, String t, [String? move]) => {
    'fen': f,
    't': t,
    'lance': ?move,
  };
  return {
    'licao': _lessonId,
    'parte': _partId,
    'etapas': [
      {
        'id': 'ideia',
        'exemplos': [
          {
            'id': 'c1',
            'fen': fen,
            'vira': true,
            'objetivo': goal,
            'entrada': <dynamic>[],
            'pergunta': {
              't': 'q',
              'certos': ['g3h3'],
              'certo': step('8/8/8/8/8/7k/6P1/4K3 w - - 1 2', 'ok', 'g3h3'),
              'revela': step('8/8/8/8/8/7k/6P1/4K3 w - - 1 2', 'rev', 'g3h3'),
              'alternativos': <String, dynamic>{},
              'erros': <String, dynamic>{},
              'livre': {
                'maquina': 'w',
                'fala': 'free',
                'fins': {'capturado': 'fin.cap'},
                'volta': 'back',
              },
            },
            'linha': [step(after, 'l1')],
            'fim': 'etapa',
          },
        ],
      },
    ],
  };
}

/// Duas práticas em que o peão coroa com `g7g8`.
Map<String, dynamic> _practiceJson({String fen = _promoteFen}) => {
  'licao': _lessonId,
  'parte': _partId,
  'etapas': [
    {
      'id': 'pratica',
      'exemplos': [
        for (final id in ['p1', 'p2'])
          {
            'id': id,
            'fen': fen,
            'vira': false,
            'objetivo': 'ganhar',
            'pratica': {
              't': '$id.t',
              'maquina': 'b',
              'limite': 40,
              if (id == 'p2') 'fim': 'p2.fim',
            },
            'entrada': <dynamic>[],
            'linha': <dynamic>[],
            'fim': 'proximo',
          },
      ],
    },
  ],
};

const _promoteFen = '4k3/6P1/8/8/8/8/8/4K3 w - - 0 1';

/// Uma prática `jogo` com o objetivo `mate` em [fen] (as brancas são do
/// aluno; o motor defende as pretas).
Map<String, dynamic> _mateJson(String fen) => {
  'licao': _lessonId,
  'parte': _partId,
  'etapas': [
    {
      'id': 'pratica',
      'exemplos': [
        {
          'id': 'pm',
          'fen': fen,
          'vira': false,
          'objetivo': 'mate',
          'pratica': {'tipo': 'jogo', 't': 'pm.t', 'maquina': 'b'},
          'entrada': <dynamic>[],
          'linha': <dynamic>[],
          'fim': 'proximo',
        },
      ],
    },
  ],
};

/// Duas torres: `g1g8` é mate.
const _rooksFen = 'k7/7R/8/8/8/8/8/K5R1 w - - 0 1';

void main() {
  test('analysis exports a legal contiguous played line ending at the current board', () async {
    final r = await _Rig.open();
    await _toQuestion(r);
    await r.cubit.onMove('d3e4');
    final launch = r.cubit.analysisLaunch;
    expect(launch.moves, isNotEmpty);
    Position position = Chess.fromSetup(Setup.parseFen(launch.fen));
    for (final uci in launch.moves) {
      final move = Move.parse(uci)!;
      expect(position.isLegal(move), isTrue);
      position = position.play(move);
    }
    expect(position.fen, Chess.fromSetup(Setup.parseFen(r.s.fen)).fen);
    expect(launch.orientation, r.s.orientation);
  });
  test('Canvas progress counts authored examples; hint reveals authored origin only', () async {
    final r = await _Rig.open(endgame: false);
    final total = scriptFixture().stages.fold(
      0,
      (count, stage) => count + stage.examples.length,
    );
    expect(r.cubit.progressSteps, total);
    expect(r.cubit.progressValue, .5);
    expect(r.cubit.canHint, isFalse);
    await _toQuestion(r);
    final before = r.s;
    expect(r.cubit.canHint, isTrue);
    await r.cubit.hint();
    final expected =
        scriptFixture().stages.first.examples.first.question!.right.first;
    expect(r.s.marks, [expected.substring(0, 2)]);
    expect(r.s.fen, before.fen);
    expect(r.s.primary, before.primary);
    expect(r.s.phase, before.phase);
    expect(r.cubit.canAnalyze, isFalse);
  });

  test(
    'practice without authored move or table does not invent a hint',
    () async {
      final r = await _Rig.open(stage: 2);
      expect(r.s.phase, ScriptPhase.praticaVez);
      expect(r.cubit.canHint, isFalse);
      final before = r.s;
      await r.cubit.hint();
      expect(r.s, before);
    },
  );

  group('UX09 checkpoint do roteiro', () {
    Future<LessonCheckpoint> saved(_Rig r) async {
      await Future<void>.delayed(Duration.zero);
      // Inclui a mesma serialização usada pelos repositórios e pela saída.
      return LessonCheckpoint.fromJson(
        jsonDecode(
          jsonEncode(r.source.checkpoints.last.copyWith(open: false).toJson()),
        ),
      )!;
    }

    test(
      'retomar pergunta e recuar mantém o grupo completo sem sufixos',
      () async {
        final r = await _Rig.open(fits: (_) => true);
        expect(r.s.speech, ['e1', 'e2', 'e3']);
        await r.next();
        expect(r.s.phase, ScriptPhase.pergunta);
        final reopened = await _Rig.open(
          checkpoint: await saved(r),
          fits: (_) => true,
        );
        reopened.cubit.back();
        expect(reopened.s.speech, ['e1', 'e2', 'e3']);
        expect(reopened.s.canBack, isFalse);
        reopened.cubit.back();
        expect(reopened.s.speech, ['e1', 'e2', 'e3']);
      },
    );

    test('force stop reabre início da etapa com o agrupamento atual', () async {
      final r = await _Rig.open();
      await r.next();
      final reopened = await _Rig.open(
        checkpoint: await saved(r),
        fits: (_) => true,
      );
      expect(reopened.s.speech, ['e1', 'e2', 'e3']);
      reopened.cubit.back();
      expect(reopened.s.speech, ['e1', 'e2', 'e3']);
      expect(reopened.s.canBack, isFalse);
    });

    test(
      'saída cancela resposta de máquina pendente sem gravar transiente',
      () async {
        final wait = Completer<void>();
        final r = await _Rig.open(stage: 2, delay: (_) => wait.future);
        final checkpoint = await saved(r);
        final playing = r.anyMove();
        await Future<void>.delayed(Duration.zero);
        expect(r.s.machineThinking, isTrue);
        await r.cubit.leave();
        final leaving = r.s;
        wait.complete();
        await playing;
        expect(r.s, leaving);
        expect(await saved(r), checkpoint);
      },
    );

    test(
      'explicação reinicia etapa após force stop, mesmo antes pausada',
      () async {
        final r = await _Rig.open();
        await r.next();
        r.cubit.demoToggle();
        final checkpoint = await saved(r);
        final reopened = await _Rig.open(checkpoint: checkpoint);
        expect(reopened.s.speech, ['e1']);
        expect(reopened.s.fen, exampleOneFen);
        expect(
          reopened.s.marks,
          scriptFixture().stages.first.examples.first.entry.first.marks,
        );
        expect(reopened.s.demo!.playing, isTrue);
        expect(reopened.pending, hasLength(1));
        reopened.cubit.back();
        expect(reopened.s.speech, ['e1']);
        final back = await _Rig.open(checkpoint: await saved(reopened));
        expect(back.s.speech, ['e1']);
      },
    );

    test('force stop descarta ramo e exemplo, recomeçando a etapa', () async {
      final r = await _Rig.open();
      await _toQuestion(r);
      await r.cubit.onMove('d3e4');
      await r.times(4);
      expect(r.s.exampleIndex, 1);
      await r.next();
      expect(r.s.phase, ScriptPhase.pergunta);
      await r.cubit.onMove('e8f7');
      expect(r.s.speech, ['altA']);
      final reopened = await _Rig.open(checkpoint: await saved(r));
      expect(reopened.s.exampleIndex, 0);
      expect(reopened.s.speech, ['e1']);
      expect(reopened.s.fen, exampleOneFen);
      expect(reopened.s.transition.kind, TransitionKind.jump);
      expect(reopened.s.transition.ucis, isEmpty);
      await reopened.next();
      expect(reopened.s.speech, ['e2']);
    });

    test('demonstração recomeça do início ao recriar o processo', () async {
      final r = await _Rig.open(stage: 1);
      await r.next();
      r.cubit.demoToggle();
      final reopened = await _Rig.open(checkpoint: await saved(r));
      expect(reopened.s.speech, ['d1a']);
      expect(reopened.s.demo!.playing, isTrue);
      await reopened.cubit.demoRepeat();
      final repeated = await _Rig.open(checkpoint: await saved(reopened));
      expect(repeated.s.speech, ['d1a']);
      expect(repeated.s.demo!.playing, isTrue);
    });

    test(
      'checkpoint antigo mantém etapa com cursor inicial por padrão',
      () async {
        final old = LessonCheckpoint.fromJson({
          'lesson': _lessonId,
          'part': _partId,
          'step': 1,
        })!;
        expect(old.scriptExample, isNull);
        final r = await _Rig.open(checkpoint: old);
        expect(r.s.stageIndex, 1);
        expect(r.s.speech, ['d1a']);
      },
    );

    test('cursor inválido não injeta FEN nem ramo inexistente', () async {
      for (final track in ['entrada', 'alt:a1a8']) {
        final r = await _Rig.open(
          checkpoint: LessonCheckpoint(
            lessonId: _lessonId,
            part: _partId,
            step: 0,
            stepId: 'ideia/ex1',
            scriptExample: 0,
            scriptTrack: track,
            scriptHead: 900,
            scriptEnd: 901,
            fen: afterKe4,
          ),
        );
        expect(r.s.speech, ['e1']);
        expect(r.s.fen, exampleOneFen);
      }
    });

    test('retomada recompõe início da etapa em vez do grupo salvo', () async {
      final r = await _Rig.open();
      r.cubit.setSpeechFits((texts) => true);
      expect(r.s.speech, ['e1', 'e2', 'e3']);
      final reopened = await _Rig.open(checkpoint: await saved(r));
      expect(reopened.s.speech, ['e1']);
      expect(
        reopened.s.marks,
        scriptFixture().stages.first.examples.first.entry.first.marks,
      );
      expect(reopened.s.phase, ScriptPhase.entrada);
      expect(reopened.s.canBack, false);
    });

    test('prática recomeça na posição inicial ao recriar o processo', () async {
      final r = await _Rig.open(stage: 2);
      await r.anyMove();
      final checkpoint = await saved(r);
      expect(checkpoint.moves, isNotEmpty);
      final reopened = await _Rig.open(checkpoint: checkpoint);
      expect(reopened.s.stageIndex, 2);
      expect(reopened.s.fen, practiceFen);
      expect(reopened.s.lastMove, isNull);
      expect(reopened.s.phase, ScriptPhase.praticaVez);
      expect(reopened.s.moves, isEmpty);
      expect(reopened.s.machineThinking, isFalse);
    });

    test('prática rejeita caminho ilegal mesmo com FEN salvo', () async {
      final r = await _Rig.open(
        checkpoint: const LessonCheckpoint(
          lessonId: _lessonId,
          part: _partId,
          step: 2,
          stepId: 'pratica/p1',
          scriptExample: 0,
          scriptTrack: 'pratica',
          moves: ['a1a8'],
          fen: afterKe4,
        ),
      );
      expect(r.s.fen, practiceFen);
      expect(r.s.lastMove, isNull);
    });

    test(
      'prática de toque recomeça sem casas coletadas após force stop',
      () async {
        final json = scriptJson();
        json['etapas'][2]['exemplos'][0]['pratica'] = {
          'tipo': 'toque',
          't': 'p.t',
          'alvos': ['a1', 'b2'],
        };
        final r = await _Rig.open(json: json, stage: 2);
        await r.cubit.onSquare('a1');
        final reopened = await _Rig.open(
          json: json,
          checkpoint: await saved(r),
        );
        expect(reopened.s.touched, isEmpty);
        await reopened.cubit.onSquare('a1');
        await reopened.cubit.onSquare('b2');
        final done = await _Rig.open(
          json: json,
          checkpoint: await saved(reopened),
        );
        expect(done.s.phase, ScriptPhase.praticaVez);
        expect(done.s.touched, isEmpty);
      },
    );

    test(
      'resposta de máquina pendente conserva o último checkpoint estável',
      () async {
        final wait = Completer<void>();
        final r = await _Rig.open(stage: 2, delay: (_) => wait.future);
        final initial = await saved(r);
        final playing = r.anyMove();
        await Future<void>.delayed(Duration.zero);
        expect(r.s.machineThinking, isTrue);
        expect(await saved(r), initial);
        wait.complete();
        await playing;
        expect((await saved(r)).moves, isNotEmpty);
      },
    );
  });
  group('entrada', () {
    test(
      'abre no primeiro balão, sem ◀, e grava o ponto de retomada',
      () async {
        final r = await _Rig.open();
        expect(r.s.ready, isTrue);
        expect(r.s.phase, ScriptPhase.entrada);
        expect(r.s.speech, ['e1']);
        expect(r.s.primary, ScriptAction.continuar);
        expect(r.s.secondary, isNull);
        expect(r.s.canBack, isFalse);
        expect(r.s.movable, isNull);
        expect(r.s.fen, exampleOneFen);
        expect(r.s.orientation, Side.white);
        expect(r.s.stageIndex, 0);
        expect(r.s.stageCount, 3);
        expect(r.s.stageId, 'ideia');
        expect(r.s.exampleIndex, 0);
        expect(r.s.exampleCount, 2);
        expect(r.s.transition.kind, TransitionKind.jump);
        expect(r.source.checkpoints.single.part, _partId);
        expect(r.source.checkpoints.single.step, 0);
      },
    );

    test('Continuar passa os balões e ◀ volta um', () async {
      final r = await _Rig.open();
      await r.next();
      expect(r.s.speech, ['e2']);
      expect(r.s.marks, ['d3']);
      expect(r.s.canBack, isTrue);
      await r.next();
      expect(r.s.speech, ['e3']);
      expect(r.s.marks, ['f5']);
      r.cubit.back();
      expect(r.s.speech, ['e2']);
      expect(r.s.marks, ['d3']);
      r.cubit.back();
      expect(r.s.speech, ['e1']);
      expect(r.s.canBack, isFalse);
    });

    test('a tela junta balões curtos da mesma posição', () async {
      final r = await _Rig.open();
      r.cubit.setSpeechFits((texts) => texts.length <= 2);
      expect(r.s.speech, ['e1', 'e2']);
      await r.next();
      expect(r.s.speech, ['e3']);
      await r.next();
      expect(r.s.phase, ScriptPhase.pergunta);
      r.cubit.setSpeechFits(null);
      r.cubit.back();
      expect(r.s.phase, ScriptPhase.entrada);
    });

    test('lance fora de hora é ignorado', () async {
      final r = await _Rig.open();
      await r.cubit.onMove('d3e4');
      expect(r.s.phase, ScriptPhase.entrada);
      expect(r.s.fen, exampleOneFen);
    });
  });

  group('pergunta', () {
    test('libera o lado do aluno e oferece Ver resposta', () async {
      final r = await _Rig.open();
      await r.times(3);
      expect(r.s.phase, ScriptPhase.pergunta);
      expect(r.s.speech, ['q']);
      expect(r.s.movable, Side.white);
      // Botão cheio no canvas (E2a).
      expect(r.s.primary, ScriptAction.verResposta);
      expect(r.s.secondary, isNull);
      expect(r.s.canBack, isTrue);
    });

    test('o lance do aluno toca o som da peça; voltar não toca', () async {
      final sound = FakeSoundRepository();
      final r = await _Rig.open(
        sounds: GameSounds(FakeSettingsRepository(), sound),
      );
      await r.times(3);
      expect(sound.played, isEmpty);
      await r.cubit.onMove('d3e4');
      await pumpEventQueue();
      expect(sound.played, isNotEmpty);
      final count = sound.played.length;
      r.cubit.back();
      await pumpEventQueue();
      expect(sound.played.length, count);
    });

    test('lance ilegal não faz nada', () async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onMove('d3d8');
      expect(r.s.phase, ScriptPhase.pergunta);
    });

    test('Ver resposta mostra o lance certo e ◀ volta à pergunta', () async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onAction(ScriptAction.verResposta);
      expect(r.s.phase, ScriptPhase.linha);
      expect(r.s.speech, ['rev']);
      expect(r.s.lastMove, 'd3e4');
      expect(r.s.fen, afterKe4);
      expect(r.s.transition.kind, TransitionKind.move);
      r.cubit.back();
      expect(r.s.phase, ScriptPhase.pergunta);
      expect(r.s.movable, Side.white);
      expect(r.s.fen, exampleOneFen);
    });

    test('lance certo: balão do certo, lance na lista e ◀ desfaz', () async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onMove('d3e4');
      expect(r.s.phase, ScriptPhase.linha);
      expect(r.s.speech, ['ok']);
      expect(r.s.fen, afterKe4);
      expect(r.s.lastMove, 'd3e4');
      expect(r.s.transition.kind, TransitionKind.move);
      expect(r.s.transition.fromFen, exampleOneFen);
      expect(r.s.movable, isNull);
      expect([for (final m in r.s.moves) m.id], ['d3e4']);
      expect(r.s.moves.single.san, 'Ke4');
      expect(r.s.moves.single.number, 1);
      expect(r.s.moves.single.side, Side.white);
      expect(r.s.currentMoveId, 'd3e4');
      r.cubit.back();
      expect(r.s.phase, ScriptPhase.pergunta);
      expect(r.s.transition.kind, TransitionKind.back);
      expect(r.s.transition.ucis, ['d3e4']);
      expect(r.s.fen, exampleOneFen);
    });
  });

  group('linha e fim do exemplo', () {
    test('percorre a linha, mostra o lance e vai ao próximo exemplo', () async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onMove('d3e4');
      await r.next();
      expect(r.s.speech, ['l1']);
      expect(r.s.phase, ScriptPhase.linha);
      await r.next();
      expect(r.s.speech, ['l2']);
      expect(r.s.transition.kind, TransitionKind.move);
      expect(r.s.lastMove, 'e8f7');
      expect([for (final m in r.s.moves) m.id], ['d3e4', 'd3e4-e8f7']);
      expect(r.s.moves.last.side, Side.black);
      await r.next();
      expect(r.s.phase, ScriptPhase.fimExemplo);
      expect(r.s.speech, ['l3']);
      expect(r.s.primary, ScriptAction.continuar);
      await r.next();
      expect(r.s.exampleIndex, 1);
      expect(r.s.orientation, Side.black);
      expect(r.s.phase, ScriptPhase.entrada);
      expect(r.s.transition.kind, TransitionKind.jump);
      expect(r.s.moves, isEmpty);
    });

    test('toque num lance da lista leva ao passo dele', () async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onMove('d3e4');
      await r.times(3);
      expect(r.s.phase, ScriptPhase.fimExemplo);
      r.cubit.goToMove('d3e4');
      expect(r.s.phase, ScriptPhase.linha);
      expect(r.s.speech, ['ok']);
      expect(r.s.fen, afterKe4);
      expect(r.s.currentMoveId, 'd3e4');
      expect(r.s.transition.kind, TransitionKind.jump);
      expect(r.s.canBack, isTrue);
      r.cubit.goToMove('d3e4-e8f7');
      expect(r.s.speech, ['l2']);
      expect(r.s.currentMoveId, 'd3e4-e8f7');
      r.cubit.goToMove('nao-existe');
      expect(r.s.speech, ['l2']);
    });

    test('◀ numa linha volta um passo de cada vez', () async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onMove('d3e4');
      await r.times(2);
      expect(r.s.speech, ['l2']);
      r.cubit.back();
      expect(r.s.speech, ['l1']);
      expect(r.s.fen, afterKe4);
      expect(r.s.transition.kind, TransitionKind.back);
      r.cubit.back();
      expect(r.s.speech, ['ok']);
    });
  });

  group('erro com refutação e jogo livre', () {
    Future<_Rig> refuted({FakeKpkOracle? oracle, ScriptDelay? delay}) async {
      final r = await _Rig.open(oracle: oracle, delay: delay);
      await r.times(3);
      await r.cubit.onMove('d3d4');
      return r;
    }

    test('mostra a refutação passo a passo e ◀ volta à pergunta', () async {
      final r = await refuted();
      expect(r.s.phase, ScriptPhase.refutacao);
      expect(r.s.speech, ['err1']);
      expect(r.s.lastMove, 'd3d4');
      expect(r.s.transition.kind, TransitionKind.move);
      await r.next();
      expect(r.s.speech, ['err2']);
      expect(r.s.lastMove, 'e8e7');
      expect(r.s.fen, afterKd4Ke7);
      r.cubit.back();
      expect(r.s.phase, ScriptPhase.pergunta);
      expect(r.s.movable, Side.white);
      expect(r.s.fen, exampleOneFen);
    });

    test('depois da refutação segue o jogo livre, já perdido', () async {
      final r = await refuted();
      await r.times(2);
      expect(r.s.phase, ScriptPhase.livrePerdido);
      expect(r.s.speech, ['free']);
      expect(r.s.fen, afterKd4Ke7);
      expect(r.s.movable, Side.white);
      expect(r.s.primary, isNull);
      // Todo jogo livre tem Linha principal, também depois do erro previsto.
      expect(r.s.secondary, ScriptAction.linhaPrincipal);
      await r.cubit.onMove('g3g4');
      expect(r.s.secondary, ScriptAction.linhaPrincipal);
    });

    test('a máquina responde sem comentar o lance do aluno', () async {
      final r = await refuted();
      await r.times(2);
      await r.cubit.onMove('g3g4');
      expect(r.s.phase, ScriptPhase.livrePerdido);
      expect(r.s.speech, ['free']);
      expect(r.s.machineThinking, isFalse);
      expect(r.s.lastMove, isNot('g3g4'));
      expect(r.s.movable, Side.white);
      expect(r.s.fen, isNot(afterKd4Ke7));
    });

    test('enquanto a máquina pensa o tabuleiro fica bloqueado', () async {
      final gate = Completer<void>();
      final r = await refuted(delay: (_) => gate.future);
      await r.times(2);
      final move = r.cubit.onMove('g3g4');
      await Future<void>.delayed(Duration.zero);
      expect(r.s.machineThinking, isTrue);
      expect(r.s.movable, isNull);
      expect(r.s.lastMove, 'g3g4');
      gate.complete();
      await move;
      expect(r.s.machineThinking, isFalse);
      expect(r.s.movable, Side.white);
    });

    test('◀ no jogo livre volta à pergunta', () async {
      final r = await refuted();
      await r.times(2);
      await r.cubit.onMove('g3g4');
      r.cubit.back();
      expect(r.s.phase, ScriptPhase.pergunta);
      expect(r.s.fen, exampleOneFen);
      expect(r.s.movable, Side.white);
    });

    test(
      'fim do jogo livre perdido: um botão só, Ver linha principal',
      () async {
        final r = await refuted();
        await r.times(2);
        var guard = 0;
        while (r.s.phase == ScriptPhase.livrePerdido &&
            r.s.movable != null &&
            guard++ < 200) {
          await r.anyMove();
        }
        expect(r.s.phase, ScriptPhase.livreFim);
        // Primeiro a fala do fim, sozinha; o convite vem no passo seguinte.
        expect(r.s.speech, hasLength(1));
        expect(r.s.speech.single, startsWith('fim.'));
        expect(r.s.primary, ScriptAction.continuar);
        expect(r.s.secondary, isNull);
        await r.next();
        expect(r.s.phase, ScriptPhase.livreFim);
        // Não cumpriu: o Viktor convida a ver a linha principal, num passo
        // só com a frase do link.
        expect(r.s.speech, [startsWith('verLinha.ganhar')]);
        expect(r.s.primary, ScriptAction.linhaPrincipal);
        expect(r.s.secondary, isNull);
        expect(r.s.movable, isNull);
        // ◀ volta à fala do fim.
        r.cubit.back();
        expect(r.s.speech.single, startsWith('fim.'));
        expect(r.s.primary, ScriptAction.continuar);
        await r.next();
        await r.cubit.onAction(ScriptAction.linhaPrincipal);
        expect(r.s.phase, ScriptPhase.linha);
        expect(r.s.transition.kind, TransitionKind.jump);
      },
    );
  });

  group('lance fora do roteiro', () {
    test(
      'que perde: refutação do gerador e depois jogo livre perdido',
      () async {
        final oracle = FakeKpkOracle(byFen: {afterKc3: KpkOutcome.draw});
        final r = await _Rig.open(oracle: oracle);
        await r.times(3);
        await r.cubit.onMove('d3c3');
        expect(r.s.phase, ScriptPhase.refutacao);
        expect(r.s.speech, ['foraPerde.ganhar']);
        expect(r.s.lastMove, 'd3c3');
        expect(r.s.fen, afterKc3);
        await r.next();
        expect(r.s.phase, ScriptPhase.livrePerdido);
        expect(r.s.speech, ['free']);
        expect(r.s.secondary, ScriptAction.linhaPrincipal);
        r.cubit.back();
        expect(r.s.phase, ScriptPhase.pergunta);
      },
    );

    test(
      'que mantém: jogo livre mantido; segue bem e depois estraga',
      () async {
        var bad = false;
        final oracle = FakeKpkOracle(rule: (_) => bad ? KpkOutcome.draw : null);
        final r = await _Rig.open(oracle: oracle);
        await r.times(3);
        await r.cubit.onMove('d3e3');
        expect(r.s.phase, ScriptPhase.livreMantido);
        expect(r.s.speech, ['foraMantem.ganhar']);
        expect(r.s.movable, Side.white);
        await r.anyMove();
        expect(r.s.phase, ScriptPhase.livreMantido);
        expect(r.s.speech, ['segueBem.ganhar']);
        bad = true;
        await r.anyMove();
        expect(r.s.phase, ScriptPhase.livrePerdido);
        expect(r.s.speech, ['estragou.ganhar']);
        bad = false;
        await r.anyMove();
        expect(r.s.phase, ScriptPhase.livrePerdido);
        expect(r.s.speech, ['estragou.ganhar']);
      },
    );

    test(
      'a fala do lance só vem com a resposta; antes, os pontinhos',
      () async {
        Completer<void>? gate;
        final r = await _Rig.open(
          delay: (_) => gate?.future ?? Future<void>.value(),
        );
        await r.times(3);
        await r.cubit.onMove('d3e3');
        expect(r.s.speech, ['foraMantem.ganhar']);
        gate = Completer<void>();
        final move = r.anyMove();
        await Future<void>.delayed(Duration.zero);
        // Pensando: a fala anterior fica (o balão mostra os pontinhos).
        expect(r.s.machineThinking, isTrue);
        expect(r.s.speech, ['foraMantem.ganhar']);
        gate.complete();
        await move;
        expect(r.s.machineThinking, isFalse);
        expect(r.s.speech, ['segueBem.ganhar']);
      },
    );

    test('Linha principal sai do jogo livre e mostra a linha', () async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onMove('d3e3');
      expect(r.s.secondary, ScriptAction.linhaPrincipal);
      await r.anyMove();
      expect(r.s.secondary, ScriptAction.linhaPrincipal);
      await r.cubit.onAction(ScriptAction.linhaPrincipal);
      expect(r.s.phase, ScriptPhase.linha);
      expect(r.s.transition.kind, TransitionKind.jump);
      r.cubit.back();
      expect(r.s.phase, ScriptPhase.pergunta);
      expect(r.s.fen, exampleOneFen);
    });

    test('◀ no jogo livre mantido volta à pergunta', () async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onMove('d3e3');
      r.cubit.back();
      expect(r.s.phase, ScriptPhase.pergunta);
    });

    test(
      'fim com o resultado mantido: volta à ideia e à linha do certo',
      () async {
        final oracle = FakeKpkOracle(
          rule: (position) =>
              position.board.occupied.size == 2 ? KpkOutcome.draw : null,
        );
        final r = await _Rig.open(json: _captureJson(), oracle: oracle);
        expect(r.s.phase, ScriptPhase.pergunta);
        expect(r.s.movable, Side.black);
        await r.cubit.onMove('g3g2');
        expect(r.s.phase, ScriptPhase.livreFim);
        expect(r.s.speech, ['fin.cap', 'voltaIdeia']);
        expect(r.s.primary, ScriptAction.linhaPrincipal);
        expect(r.s.secondary, isNull);
        expect(r.s.movable, isNull);
        await r.cubit.onAction(ScriptAction.linhaPrincipal);
        expect(r.s.phase, ScriptPhase.linha);
        expect(r.s.speech, ['ok']);
        expect(r.s.transition.kind, TransitionKind.jump);
        await r.next();
        expect(r.s.phase, ScriptPhase.fimEtapa);
      },
    );

    test('◀ no fim do jogo livre volta um quadro, à pergunta', () async {
      final oracle = FakeKpkOracle(
        rule: (position) =>
            position.board.occupied.size == 2 ? KpkOutcome.draw : null,
      );
      final r = await _Rig.open(json: _captureJson(), oracle: oracle);
      await r.cubit.onMove('g3g2');
      expect(r.s.phase, ScriptPhase.livreFim);
      r.cubit.back();
      expect(r.s.phase, ScriptPhase.pergunta);
      expect(r.s.fen, '8/8/8/8/8/6k1/6P1/4K3 b - - 0 1');
    });

    test(
      'fim sem o resultado: Ver linha principal, sem a volta à ideia',
      () async {
        // Rei contra rei é empate (T76: o juiz não pergunta ao oráculo sem
        // peão); com o objetivo de ganhar, capturar o peão não basta.
        final r = await _Rig.open(json: _captureJson(goal: 'ganhar'));
        await r.cubit.onMove('g3g2');
        expect(r.s.phase, ScriptPhase.refutacao);
        expect(r.s.speech, ['foraPerde.ganhar']);
        await r.next();
        expect(r.s.phase, ScriptPhase.livreFim);
        expect(r.s.speech, ['fin.cap']);
        // Não cumpriu: a fala do fim e, num passo sozinho, o convite à linha.
        expect(r.s.primary, ScriptAction.continuar);
        await r.next();
        expect(r.s.speech, isNot(contains('voltaIdeia')));
        expect(r.s.primary, ScriptAction.linhaPrincipal);
      },
    );
  });

  group('alternativo e fim da etapa', () {
    Future<_Rig> secondExample() async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onMove('d3e4');
      await r.times(4);
      return r;
    }

    test(
      'alternativo com salto de volta, depois o certo, em variante',
      () async {
        final r = await secondExample();
        expect(r.s.exampleIndex, 1);
        await r.next();
        expect(r.s.phase, ScriptPhase.pergunta);
        expect(r.s.movable, Side.black);
        await r.cubit.onMove('e8f7');
        expect(r.s.phase, ScriptPhase.linha);
        expect(r.s.speech, ['altA']);
        expect(r.s.moves.single.id, 'e8f7');
        expect(r.s.moves.single.variant, isTrue);
        await r.next();
        expect(r.s.speech, ['altBack']);
        expect(r.s.fen, exampleTwoFen);
        expect(r.s.transition.kind, TransitionKind.jump);
        await r.next();
        // O aluno não jogou o lance principal: nada de "certo", e sim a
        // linha principal com a mesma ideia (Gabriel, 14/10/2026).
        expect(r.s.speech, ['principal']);
        expect(r.s.lastMove, 'e8e7');
        await r.next();
        expect(r.s.phase, ScriptPhase.fimEtapa);
        expect(r.s.primary, ScriptAction.proximaEtapa);
      },
    );

    test(
      'o lance principal jogado pelo aluno continua com o "certo"',
      () async {
        final r = await secondExample();
        await r.next();
        await r.cubit.onMove('e8e7');
        expect(r.s.speech, ['okB']);
        expect(r.s.lastMove, 'e8e7');
      },
    );

    test(
      'erro do exemplo 2 leva ao jogo livre com a máquina de brancas',
      () async {
        final r = await secondExample();
        await r.next();
        await r.cubit.onMove('e8f8');
        expect(r.s.phase, ScriptPhase.refutacao);
        expect(r.s.speech, ['errB']);
        await r.next();
        expect(r.s.phase, ScriptPhase.livrePerdido);
        expect(r.s.speech, ['freeB']);
        // a máquina (brancas) jogou; agora é a vez do aluno (pretas)
        expect(r.s.movable, Side.black);
        expect(r.s.lastMove, isNotNull);
      },
    );

    test(
      'fim da etapa: Próxima etapa abre a seguinte e grava o ponto',
      () async {
        final r = await secondExample();
        await r.next();
        await r.cubit.onMove('e8e7');
        await r.next();
        expect(r.s.phase, ScriptPhase.fimEtapa);
        expect(r.s.primary, ScriptAction.proximaEtapa);
        await r.cubit.onAction(ScriptAction.proximaEtapa);
        expect(r.s.stageIndex, 1);
        expect(r.s.stageId, 'demos');
        expect(r.s.phase, ScriptPhase.entrada);
        // Na etapa 2 o ◀ fica ativo: volta ao fim da etapa 1.
        expect(r.s.canBack, isTrue);
        expect({for (final c in r.source.checkpoints) c.step}, {0, 1});
        r.cubit.back();
        expect(r.s.stageIndex, 0);
        expect(r.s.phase, ScriptPhase.fimEtapa);
        expect(r.s.demo, isNull);
      },
    );
  });

  group('etapa de demonstrações', () {
    test('sem pergunta: entrada e a linha direto, fim da etapa', () async {
      final r = await _Rig.open(stage: 1);
      expect(r.source.checkpoints.single.step, 1);
      expect(r.s.speech, ['d1a']);
      await r.next();
      expect(r.s.speech, ['d1b']);
      await r.next();
      expect(r.s.phase, ScriptPhase.fimEtapa);
      expect(r.s.speech, ['d1c']);
      expect(r.s.lastMove, 'd3e4');
      expect(r.s.primary, ScriptAction.proximaEtapa);
      expect(r.s.movable, isNull);
      expect([for (final m in r.s.moves) m.id], ['d3e4']);
    });
  });

  group('demonstração automática', () {
    test('etapa 1: a fala de Continuar anda sozinha, sem ↻ nem ⏮; a '
        'pergunta espera o aluno', () async {
      final r = await _Rig.open();
      expect(r.s.phase, ScriptPhase.entrada);
      final first = r.s.demo!;
      expect(first.full, isFalse);
      expect(first.playing, isTrue);
      expect(first.ended, isFalse);
      expect(r.pending.single.duration, LessonScriptCubit.theoryReadTime('e1'));
      // A entrada passa sozinha até a pergunta, que não tem relógio.
      for (var i = 0; i < 5 && r.s.phase != ScriptPhase.pergunta; i++) {
        await r.elapse();
      }
      expect(r.s.phase, ScriptPhase.pergunta);
      expect(r.s.demo, isNull);
      expect(r.pending, isEmpty);
      // Depois do lance certo, a linha volta a andar sozinha.
      await r.cubit.onMove('d3e4');
      expect(r.s.phase, ScriptPhase.linha);
      expect(r.s.demo!.full, isFalse);
      expect(r.pending, hasLength(1));
    });

    test('etapa 1: a refutação de um erro espera o aluno', () async {
      final r = await _Rig.open();
      await _toQuestion(r);
      await r.cubit.onMove('d3d4');
      expect(r.s.phase, ScriptPhase.refutacao);
      expect(r.s.demo, isNull);
      expect(r.pending, isEmpty);
    });

    test('etapa 1: ⏸ vale até o passo que espera o aluno; voz e ◀ como na '
        'demonstração', () async {
      final r = await _Rig.open();
      r.cubit.demoToggle();
      expect(r.s.demo!.playing, isFalse);
      expect(r.pending, isEmpty);
      await r.next();
      expect(r.s.demo!.playing, isFalse);
      expect(r.pending, isEmpty);
      r.cubit.demoToggle();
      r.cubit.demoVoice(speaking: true);
      expect(r.s.demo!.speaking, isTrue);
      r.cubit.demoVoice(speaking: false);
      expect(r.pending.single.duration, LessonScriptCubit.theoryVoicePause);
      // ◀: quem volta quer reler, o passo para.
      r.cubit.back();
      expect(r.s.demo!.playing, isFalse);
      expect(r.pending, isEmpty);
    });

    test('anda sozinha pelo tempo de leitura até o fim da etapa', () async {
      final r = await _Rig.open(stage: 1);
      final first = r.s.demo!;
      expect(first.playing, isTrue);
      expect(first.ended, isFalse);
      expect(first.progress, 0);
      expect(first.remaining, LessonScriptCubit.readTime('d1a'));
      expect(first.canStepBack, isFalse);
      expect(r.pending.single.duration, LessonScriptCubit.readTime('d1a'));
      await r.elapse();
      expect(r.s.speech, ['d1b']);
      expect(r.s.demo!.tick, greaterThan(first.tick));
      await r.elapse();
      expect(r.s.phase, ScriptPhase.fimEtapa);
      expect(r.s.demo!.ended, isTrue);
      expect(r.s.demo!.playing, isFalse);
      expect(r.s.demo!.canStepBack, isTrue);
      expect(r.s.primary, ScriptAction.proximaEtapa);
      expect(r.pending, isEmpty);
    });

    test('voz: falando, o relógio para; no fim, só a pausa', () async {
      final r = await _Rig.open(stage: 1);
      r.now.advance(const Duration(seconds: 1));
      r.cubit.demoVoice(speaking: true);
      expect(r.s.demo!.speaking, isTrue);
      // Só o teto de segurança contra o TTS travado.
      expect(r.pending.single.duration, LessonScriptCubit.speechCap('d1a'));
      r.cubit.demoVoice(speaking: false);
      expect(r.s.demo!.speaking, isFalse);
      expect(r.s.demo!.remaining, LessonScriptCubit.voicePause);
      expect(r.pending.single.duration, LessonScriptCubit.voicePause);
      await r.elapse();
      expect(r.s.speech, ['d1b']);
      // Passo novo: sem voz, volta o tempo de leitura.
      expect(r.s.demo!.speaking, isFalse);
      expect(r.pending.single.duration, LessonScriptCubit.readTime('d1b'));
    });

    test('voz com a demonstração pausada: no fim, espera o ▶', () async {
      final r = await _Rig.open(stage: 1);
      r.cubit.demoVoice(speaking: true);
      r.cubit.demoToggle();
      expect(r.s.demo!.playing, isFalse);
      r.cubit.demoVoice(speaking: false);
      expect(r.pending, isEmpty);
      r.cubit.demoToggle();
      expect(r.pending.single.duration, LessonScriptCubit.voicePause);
    });

    test('▶ com a voz falando não agenda o passo', () async {
      final r = await _Rig.open(stage: 1);
      r.cubit.demoToggle();
      r.cubit.demoVoice(speaking: true);
      r.cubit.demoToggle();
      expect(r.s.demo!.playing, isTrue);
      expect(r.pending.single.duration, LessonScriptCubit.speechCap('d1a'));
    });

    test('TTS travado falando: no teto, o passo segue como se a voz tivesse '
        'acabado', () async {
      final r = await _Rig.open(stage: 1);
      r.cubit.demoVoice(speaking: true);
      await r.elapse();
      expect(r.s.speech, ['d1a']);
      expect(r.s.demo!.speaking, isFalse);
      expect(r.pending.single.duration, LessonScriptCubit.voicePause);
      await r.elapse();
      expect(r.s.speech, ['d1b']);
      // O fim que chega atrasado não volta nada.
      r.cubit.demoVoice(speaking: false);
      expect(r.s.speech, ['d1b']);
      expect(r.pending.single.duration, LessonScriptCubit.readTime('d1b'));
    });

    test('o teto não corre com a demonstração pausada nem no fundo', () async {
      final r = await _Rig.open(stage: 1);
      r.cubit.demoVoice(speaking: true);
      r.cubit.demoToggle();
      expect(r.pending, isEmpty);
      r.cubit.demoToggle();
      r.cubit.pauseForBackground();
      expect(r.pending, isEmpty);
      r.cubit.resumeFromBackground();
      expect(r.pending.single.duration, LessonScriptCubit.speechCap('d1a'));
    });

    test('voz fora do passo automático não faz nada', () async {
      final r = await _Rig.open();
      await _toQuestion(r);
      r.cubit.demoVoice(speaking: true);
      expect(r.s.demo, isNull);
    });

    test('segundo plano: o relógio para onde está e segue na volta, sem '
        'pausar', () async {
      final r = await _Rig.open(stage: 1);
      final total = LessonScriptCubit.readTime('d1a');
      r.now.advance(const Duration(seconds: 1));
      r.cubit.pauseForBackground();
      expect(r.pending, isEmpty);
      // Uma hora no fundo não conta.
      r.now.advance(const Duration(hours: 1));
      r.cubit.pauseForBackground();
      r.cubit.resumeFromBackground();
      expect(r.s.speech, ['d1a']);
      expect(r.s.demo!.playing, isTrue);
      expect(r.s.demo!.remaining, total - const Duration(seconds: 1));
      expect(r.pending.single.duration, total - const Duration(seconds: 1));
      await r.elapse();
      expect(r.s.speech, ['d1b']);
    });

    test('segundo plano com a demonstração pausada: volta pausada', () async {
      final r = await _Rig.open(stage: 1);
      r.cubit.demoToggle();
      r.cubit.pauseForBackground();
      r.cubit.resumeFromBackground();
      expect(r.s.demo!.playing, isFalse);
      expect(r.pending, isEmpty);
    });

    test('a voz que acaba no fundo só agenda na volta', () async {
      final r = await _Rig.open(stage: 1);
      r.cubit.demoVoice(speaking: true);
      r.cubit.pauseForBackground();
      r.cubit.demoVoice(speaking: false);
      expect(r.pending, isEmpty);
      r.cubit.resumeFromBackground();
      expect(r.pending.single.duration, LessonScriptCubit.voicePause);
    });

    test('segundo plano fora do passo automático não muda o estado', () async {
      final r = await _Rig.open();
      await _toQuestion(r);
      final before = r.s;
      r.cubit.pauseForBackground();
      r.cubit.resumeFromBackground();
      expect(r.s, before);
    });

    test(
      'fechar de verdade reabre o início da demonstração pela rota padrão',
      () async {
        final r = await _Rig.open(stage: 1);
        await r.elapse();
        final saved = r.source.checkpoints.last;
        expect(saved.lessonId, _lessonId);
        expect(saved.part, _partId);
        expect(saved.open, isTrue);
        // A rota continua padrão; o Cubit recupera o cursor persistido.
        final location = launchLocation(
          endgames: EndgameProgress(ongoing: saved),
        );
        expect(Uri.parse(location).queryParameters['part'], _partId);
        final route = Uri.parse(
          Routes.endgameLessonScript(_lessonId, part: _partId),
        );
        final stage = int.parse(route.queryParameters['etapa']!);
        expect(stage, 0);
        final reopened = await _Rig.open(stage: stage, checkpoint: saved);
        expect(reopened.s.stageIndex, 1);
        expect(reopened.s.speech, ['d1a']);
        expect(reopened.s.fen, scriptFixture().stages[1].examples[0].fen);
        expect(reopened.s.demo!.full, isTrue);
      },
    );

    test('⏸ guarda o tempo decorrido; ▶ retoma com o que falta', () async {
      final r = await _Rig.open(stage: 1);
      final total = LessonScriptCubit.readTime('d1a');
      r.now.advance(const Duration(seconds: 1));
      r.cubit.demoToggle();
      expect(r.s.demo!.playing, isFalse);
      expect(r.s.demo!.remaining, total - const Duration(seconds: 1));
      expect(r.s.demo!.progress, closeTo(1000 / total.inMilliseconds, 1e-9));
      expect(r.pending, isEmpty);
      r.now.advance(const Duration(minutes: 1));
      r.cubit.demoToggle();
      expect(r.s.demo!.playing, isTrue);
      expect(r.pending.single.duration, total - const Duration(seconds: 1));
      await r.elapse();
      expect(r.s.speech, ['d1b']);
    });

    test('⏭ com a demonstração pausada segue pausada', () async {
      final r = await _Rig.open(stage: 1);
      r.cubit.demoToggle();
      await r.next();
      expect(r.s.speech, ['d1b']);
      expect(r.s.demo!.playing, isFalse);
      expect(r.s.demo!.progress, 0);
      expect(r.pending, isEmpty);
    });

    test('⏮ desfaz o lance animando e pausa', () async {
      final r = await _Rig.open(stage: 1);
      await r.elapse();
      await r.elapse();
      r.cubit.demoStepBack();
      expect(r.s.fen, exampleOneFen);
      expect(r.s.speech, ['d1b']);
      expect(r.s.transition.kind, TransitionKind.back);
      expect(r.s.transition.ucis, ['d3e4']);
      expect(r.s.demo!.playing, isFalse);
      expect(r.s.demo!.canStepBack, isFalse);
      expect(r.pending, isEmpty);
    });

    test('↻ recomeça o exemplo andando', () async {
      final r = await _Rig.open(stage: 1);
      await r.elapse();
      await r.elapse();
      await r.cubit.demoRepeat();
      expect(r.s.speech, ['d1a']);
      expect(r.s.demo!.playing, isTrue);
      expect(r.s.demo!.ended, isFalse);
      expect(r.s.moves, isEmpty);
      expect(r.pending, hasLength(1));
    });

    test('◀ pausa; no começo da etapa 2 volta ao começo da 1', () async {
      final r = await _Rig.open(stage: 1);
      await r.elapse();
      r.cubit.back();
      expect(r.s.speech, ['d1a']);
      expect(r.s.demo!.playing, isFalse);
      expect(r.pending, isEmpty);
      r.cubit.back();
      await Future<void>.delayed(Duration.zero);
      expect(r.s.stageIndex, 0);
      expect(r.s.phase, ScriptPhase.entrada);
      expect(r.s.demo!.full, isFalse);
    });

    test('fechar cancela o timer', () async {
      final r = await _Rig.open(stage: 1);
      final timer = r.pending.single;
      await r.cubit.close();
      expect(timer.isActive, isFalse);
    });
  });

  group('prática', () {
    test('abre com a vez do aluno e sem botões', () async {
      final r = await _Rig.open(stage: 2);
      expect(r.s.phase, ScriptPhase.praticaVez);
      expect(r.s.speech, ['p.t']);
      expect(r.s.movable, Side.white);
      expect(r.s.primary, isNull);
      expect(r.s.secondary, isNull);
      expect(r.s.fen, practiceFen);
      expect(r.s.moves, isEmpty);
    });

    test('lance que mantém: "certo" e a máquina responde', () async {
      final r = await _Rig.open(stage: 2);
      await r.cubit.onMove('f3e3');
      expect(r.s.speech, ['certo']);
      expect(r.s.tone, ScriptTone.good);
      expect(r.s.movable, Side.white);
      expect(r.s.lastMove, isNot('f3e3'));
    });

    test('lance que perde: mostra, explica, joga a refutação e oferece '
        'Tentar novamente', () async {
      final oracle = FakeKpkOracle(
        rule: (position) => position.fen.startsWith('4k3/8/8/8/5K2/1P6/8/8')
            ? KpkOutcome.draw
            : null,
      );
      final r = await _Rig.open(stage: 2, oracle: oracle);
      final seen = <LessonScriptState>[];
      final sub = r.cubit.stream.listen(seen.add);
      await r.cubit.onMove('f3f4');
      await sub.cancel();
      final shown = seen.first;
      expect(shown.lastMove, 'f3f4');
      expect(shown.tone, ScriptTone.bad);
      expect(shown.speech.single, startsWith('refuta.ganhar 1.Rf4'));
      expect(shown.movable, isNull);
      expect(shown.primary, isNull);
      expect(r.s.phase, ScriptPhase.praticaFim);
      expect(r.s.primary, ScriptAction.tentarDeNovo);
      expect(r.s.movable, isNull);
      await r.cubit.onAction(ScriptAction.tentarDeNovo);
      expect(r.s.fen, practiceFen);
      expect(r.s.movable, Side.white);
      expect(r.s.primary, isNull);
    });

    test(
      'erro jogo usa KPK para solução e nunca usa posição refutada como origem',
      () async {
        final oracle = FakeKpkOracle(
          rule: (p) => p.fen.startsWith('4k3/8/8/8/5K2/1P6/8/8')
              ? KpkOutcome.draw
              : null,
        );
        final r = await _Rig.open(stage: 2, oracle: oracle);
        await r.cubit.onMove('f3f4');
        await r.cubit.onAction(ScriptAction.verResposta);
        expect(r.s.fen, practiceFen);
        expect(r.cubit.showingPracticeSolution, true);
        expect(r.s.arrows, hasLength(1));
        final arrow = r.s.arrows.single;
        final position = Chess.fromSetup(Setup.parseFen(r.s.fen));
        expect(position.isLegal(Move.parse('${arrow.from}${arrow.to}')!), true);
        final before = r.s;
        r.cubit.pauseForBackground();
        r.cubit.resumeFromBackground();
        expect(r.s, before);
      },
    );

    test('começa pela máquina quando a vez é dela', () async {
      final r = await _Rig.open(stage: 2);
      // 2º exemplo: o aluno joga de pretas e a vez já é dele
      expect(r.s.movable, Side.white);
      final other = Map<String, dynamic>.from(_practiceJson());
      final example =
          (((other['etapas'] as List).first as Map)['exemplos'] as List).first
              as Map;
      example['fen'] = '4k3/6P1/8/8/8/8/8/4K3 b - - 0 1';
      final machineFirst = await _Rig.open(json: other);
      expect(machineFirst.s.phase, ScriptPhase.praticaVez);
      expect(machineFirst.s.movable, Side.white);
      expect(machineFirst.s.lastMove, isNotNull);
    });

    test(
      'objetivo cumprido: sucesso e Continuar; no último, duas saídas',
      () async {
        final r = await _Rig.open(json: _practiceJson());
        await r.cubit.onMove('g7g8');
        expect(r.s.phase, ScriptPhase.praticaFim);
        expect(r.s.speech, ['sucesso.ganhar']);
        expect(r.s.tone, ScriptTone.good);
        expect(r.s.primary, ScriptAction.continuar);
        expect(r.s.secondary, isNull);
        await r.next();
        expect(r.s.exampleIndex, 1);
        expect(r.s.phase, ScriptPhase.praticaVez);
        expect(r.s.speech, ['p2.t']);
        await r.cubit.onMove('g7g8');
        expect(r.s.phase, ScriptPhase.praticaFim);
        expect(r.s.primary, ScriptAction.proximaParte);
        expect(r.s.secondary, ScriptAction.reverIdeia);
        expect(r.s.outcome, isNull);
        await r.cubit.onAction(ScriptAction.proximaParte);
        expect(r.source.completed, ['$_lessonId/$_partId']);
        expect(r.s.outcome?.nextPart, 'next');
      },
    );

    test('troca de lado: Viktor anuncia e o tabuleiro gira antes', () async {
      final json = _practiceJson();
      final second =
          (((json['etapas'] as List).first as Map)['exemplos'] as List)[1]
              as Map<String, dynamic>;
      second['fen'] = '4k3/8/8/8/8/8/6p1/4K3 b - - 0 1';
      second['vira'] = true;
      second['pratica'] = {
        ...(second['pratica'] as Map<String, dynamic>),
        'maquina': 'w',
      };
      final r = await _Rig.open(json: json);
      await r.cubit.onMove('g7g8');
      final seen = <LessonScriptState>[];
      final sub = r.cubit.stream.listen(seen.add);
      await r.next();
      await sub.cancel();
      final notice = seen.firstWhere((s) => s.speech.join().contains('troca'));
      expect(notice.speech.single, endsWith('troca.black'));
      expect(notice.orientation, Side.black);
      // Um crossfade só: o anúncio já vem na posição nova, sem a lista da
      // posição que acabou.
      expect(notice.fen, second['fen']);
      expect(notice.transition.kind, TransitionKind.jump);
      expect(notice.moves, isEmpty);
      expect(notice.lastMove, isNull);
      expect(notice.movable, isNull);
      expect(notice.primary, isNull);
      expect(r.s.exampleIndex, 1);
      expect(r.s.phase, ScriptPhase.praticaVez);
      expect(r.s.speech, ['p2.t']);
      expect(r.s.orientation, Side.black);
      expect(r.s.movable, Side.black);
    });

    test('mesmo lado: sem anúncio de troca', () async {
      final r = await _Rig.open(json: _practiceJson());
      await r.cubit.onMove('g7g8');
      final seen = <LessonScriptState>[];
      final sub = r.cubit.stream.listen(seen.add);
      await r.next();
      await sub.cancel();
      expect(seen.where((s) => s.speech.join().contains('troca')), isEmpty);
    });

    test('Rever a ideia volta à primeira etapa', () async {
      final r = await _Rig.open(json: _practiceJson());
      await r.cubit.onMove('g7g8');
      await r.next();
      await r.cubit.onMove('g7g8');
      await r.cubit.onAction(ScriptAction.reverIdeia);
      expect(r.s.stageIndex, 0);
      expect(r.s.exampleIndex, 0);
      expect(r.source.completed, isEmpty);
      expect(r.source.checkpoints.last.step, 0);
    });

    test('objetivo não cumprido: fala do fim e Voltar ao início', () async {
      final json = _practiceJson(fen: '8/8/8/8/1k6/8/P7/K7 w - - 0 1');
      final r = await _Rig.open(json: json);
      await r.cubit.onMove('a2a3');
      expect(r.s.phase, ScriptPhase.praticaFim);
      expect(r.s.speech, ['fim.capturado']);
      expect(r.s.primary, ScriptAction.voltarInicio);
      expect(r.s.secondary, ScriptAction.verResposta);
      await r.cubit.onAction(ScriptAction.voltarInicio);
      expect(r.s.phase, ScriptPhase.praticaVez);
      expect(r.s.fen, '8/8/8/8/1k6/8/P7/K7 w - - 0 1');
      expect(r.s.exampleIndex, 0);
      expect(r.s.movable, Side.white);
    });
  });

  group('lista da partida (jogo livre e prática)', () {
    List<ScriptMoveEntry> game(_Rig r) =>
        r.s.moves.where((m) => m.id.startsWith('g:')).toList();
    List<String> ids(_Rig r) => [for (final m in game(r)) m.id];

    Future<_Rig> free() async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onMove('d3d4');
      await r.times(2);
      await r.cubit.onMove('g3g4');
      return r;
    }

    test('refutação: a partida na lista, "?" no erro previsto', () async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onMove('d3d4');
      expect(ids(r), ['g:1']);
      expect(game(r).first.symbol, '?');
      expect(game(r).first.depth, 0);
      expect(r.s.currentMoveId, 'g:1');
      await r.next();
      expect(ids(r), ['g:1', 'g:2']);
      expect(game(r)[1].symbol, isNull);
      expect(r.s.currentMoveId, 'g:2');
      await r.next();
      expect(r.s.phase, ScriptPhase.livrePerdido);
      expect(r.s.currentMoveId, 'g:2');
      await r.cubit.onMove('g3g4');
      expect(ids(r), ['g:1', 'g:2', 'g:3', 'g:4']);
      expect(r.s.currentMoveId, 'g:4');
      expect(game(r).every((m) => m.depth == 0), isTrue);
    });

    test('lance fora que mantém: na lista, sem "?"', () async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onMove('d3e3');
      expect(ids(r), ['g:1', 'g:2']);
      expect(game(r).first.symbol, isNull);
      expect(r.s.currentMoveId, 'g:2');
    });

    test('toque num lance anterior e outro lance abre sublinha', () async {
      final r = await free();
      await r.cubit.goToMove('g:2');
      expect(r.s.phase, ScriptPhase.livrePerdido);
      expect(r.s.fen, afterKd4Ke7);
      expect(r.s.movable, Side.white);
      expect(r.s.speech, ['free']);
      expect(r.s.currentMoveId, 'g:2');
      expect(r.s.transition.kind, TransitionKind.jump);
      await r.cubit.onMove('d4e4');
      // A sublinha vem logo depois do lance trocado (Lichess).
      expect(ids(r), ['g:1', 'g:2', 'g:3', 'g:5', 'g:6', 'g:4']);
      final sub = game(r)[3];
      expect(sub.depth, 1);
      expect(sub.startsVariant, isTrue);
      expect(game(r)[4].depth, 1);
      expect(r.s.currentMoveId, 'g:6');
      expect(r.s.movable, Side.white);
      await r.cubit.goToMove('g:4');
      expect(r.s.currentMoveId, 'g:4');
      expect(r.s.movable, Side.white);
      // O mesmo lance de antes segue a linha que já existe.
      await r.cubit.goToMove('g:2');
      await r.cubit.onMove('g3g4');
      expect(r.s.currentMoveId, 'g:4');
      expect(ids(r), hasLength(6));
    });

    test('toque no lance da máquina não a faz jogar de novo', () async {
      final r = await free();
      await r.cubit.goToMove('g:3');
      expect(r.s.movable, isNull);
      expect(r.s.machineThinking, isFalse);
      expect(ids(r), hasLength(4));
    });

    test('na refutação a lista só mostra', () async {
      final r = await _Rig.open();
      await r.times(3);
      await r.cubit.onMove('d3d4');
      await r.next();
      await r.cubit.goToMove('g:1');
      expect(r.s.phase, ScriptPhase.refutacao);
      expect(r.s.currentMoveId, 'g:2');
    });

    test('fim: o resultado no último lance; ◀ e toque voltam a ele', () async {
      final r = await free();
      var guard = 0;
      while (r.s.phase == ScriptPhase.livrePerdido &&
          r.s.movable != null &&
          guard++ < 200) {
        await r.anyMove();
      }
      expect(r.s.phase, ScriptPhase.livreFim);
      final last = game(r).last;
      expect(last.id, r.s.currentMoveId);
      expect(last.result, isIn(['½–½', '1–0', '0–1']));
      expect(game(r).where((m) => m.result != null), hasLength(1));
      r.cubit.back();
      expect(r.s.phase, ScriptPhase.livrePerdido);
      expect(r.s.currentMoveId, isNot(last.id));
      expect(game(r).last.result, isNotNull);
      await r.cubit.goToMove(last.id);
      expect(r.s.phase, ScriptPhase.livreFim);
      expect(r.s.primary, ScriptAction.continuar);
      expect(r.s.movable, isNull);
    });

    test('prática: lista, toque num lance e ◀ com o cursor', () async {
      final r = await _Rig.open(stage: 2);
      await r.cubit.onMove('f3e3');
      expect(ids(r), ['g:1', 'g:2']);
      expect(r.s.currentMoveId, 'g:2');
      await r.cubit.goToMove('g:1');
      expect(r.s.phase, ScriptPhase.praticaVez);
      expect(r.s.currentMoveId, 'g:1');
      expect(r.s.movable, isNull);
      expect(r.s.speech, ['p.t']);
      expect(ids(r), hasLength(2));
      await r.cubit.goToMove('g:2');
      expect(r.s.movable, Side.white);
      r.cubit.back();
      expect(r.s.currentMoveId, 'g:1');
      r.cubit.back();
      expect(r.s.currentMoveId, 'g:2');
    });

    test('prática que acaba: resultado na lista', () async {
      final r = await _Rig.open(json: _practiceJson());
      await r.cubit.onMove('g7g8');
      expect(game(r).single.result, '1–0');
      expect(game(r).single.san, startsWith('g8=Q'));
    });
  });

  group('curiosidades', () {
    test('resolve a referência por id e o jogador em linha', () async {
      const book = Reference(
        id: 'book1',
        kind: 'book',
        fields: {'title': 'Um livro'},
      );
      final r = await _Rig.open(refs: const [book]);
      final cur = r.s.curiosities!;
      expect(cur.text, 'cur.t');
      expect(cur.quote, 'cur.q');
      expect(cur.quoteAuthor, 'Alguém');
      expect(cur.references.map((e) => e.title), ['Um livro', 'Ada Lovelace']);
      expect(cur.references.last.kind, 'player');
    });

    test(
      'id que a aula não tem fica de fora; exemplo sem curiosidade, nulo',
      () async {
        final r = await _Rig.open();
        expect(r.s.curiosities!.references.map((e) => e.title), [
          'Ada Lovelace',
        ]);
        final demo = await _Rig.open(stage: 1);
        expect(demo.s.curiosities, isNull);
      },
    );
  });

  group('fins da prática', () {
    // O motor de teste joga o primeiro lance legal; o rei preto vai a a1 e
    // fica indo e voltando entre a1 e a2 enquanto o branco faz o mesmo.
    Map<String, dynamic> repetitionJson({Map<String, dynamic>? ends}) => {
      'licao': _lessonId,
      'parte': _partId,
      'etapas': [
        {
          'id': 'pratica',
          'exemplos': [
            {
              'id': 'pr',
              'fen': '8/8/8/7P/8/k7/8/6K1 w - - 0 1',
              'vira': false,
              'objetivo': 'ganhar',
              'pratica': {
                'tipo': 'jogo',
                't': 'pr.t',
                'maquina': 'b',
                'limite': 40,
                'fins': ?ends,
              },
              'entrada': <dynamic>[],
              'linha': <dynamic>[],
              'fim': 'proximo',
            },
          ],
        },
      ],
    };

    Future<_Rig> repeat(Map<String, dynamic>? ends) async {
      final r = await _Rig.open(
        json: repetitionJson(ends: ends),
        opponent: FakeOpponentRepository(),
      );
      for (var i = 0; i < 20 && r.s.phase == ScriptPhase.praticaVez; i++) {
        await r.cubit.onMove(i.isEven ? 'g1h1' : 'h1g1');
      }
      return r;
    }

    test('repetição com fins.repeticao: fala própria', () async {
      final r = await repeat({'repeticao': 'pr.fim.rep'});
      expect(r.s.phase, ScriptPhase.praticaFim);
      expect(r.s.speech, ['pr.fim.rep']);
      expect(r.s.primary, ScriptAction.voltarInicio);
    });

    test('repetição sem fins: a genérica', () async {
      final r = await repeat(null);
      expect(r.s.phase, ScriptPhase.praticaFim);
      expect(r.s.speech, ['fim.repeticao']);
    });
  });

  group('objetivo mate (contra o motor)', () {
    test('o mate cumpre o objetivo e fecha a prática', () async {
      final engine = FakeOpponentRepository();
      final r = await _Rig.open(json: _mateJson(_rooksFen), opponent: engine);
      expect(r.s.phase, ScriptPhase.praticaVez);
      expect(r.s.speech, ['pm.t']);
      expect(r.s.movable, Side.white);
      await r.cubit.onMove('g1g8');
      expect(r.s.phase, ScriptPhase.praticaFim);
      expect(r.s.speech, ['sucesso.mate']);
      expect(r.s.tone, ScriptTone.good);
      expect(r.s.primary, ScriptAction.proximaParte);
      expect(r.s.moves.last.result, '1–0');
      expect(engine.requests, isEmpty);
    });

    test('sem julgamento: o lance passa e o Stockfish responde', () async {
      final engine = FakeOpponentRepository();
      final r = await _Rig.open(json: _mateJson(_rooksFen), opponent: engine);
      await r.cubit.onMove('a1b1');
      expect(engine.requests, ['k7/7R/8/8/8/8/8/1K4R1 b - - 1 1']);
      expect(engine.kinds, [OpponentKind.stockfish]);
      expect(engine.thinkTimes, [LessonScriptCubit.engineTime]);
      expect(r.s.phase, ScriptPhase.praticaVez);
      expect(r.s.lastMove, 'a8b8');
      expect(r.s.speech, ['pm.t']);
      expect(r.s.tone, ScriptTone.neutral);
      expect(r.s.movable, Side.white);
    });

    test('afogamento é fracasso: volta ao início', () async {
      final r = await _Rig.open(
        json: _mateJson('k7/8/1K6/8/8/8/8/2Q5 w - - 0 1'),
        opponent: FakeOpponentRepository(),
      );
      await r.cubit.onMove('c1c7');
      expect(r.s.phase, ScriptPhase.praticaFim);
      expect(r.s.speech, ['fim.afogado']);
      expect(r.s.primary, ScriptAction.voltarInicio);
      expect(r.s.moves.last.result, '½–½');
    });

    test('o motor captura a última peça: material insuficiente', () async {
      final r = await _Rig.open(
        json: _mateJson('k7/1R6/8/8/8/8/8/K7 w - - 0 1'),
        opponent: FakeOpponentRepository(),
      );
      await r.cubit.onMove('a1a2');
      expect(r.s.lastMove, 'a8b7');
      expect(r.s.phase, ScriptPhase.praticaFim);
      expect(r.s.speech, ['fim.insuficiente']);
      expect(r.s.primary, ScriptAction.voltarInicio);
    });

    test(
      'jogo terminado sem meta mostra solução desde o FEN inicial por motor',
      () async {
        const fen = 'k7/8/1K6/8/8/8/8/2Q5 w - - 0 1';
        final r = await _Rig.open(
          json: _mateJson(fen),
          opponent: FakeOpponentRepository(),
        );
        await r.cubit.onMove('c1c7');
        expect(r.s.secondary, ScriptAction.verResposta);
        await r.cubit.onAction(ScriptAction.verResposta);
        expect(r.s.fen, fen);
        expect(r.cubit.practiceIssue, isNull);
        expect(r.s.arrows, hasLength(1));
      },
    );

    test('solução jogo sem tabela nem motor fica indisponível, nunca primeiro legal', () async {
      const fen = 'k7/8/1K6/8/8/8/8/2Q5 w - - 0 1';
      final r = await _Rig.open(json: _mateJson(fen));
      await r.cubit.onMove('c1c7');
      await r.cubit.onAction(ScriptAction.verResposta);
      expect(r.s.fen, fen);
      expect(r.s.arrows, isEmpty);
      expect(r.s.moves, isEmpty);
      expect(r.cubit.practiceIssue, ScriptPracticeIssue.solutionUnavailable);
      await r.cubit.retryPracticeIssue();
      expect(r.cubit.practiceIssue, ScriptPracticeIssue.solutionUnavailable);
    });

    test('requisição de solução bloqueia input concorrente e sair cancela resultado tardio', () async {
      const fen = 'k7/8/1K6/8/8/8/8/2Q5 w - - 0 1';
      final engine = FakeOpponentRepository();
      final r = await _Rig.open(json: _mateJson(fen), opponent: engine);
      await r.cubit.onMove('c1c7');
      engine.hold();
      final showing = r.cubit.onAction(ScriptAction.verResposta);
      await Future<void>.delayed(Duration.zero);
      expect(r.s.machineThinking, true);
      expect(r.s.movable, isNull);
      await r.cubit.onMove('c1c7');
      expect(r.s.moves, isEmpty);
      await r.cubit.leave();
      final left = r.s;
      engine.release();
      await showing;
      expect(r.s, left);
      expect(r.source.completed, isEmpty);
    });

    test('o motor falha: erro honesto, sem lance inventado, e retry', () async {
      final engine = FakeOpponentRepository()..failNext = true;
      final r = await _Rig.open(json: _mateJson(_rooksFen), opponent: engine);
      await r.cubit.onMove('a1b1');
      expect(r.s.lastMove, 'a1b1');
      expect(r.s.movable, isNull);
      expect(r.s.machineThinking, false);
      expect(r.cubit.practiceIssue, ScriptPracticeIssue.opponentUnavailable);
      await r.cubit.retryPracticeIssue();
      expect(r.cubit.practiceIssue, isNull);
      expect(r.s.lastMove, 'a8b8');
      expect(r.s.movable, Side.white);
      final none = await _Rig.open(json: _mateJson(_rooksFen));
      await none.cubit.onMove('a1b1');
      expect(none.s.lastMove, 'a1b1');
      expect(none.cubit.practiceIssue, ScriptPracticeIssue.opponentUnavailable);
    });
  });

  group('analytics', () {
    test(
      'aula de final aberta por um caminho: aula_aberta + capítulo',
      () async {
        final analytics = FakeAnalyticsRepository();
        await _Rig.open(analytics: analytics, origin: 'home');
        final opened = analytics.eventsNamed('aula_aberta').single.params;
        expect(opened['aula_id'], _lessonId);
        expect(opened['tipo_aula'], 'finais');
        expect(opened['origem'], 'home');
        expect(opened['primeira_vez'], 'sim');
        expect(opened['retomada'], 'nao');
        final chapter = analytics.eventsNamed('aula_capitulo_inicio').single;
        expect(chapter.params['aula_id'], _lessonId);
        expect(chapter.params['capitulo_id'], _partId);
      },
    );

    test('final sem origem não repete o aula_aberta do hub', () async {
      final analytics = FakeAnalyticsRepository();
      await _Rig.open(analytics: analytics);
      expect(analytics.eventsNamed('aula_aberta'), isEmpty);
      expect(analytics.eventsNamed('aula_capitulo_inicio'), hasLength(1));
    });

    test('aula da Escola abre com origem trilha e marca escola', () async {
      final analytics = FakeAnalyticsRepository();
      await _Rig.open(analytics: analytics, endgame: false);
      final opened = analytics.eventsNamed('aula_aberta').single.params;
      expect(opened['tipo_aula'], 'escola');
      expect(opened['origem'], 'trilha');
    });

    test('aula já começada é retomada, não primeira vez', () async {
      final analytics = FakeAnalyticsRepository();
      await _Rig.open(
        analytics: analytics,
        origin: 'continuar',
        fresh: false,
        checkpoint: const LessonCheckpoint(
          lessonId: _lessonId,
          part: _partId,
          step: 0,
        ),
      );
      final opened = analytics.eventsNamed('aula_aberta').single.params;
      expect(opened['retomada'], 'sim');
      expect(opened['primeira_vez'], 'nao');
    });

    test('prática: exercicio_resultado e aula_capitulo_fim', () async {
      final analytics = FakeAnalyticsRepository();
      final r = await _Rig.open(json: _practiceJson(), analytics: analytics);
      await r.cubit.onMove('g7g8');
      final result = analytics.eventsNamed('exercicio_resultado').single.params;
      expect(result['aula_id'], _lessonId);
      expect(result['capitulo_id'], _partId);
      expect(result['tipo_passo'], 'mover');
      expect(result['acertou'], 'sim');
      expect(result['tentativas'], 1);
      await r.next();
      await r.cubit.onMove('g7g8');
      await r.cubit.onAction(ScriptAction.proximaParte);
      expect(analytics.eventsNamed('exercicio_resultado'), hasLength(2));
      final end = analytics.eventsNamed('aula_capitulo_fim').single.params;
      expect(end['aula_id'], _lessonId);
      expect(end['capitulo_id'], _partId);
      expect(end['exercicios'], 2);
      expect(end['erros'], 0);
      expect(end['dicas'], 0);
    });

    test('sair antes do fim loga aula_saida; depois do fim, não', () async {
      final analytics = FakeAnalyticsRepository();
      final r = await _Rig.open(analytics: analytics);
      await r.next();
      await r.cubit.leave();
      final left = analytics.eventsNamed('aula_saida').single.params;
      expect(left['aula_id'], _lessonId);
      expect(left['capitulo_id'], _partId);

      final done = FakeAnalyticsRepository();
      final d = await _Rig.open(json: _practiceJson(), analytics: done);
      await d.cubit.onMove('g7g8');
      await d.next();
      await d.cubit.onMove('g7g8');
      await d.cubit.onAction(ScriptAction.proximaParte);
      await d.cubit.leave();
      expect(done.eventsNamed('aula_saida'), isEmpty);
    });

    group('etapas (analytics-cursos)', () {
      test('abre a teoria: aula_etapa_inicio 1 de 3, sem retomada', () async {
        final analytics = FakeAnalyticsRepository();
        await _Rig.open(analytics: analytics);
        final start = analytics.eventsNamed('aula_etapa_inicio').single.params;
        expect(start['etapa'], 'teoria');
        expect(start['etapa_n'], 1);
        expect(start['etapas_total'], 3);
        expect(start['retomada'], 'nao');
        expect(start['revisao'], 'nao');
        expect(start['capitulo_id'], _partId);
      });

      test(
        'Próxima etapa fecha a teoria com o tempo e abre a demonstração',
        () async {
          final analytics = FakeAnalyticsRepository();
          final r = await _Rig.open(analytics: analytics);
          r.now.advance(const Duration(seconds: 30));
          await r.cubit.onAction(ScriptAction.proximaEtapa);
          final end = analytics.eventsNamed('aula_etapa_fim').single.params;
          expect(end['etapa'], 'teoria');
          expect(end['etapa_n'], 1);
          expect(end['tempo_s'], 30);
          final starts = analytics.eventsNamed('aula_etapa_inicio');
          expect(starts.map((e) => e.params['etapa']), [
            'teoria',
            'demonstracao',
          ]);
          expect(
            analytics.names.indexOf('aula_etapa_fim'),
            lessThan(analytics.names.lastIndexOf('aula_etapa_inicio')),
          );
        },
      );

      test('⏸/▶ da voz saem como pausa e retoma, com o instante', () async {
        final analytics = FakeAnalyticsRepository();
        final r = await _Rig.open(analytics: analytics);
        r.now.advance(const Duration(seconds: 5));
        r.cubit.demoToggle();
        r.cubit.demoToggle();
        final voz = analytics.eventsNamed('aula_voz_acao');
        expect(voz.map((e) => e.params['acao']), ['pausa', 'retoma']);
        expect(voz.first.params['etapa'], 'teoria');
        expect(voz.first.params['instante_s'], 5);
        expect(voz.first.params['capitulo_id'], _partId);
      });

      test('↻ e ⏮ na demonstração saem como repetir e voltar_lance', () async {
        final analytics = FakeAnalyticsRepository();
        final r = await _Rig.open(stage: 1, analytics: analytics);
        await r.elapse();
        await r.elapse();
        r.cubit.demoStepBack();
        await r.cubit.demoRepeat();
        final voz = analytics.eventsNamed('aula_voz_acao');
        expect(voz.map((e) => e.params['acao']), ['voltar_lance', 'repetir']);
        expect(voz.every((e) => e.params['etapa'] == 'demonstracao'), isTrue);
      });

      test('o tempo em segundo plano não conta no tempo da etapa', () async {
        final analytics = FakeAnalyticsRepository();
        final r = await _Rig.open(analytics: analytics);
        r.now.advance(const Duration(seconds: 20));
        r.cubit.pauseForBackground();
        r.now.advance(const Duration(seconds: 60));
        r.cubit.resumeFromBackground();
        await r.cubit.onAction(ScriptAction.proximaEtapa);
        final end = analytics.eventsNamed('aula_etapa_fim').single.params;
        expect(end['tempo_s'], 20);
      });

      test('ponto salvo na demonstração: abre nela como retomada', () async {
        final analytics = FakeAnalyticsRepository();
        await _Rig.open(
          analytics: analytics,
          fresh: false,
          checkpoint: const LessonCheckpoint(
            lessonId: _lessonId,
            part: _partId,
            step: 1,
          ),
        );
        final start = analytics.eventsNamed('aula_etapa_inicio').single.params;
        expect(start['etapa'], 'demonstracao');
        expect(start['etapa_n'], 2);
        expect(start['retomada'], 'sim');
      });

      test('parte já concluída: a etapa sai como revisão', () async {
        final analytics = FakeAnalyticsRepository();
        await _Rig.open(analytics: analytics, partDone: true);
        expect(
          analytics.eventsNamed('aula_etapa_inicio').single.params['revisao'],
          'sim',
        );
      });

      test('voltar à teoria não conclui a etapa; só reabre a teoria', () async {
        final analytics = FakeAnalyticsRepository();
        final r = await _Rig.open(analytics: analytics);
        await r.cubit.onAction(ScriptAction.proximaEtapa);
        await r.cubit.onAction(ScriptAction.reverIdeia);
        expect(analytics.eventsNamed('aula_etapa_fim'), hasLength(1));
        expect(
          analytics
              .eventsNamed('aula_etapa_inicio')
              .map((e) => e.params['etapa']),
          ['teoria', 'demonstracao', 'teoria'],
        );
      });

      test(
        'sair no meio: aula_saida diz a etapa, sem aula_etapa_fim',
        () async {
          final analytics = FakeAnalyticsRepository();
          final r = await _Rig.open(analytics: analytics);
          await r.cubit.onAction(ScriptAction.proximaEtapa);
          await r.cubit.leave();
          expect(
            analytics.eventsNamed('aula_saida').single.params['etapa'],
            'demonstracao',
          );
          expect(analytics.eventsNamed('aula_etapa_fim'), hasLength(1));
        },
      );

      test('fim da prática: aula_etapa_fim com os exercícios, antes do '
          'aula_capitulo_fim', () async {
        final analytics = FakeAnalyticsRepository();
        final r = await _Rig.open(json: _practiceJson(), analytics: analytics);
        r.now.advance(const Duration(seconds: 12));
        await r.cubit.onMove('g7g8');
        await r.next();
        await r.cubit.onMove('g7g8');
        await r.cubit.onAction(ScriptAction.proximaParte);
        final end = analytics.eventsNamed('aula_etapa_fim').single.params;
        expect(end['etapa'], 'pratica');
        expect(end['exercicios'], 2);
        expect(end['erros'], 0);
        expect(end['dicas'], 0);
        expect(end['tempo_s'], 12);
        expect(
          analytics.names.indexOf('aula_etapa_fim'),
          lessThan(analytics.names.indexOf('aula_capitulo_fim')),
        );
      });
    });

    test('aula_indisponivel sai com origem aula', () async {
      final analytics = FakeAnalyticsRepository();
      final r = await _Rig.open(analytics: analytics);
      r.cubit.unavailable();
      expect(
        analytics.eventsNamed('aula_indisponivel').single.params['origem'],
        'aula',
      );
    });
  });

  group('T85-B5b aviso de recomeço da parte', () {
    Future<LessonCheckpoint> left() async {
      final r = await _Rig.open();
      await r.next();
      return r.source.checkpoints.last.copyWith(open: false);
    }

    test('havia progresso largado: o aviso aparece, uma vez', () async {
      final r = await _Rig.open(checkpoint: await left());
      expect(r.s.restartNotice, isTrue);
      r.cubit.noticeShown();
      expect(r.s.restartNotice, isFalse);
    });

    test('lição nova: sem aviso', () async {
      final r = await _Rig.open();
      expect(r.s.restartNotice, isFalse);
    });

    test('checkpoint no começo da parte: sem aviso', () async {
      final r = await _Rig.open(
        checkpoint: const LessonCheckpoint(
          lessonId: _lessonId,
          part: _partId,
          step: 0,
        ),
      );
      expect(r.s.restartNotice, isFalse);
    });

    test('volta do segundo plano: sem aviso novo', () async {
      final r = await _Rig.open();
      await r.next();
      r.cubit.pauseForBackground();
      r.cubit.resumeFromBackground();
      expect(r.s.restartNotice, isFalse);
    });
  });
}
