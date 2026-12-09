// A tela de roteiro (T70): tabuleiro, balão do professor e botões, tocados
// por um `LessonScript` (pergunta, linha, jogo livre, prática).
//
// API para a tela (lote B):
//
// Estado (`LessonScriptState`, ver o arquivo dele):
//  - `ready`, `stageIndex/stageCount/stageId`, `exampleIndex/exampleCount`;
//  - `phase` (`ScriptPhase`: tabela 7.1 do contrato);
//  - tabuleiro: `fen`, `orientation` (embaixo = lado do aluno), `lastMove`,
//    `marks`, `arrows`, `movable` (lado que aceita toque; nulo = bloqueado),
//    `transition` (animar só quando o `id` muda);
//  - balão: `speech` (um ou mais balões), `tone` (neutro/certo/errado);
//  - botões: `primary` e `secondary` (`ScriptAction`; nulo = não aparece),
//    `canBack` (◀);
//  - lista de lances: `moves` (só os já vistos) e `currentMoveId`;
//  - `curiosities` (nula = sem o ícone do livro), `machineThinking`,
//    `outcome` (preenchido depois de `proximaParte`: navegar para a próxima
//    parte, `outcome.nextPart`);
//  - prática de toque: `touching`, `touched` (verde), `touchMiss` (vermelho)
//    e `coordinates`; demonstração: `demo`.
//
// Métodos:
//  - `start()`: carrega e abre a etapa pedida;
//  - `onAction(ScriptAction)`: o que os botões fazem (passe `state.primary`
//    ou `state.secondary`);
//  - `onMove(uci)`: lance do aluno no tabuleiro (pergunta, jogo livre,
//    prática); o Future termina depois da resposta da máquina;
//  - `back()`: o ◀;
//  - `goToMove(id)`: toque num lance já visto da lista;
//  - `setSpeechFits(fn)`: a tela diz se uma lista de balões cabe na área
//    (junta trechos curtos); `null` desliga a junção;
//  - `onSquare(casa)`: clique numa casa na prática de toque;
//  - `demoToggle()`, `demoRepeat()`, `demoStepBack()`, `demoVoice(speaking:)`:
//    a demonstração;
//  - `pauseForBackground()`/`resumeFromBackground()`: o app vai ao fundo e
//    volta (a demonstração espera).
import 'dart:async';

import '../../../data/repositories/diagnostics/failure_report_repository.dart';

import 'dart:math';

import 'package:dartchess/dartchess.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/repositories/analytics/analytics_repository.dart';
import '../../../data/repositories/school/lesson_script_repository.dart';
import '../../../data/repositories/school/lesson_source.dart';
import '../../../data/repositories/tablebase/kpk_repository.dart';
import '../../../data/repositories/tablebase/script_table_repository.dart';
import '../../core/sound/game_sounds.dart';
import '../../../domain/models/analytics_event.dart';
import '../../../domain/models/endgame_lesson.dart';
import '../../../data/repositories/opponent/opponent_repository.dart';
import '../../../domain/models/kpk_outcome.dart';
import '../../../domain/models/lesson.dart';
import '../../../domain/models/lesson_script.dart';
import '../../../domain/models/learning_analysis.dart';
import '../../../domain/models/script_table.dart';
import '../../../domain/models/wdl.dart';
import '../../../domain/use_cases/free_play_referee.dart';
import '../../../domain/use_cases/game_rules.dart';
import '../../../domain/use_cases/group_speech.dart';
import '../../../domain/use_cases/judge_move.dart';
import '../../../domain/use_cases/kpk_oracle.dart';
import '../../../domain/use_cases/machine_move.dart';
import '../../../domain/use_cases/move_tree.dart';
import '../../../domain/use_cases/now.dart';
import '../../../domain/use_cases/position_judge.dart';
import '../../../domain/use_cases/script_moves.dart';
import '../../../domain/use_cases/spoken_text.dart';
import 'lesson_script_state.dart';

export 'lesson_script_state.dart';

/// Espera [duration]. Nos testes, volta na hora.
typedef ScriptDelay = Future<void> Function(Duration duration);

/// Agenda [callback] para daqui a [duration] (o passo seguinte da
/// demonstração). Nos testes, um relógio controlado.
typedef DemoTimer = Timer Function(Duration duration, void Function() callback);

/// Uma fotografia da tela para o ◀.
class _Frame {
  const _Frame(this.state, this.scene);

  final LessonScriptState state;
  final _Scene scene;
}

/// O que a tela está tocando além do que o estado mostra.
/// O que o "Tentar de novo" restaura depois da refutação de um erro.
enum ScriptPracticeIssue { solutionUnavailable, opponentUnavailable }

class _Refutation {
  const _Refutation({
    required this.before,
    required this.scene,
    required this.cursor,
    required this.known,
  });

  final LessonScriptState before;
  final _Scene scene;
  final String? cursor;

  /// Os nós da partida de antes do erro.
  final Set<String> known;
}

class _Scene {
  const _Scene({
    required this.track,
    this.steps = const [],
    this.head = 0,
    this.end = 0,
    this.kept = false,
    this.cursor,
  });

  /// `entrada`, `main`, `reveal`, `alt:<uci>` (ScriptTracks), `err:<uci>`,
  /// `fora:<uci>`, `question`, `free`, `freeFora` (jogo livre depois de um
  /// lance fora do roteiro), `pratica`.
  final String track;
  final List<ScriptStep> steps;

  /// O trecho em tela: [head] até [end] (exclusivo).
  final int head;
  final int end;

  /// Jogo livre que ainda mantém o resultado do aluno.
  final bool kept;

  /// O lance da partida (refutação, jogo livre, prática) que está no
  /// tabuleiro; nulo = a posição de partida.
  final String? cursor;

  /// A mesma cena com o lance [cursor] no tabuleiro (para o ◀).
  _Scene at(String? cursor) => _Scene(
    track: track,
    steps: steps,
    head: head,
    end: end,
    kept: kept,
    cursor: cursor,
  );
}

/// Um lance da partida contra a máquina, na árvore da lista de lances: o
/// primeiro filho é a continuação; os outros, sublinhas (como no Lichess).
class _GameNode {
  _GameNode({
    required this.id,
    required this.parent,
    required this.uci,
    required this.san,
    required this.number,
    required this.side,
    required this.fen,
    this.symbol,
  });

  final String id;
  final String? parent;
  final String uci;
  final String san;
  final int number;
  final Side side;

  /// A posição depois do lance.
  final String fen;
  final String? symbol;
  final children = <String>[];

  /// O jogo livre ainda mantinha o resultado do aluno depois do lance.
  bool kept = false;

  /// Como a partida acabou neste lance; nulo se ela segue.
  FreeEnd? end;

  /// Quem ganhou, na coroação, no mate e na peça ganha (T76, T78): o dono da
  /// peça que sobrou, ou quem deu o mate.
  Side? winner;

  /// O resultado, se a partida acabou neste lance: quem coroou ganhou; o
  /// resto é empate.
  String? get result => switch (end) {
    null => null,
    FreeEnd.coroa ||
    FreeEnd.material ||
    FreeEnd.mate => (winner ?? side) == Side.white ? '1–0' : '0–1',
    _ => '½–½',
  };
}

class LessonScriptCubit extends Cubit<LessonScriptState> {
  LessonScriptCubit({
    required this.lessonId,
    required this.partId,
    required this.scriptPath,
    required this.language,
    required this._scripts,
    required this._kpk,
    required this._source,
    this.initialStage = 0,
    ScriptDelay? delay,
    this._now = const SystemNow(),
    this._timer = Timer.new,
    this._opponent,
    this._tables,
    this._engineJudge,
    this._sounds,
    this._analytics = const NoAnalyticsRepository(),
    this.origin,
    this.analyticsLessonType,
  }) : _delay = delay ?? ((duration) => Future<void>.delayed(duration)),
       super(const LessonScriptState());

  /// Os sons das peças (ligados ou não em Som e voz); nulo nos testes.
  final GameSounds? _sounds;

  final AnalyticsRepository _analytics;

  /// De onde a aula abriu (`aula_aberta`): `home|continuar|aviso|...`. Nulo
  /// numa aula de final aberta pela tela da aula, que já registrou a
  /// abertura; na escola, o padrão é `trilha`.
  final String? origin;
  final String? analyticsLessonType;

  // ---- Analytics (E1.05): capítulo = a parte da aula ----------------------
  DateTime? _chapterStart;
  int _chapter = 1;
  int _chapters = 1;
  int _chapterErrors = 0;
  int _chapterHints = 0;
  int _chapterExercises = 0;
  bool _chapterDone = false;
  String? _exerciseKey;
  DateTime? _exerciseStart;
  int _exerciseAttempts = 0;

  // ---- Analytics das etapas (analytics-cursos) ----------------------------
  /// A etapa aberta e ainda sem `aula_etapa_fim`; nula fora de etapa.
  int? _stageOpen;
  DateTime? _stageStart;

  /// Tempo em segundo plano dentro da etapa aberta (sai do `tempo_s`).
  Duration _stageAway = Duration.zero;
  DateTime? _awaySince;
  int _stageErrorsAt = 0;
  int _stageHintsAt = 0;
  int _stageExercisesAt = 0;

  /// A próxima etapa abre no ponto salvo (só a primeira da abertura).
  bool _stageResumes = false;

  /// A parte já estava concluída ao abrir: a pessoa está revendo.
  bool _partWasDone = false;

  String get _lessonKind =>
      analyticsLessonType ?? (_source.endgame ? 'finais' : 'escola');

  Duration get _chapterTime =>
      _chapterStart == null ? Duration.zero : _now().difference(_chapterStart!);

  void _log(AnalyticsEvent event) => unawaited(_analytics.log(event));

  String _etapa(int index) =>
      AnalyticsEvents.etapaDoRoteiro(_script.stages[index].id);

  /// `aula_etapa_inicio` ao entrar numa etapa diferente da aberta.
  void _logStageStart(int index) {
    if (_chapterStart == null || _chapterDone || _stageOpen == index) return;
    _stageOpen = index;
    _stageStart = _now();
    _stageAway = Duration.zero;
    _awaySince = null;
    _stageErrorsAt = _chapterErrors;
    _stageHintsAt = _chapterHints;
    _stageExercisesAt = _chapterExercises;
    final resumed = _stageResumes;
    _stageResumes = false;
    _log(
      AnalyticsEvents.aulaEtapaInicio(
        curso: _lessonKind,
        aulaId: lessonId,
        capituloId: partId,
        etapa: _etapa(index),
        etapaN: index + 1,
        etapasTotal: _script.stages.length,
        retomada: resumed,
        revisao: _partWasDone,
      ),
    );
  }

  /// Tempo ativo da etapa aberta (sem o segundo plano).
  Duration get _stageElapsed =>
      _now().difference(_stageStart ?? _now()) - _stageAway;

  /// `aula_voz_acao` nos controles da demonstração (toque da pessoa).
  void _logVoz(String acao) {
    final index = _stageOpen;
    if (index == null) return;
    _log(
      AnalyticsEvents.aulaVozAcao(
        curso: _lessonKind,
        aulaId: lessonId,
        capituloId: partId,
        etapa: _etapa(index),
        acao: acao,
        instante: _stageElapsed,
      ),
    );
  }

  /// `aula_etapa_fim` quando a pessoa conclui a etapa aberta (segue para a
  /// próxima ou fecha a parte). Voltar a uma etapa anterior não a conclui.
  void _logStageEnd() {
    final index = _stageOpen;
    if (index == null || _chapterDone) return;
    _stageOpen = null;
    _log(
      AnalyticsEvents.aulaEtapaFim(
        curso: _lessonKind,
        aulaId: lessonId,
        capituloId: partId,
        etapa: _etapa(index),
        etapaN: index + 1,
        tempo: _stageElapsed,
        exercicios: _chapterExercises - _stageExercisesAt,
        erros: _chapterErrors - _stageErrorsAt,
        dicas: _chapterHints - _stageHintsAt,
      ),
    );
  }

  /// Abre o capítulo: a aula (quando esta tela é a porta de entrada dela) e
  /// o capítulo.
  Future<void> _logOpened(LessonCheckpoint? checkpoint) async {
    final lesson = await _source.lesson(lessonId);
    final sections = lesson?.sections ?? const <LessonPart>[];
    final index = sections.indexWhere((part) => part.id == partId);
    _chapter = index < 0 ? 1 : index + 1;
    _chapters = sections.isEmpty ? 1 : sections.length;
    _chapterStart = _now();
    final resumed =
        checkpoint?.lessonId == lessonId && checkpoint?.part == partId;
    _stageResumes = resumed;
    try {
      _partWasDone = (await _source.completion(lessonId, part: partId)).part;
    } on Object catch (error, stack) {
      reportHandledError(error, stack);
    }
    if (!_source.endgame || origin != null) {
      _log(
        AnalyticsEvents.aulaAberta(
          curso: _lessonKind,
          aulaId: lessonId,
          tipoAula: _lessonKind,
          origem: origin ?? 'trilha',
          retomada: resumed,
          primeiraVez: await _source.untouched(lessonId),
        ),
      );
    }
    _log(
      AnalyticsEvents.aulaCapituloInicio(
        curso: _lessonKind,
        aulaId: lessonId,
        capituloId: partId,
        capitulo: _chapter,
        capitulosTotal: _chapters,
        tipoAula: _lessonKind,
      ),
    );
  }

  /// Conta erros, dicas e o resultado de cada prática pelo que o estado
  /// mostra: o tom errado, o fim da prática.
  void _track(LessonScriptState from, LessonScriptState to) {
    if (_chapterStart == null || _chapterDone) return;
    if (to.tone == ScriptTone.bad && from.tone != ScriptTone.bad) {
      _chapterErrors++;
    }
    if (!to.ready || !_example.isPractice) return;
    final key = '$_stage/${_example.id}';
    if (key != _exerciseKey) {
      _exerciseKey = key;
      _exerciseStart = _now();
      _exerciseAttempts = 0;
    }
    if (to.phase != ScriptPhase.praticaFim ||
        from.phase != ScriptPhase.praticaVez) {
      return;
    }
    final assisted = _assistedPractices.contains(key);
    final right = to.tone == ScriptTone.good && !assisted;
    if (right) _chapterExercises++;
    _log(
      AnalyticsEvents.exercicioResultado(
        curso: _lessonKind,
        aulaId: lessonId,
        capituloId: partId,
        exercicioId: key,
        tipoPasso: switch (_example.practice!.kind) {
          PracticeKind.toque => 'tocar',
          PracticeKind.estrelas => 'estrelas',
          _ => 'mover',
        },
        acertou: right,
        tentativas: ++_exerciseAttempts,
        dicas: assisted ? 1 : 0,
        tempo: _now().difference(_exerciseStart ?? _now()),
      ),
    );
  }

  /// Todo lance que entra no tabuleiro, de quem quer que seja (aluno,
  /// máquina, demonstração), toca o som dele. Voltar um passo não toca: o
  /// lance só vale quando sai da posição anterior e chega na nova.
  @override
  void onChange(Change<LessonScriptState> change) {
    super.onChange(change);
    _track(change.currentState, change.nextState);
    final sounds = _sounds;
    if (sounds == null) return;
    final san = playedSan(change.currentState, change.nextState);
    if (san != null) unawaited(sounds.move(san));
  }

  /// O SAN do lance que leva de [from] a [to], ou nulo quando não foi um
  /// lance (passo novo, voltar, troca de exemplo).
  static String? playedSan(LessonScriptState from, LessonScriptState to) {
    final uci = to.lastMove;
    if (uci == null || from.fen.isEmpty || from.fen == to.fen) return null;
    if (uci == from.lastMove && from.fen == to.fen) return null;
    try {
      final before = Chess.fromSetup(Setup.parseFen(from.fen));
      final move = Move.parse(uci);
      if (move == null || !before.isLegal(move)) return null;
      final (after, san) = before.makeSan(move);
      final board = to.fen.split(' ').first;
      return after.fen.split(' ').first == board ? san : null;
    } on Object {
      return null;
    }
  }

  /// O tempo de leitura de um passo da demonstração, como `DemoPace` da
  /// lição antiga (spike T51): 65 ms por letra, no mínimo 2,5 s, mais a
  /// pausa de 600 ms, com teto de 8 s.
  static Duration readTime(String text) =>
      Duration(milliseconds: min(max(2500, text.length * 65) + 600, 8000));

  /// Com a voz, o passo espera a fala acabar e só faz esta pausa depois.
  static const voicePause = Duration(milliseconds: 600);

  /// Na teoria (etapa 1) o aluno lê e olha o tabuleiro com mais calma: uma
  /// vez e meia o [readTime] (Gabriel, 16/10/2026).
  static Duration theoryReadTime(String text) => readTime(text) * 1.5;

  /// A pausa depois da voz na teoria.
  static const theoryVoicePause = Duration(milliseconds: 1500);

  /// O teto da espera pela voz: se o TTS travar falando (sem avisar o fim),
  /// depois de quatro vezes o tempo de leitura o passo segue como se a fala
  /// tivesse acabado.
  static Duration speechCap(String text) => readTime(text) * 4;

  /// O tempo da máquina antes de responder, e de o lance errado da prática
  /// ser desfeito.
  static const machineDelay = Duration(milliseconds: 500);
  static const undoDelay = Duration(milliseconds: 800);

  /// O intervalo entre os lances da refutação de um erro da prática: ritmo
  /// de quem lê e olha o tabuleiro.
  static const refuteDelay = Duration(milliseconds: 1400);

  /// O tempo que o Stockfish pensa no objetivo `mate`.
  static const engineTime = Duration(milliseconds: 400);

  /// O tempo da fala de troca de lado: o tabuleiro gira (600 ms) e o aluno lê.
  static const switchDelay = Duration(milliseconds: 1600);

  /// O limite de lances completos do jogo livre.
  static const freeLimit = 40;

  final String lessonId;
  final String partId;
  final String scriptPath;

  /// A aula é da trilha de finais (a tela de fim volta para ela); falso na
  /// escola (segue para a próxima aula do curso).
  bool get endgame => _source.endgame;

  /// One segment per authored example; no fixed lesson length is assumed.
  int get progressSteps => state.ready
      ? _script.stages.fold(0, (count, stage) => count + stage.examples.length)
      : 0;

  double get progressValue {
    if (!state.ready) return 0;
    final before = _script.stages
        .take(state.stageIndex)
        .fold(0, (count, stage) => count + stage.examples.length);
    final done =
        state.phase == ScriptPhase.fimEtapa ||
        state.phase == ScriptPhase.fimExemplo ||
        state.phase == ScriptPhase.praticaFim && state.tone == ScriptTone.good;
    return before + state.exampleIndex + (done ? 1 : .5);
  }

  /// Only authored targets and accepted moves supply hints. An unavailable
  /// engine must never turn its first legal fallback into a teaching hint.
  bool get canHint =>
      state.ready &&
      !state.machineThinking &&
      !_practiceSolution &&
      _practiceIssue == null &&
      (state.phase == ScriptPhase.pergunta ||
          state.phase == ScriptPhase.praticaVez) &&
      _authoredHint != null;

  String? get _authoredHint {
    if (state.phase == ScriptPhase.pergunta) {
      return _example.question?.right.firstOrNull;
    }
    final practice = _example.practice;
    if (practice == null) return null;
    if (practice.kind == PracticeKind.toque) {
      return practice.targets.elementAtOrNull(state.touched.length);
    }
    if (practice.kind == PracticeKind.estrelas) return state.stars.firstOrNull;
    if (practice.kind == PracticeKind.lance) {
      return practice.line.elementAtOrNull(_studentMoves())?.right.firstOrNull;
    }
    return _table.best(state.fen);
  }

  Future<void> hint() async {
    if (!canHint || _leaving) return;
    final target = _authoredHint!;
    _chapterHints++;
    if (_example.isPractice) {
      _assistedPractices.add('$_stage/${_example.id}');
    }
    _publish(state.copyWith(marks: [target.substring(0, 2)]));
    await _checkpointWrites;
  }

  bool get canAnalyze =>
      // Também na abertura do curso (PropV1TreinoAbModeloFim,
      // AbValeAquiAcertou, AbArmadilhaAcertou); só o fim da ideia dela não
      // tem a lupa (PropV1TreinoAbIdeiaFim).
      (endgame ||
          !(state.phase == ScriptPhase.fimEtapa && state.stageId == 'ideia')) &&
      state.ready &&
      !state.machineThinking &&
      (state.tone == ScriptTone.bad ||
          state.demo?.ended == true ||
          state.phase == ScriptPhase.fimExemplo ||
          state.phase == ScriptPhase.fimEtapa ||
          state.phase == ScriptPhase.praticaFim ||
          state.phase == ScriptPhase.refutacao);

  List<String> get answerChoices =>
      state.ready && state.phase == ScriptPhase.pergunta
      ? [
          for (final choice
              in _example.question?.choices ?? const <ScriptChoice>[])
            _say(choice.t),
        ]
      : const [];

  Future<void> answerChoice(int index) async {
    if (_leaving || !state.ready || state.phase != ScriptPhase.pergunta) return;
    final choice = _example.question?.choices.elementAtOrNull(index);
    if (choice == null || choice.steps.isEmpty) return;
    final track = ScriptTracks.choice(index);
    _push();
    final (snapshot, scene) = _groupState(
      track,
      ScriptTracks.steps(_example, track),
      0,
      fromFen: state.fen,
    );
    _present((
      snapshot.copyWith(
        tone: choice.correct ? ScriptTone.good : ScriptTone.bad,
      ),
      scene,
    ));
    await _checkpointWrites;
  }

  /// Export only the contiguous legal history of this position. Examples and
  /// teaching-only boards can jump; those start a new analysis root.
  LearningAnalysisLaunch get analysisLaunch {
    var root = state.fen;
    var position = GameRules.fromFen(root);
    var moves = <String>[];
    for (final frame in [..._history.map((frame) => frame.state), state]) {
      final next = GameRules.fromFen(frame.fen);
      if (next == null) continue;
      if (position?.fen == next.fen) continue;
      final from = frame.transition.fromFen;
      var cursor = position;
      final added = <String>[];
      if (cursor != null &&
          from != null &&
          GameRules.fromFen(from)?.fen == cursor.fen) {
        for (final uci in frame.transition.ucis) {
          final move = Move.parse(uci);
          final played = move == null ? null : GameRules.play(cursor!, move);
          if (played == null) break;
          cursor = played.position;
          added.add(uci);
        }
      }
      if (cursor?.fen == next.fen && added.isNotEmpty) {
        moves.addAll(added);
      } else {
        root = next.fen;
        moves = [];
      }
      position = next;
    }
    return LearningAnalysisLaunch(
      fen: root,
      moves: List.unmodifiable(moves),
      orientation: state.orientation,
    );
  }

  final String language;
  final int initialStage;
  final LessonScriptRepository _scripts;
  final KpkRepository _kpk;
  final LessonSource _source;
  final ScriptDelay _delay;

  /// O motor que defende no objetivo `mate`. Sem resposta verificável,
  /// a interface oferece nova tentativa sem inventar um lance.
  final OpponentRepository? _opponent;

  /// As tabelas dos roteiros com mais de 3 peças (T76); sem ela, só a KPK.
  final ScriptTableRepository? _tables;

  /// O juiz de reserva (o Stockfish), para a posição fora das tabelas.
  final PositionJudge? _engineJudge;

  late LessonScript _script;
  late ScriptTexts _texts;
  late KpkOracle _oracle;
  ScriptTable _table = ScriptTable.empty;

  /// O juiz dos lances: KPK, a tabela do roteiro e o motor (T76).
  late PositionJudge _judge;
  List<Reference> _lessonRefs = const [];

  int _stage = 0;
  int _exampleIndex = 0;
  late ScriptExample _example;
  late MoveTree _tree;
  ScriptCuriosities? _curiosities;
  final _seenBy = <String, Map<String, ScriptRef>>{};
  final _history = <_Frame>[];
  _Scene _scene = const _Scene(track: ScriptTracks.entry);
  SpeechFits? _fits;
  int _tick = 0;
  int _epoch = 0;
  Future<void> _checkpointWrites = Future<void>.value();
  int _checkpointRevision = 0;
  bool _checkpointPending = false;
  bool _leaving = false;
  Future<void>? _leaveFuture;

  /// A partida contra a máquina (ids `g:N`): os lances, os de saída da
  /// posição [_gameRootFen] e o que está no tabuleiro.
  final _game = <String, _GameNode>{};
  final _gameTop = <String>[];
  String _gameRootFen = '';
  String? _cursor;
  int _gameSeq = 0;

  /// A fala do jogo livre, que volta quando o aluno toca num lance dele.
  String _freeSpeech = '';

  /// A demonstração automática: o relógio do passo em tela.
  final Now _now;
  final DemoTimer _timer;
  Timer? _demoTimer;

  /// O app está em segundo plano: a demonstração espera parada.
  bool _background = false;
  bool _demoPlaying = true;
  String? _demoKey;
  int _demoTick = 0;
  Duration _demoTotal = Duration.zero;

  /// O tempo do passo já decorrido antes de [_demoRunStart].
  Duration _demoElapsed = Duration.zero;
  DateTime? _demoRunStart;

  /// A voz do Viktor está dizendo a fala do passo: o relógio espera.
  bool _demoSpeaking = false;

  Map<String, ScriptRef> get _seen =>
      _seenBy.putIfAbsent('$_stage/$_exampleIndex', () => {});

  ScriptStage get _stageData => _script.stages[_stage];

  String _say(String key) => _texts.say(key);

  // ---- Abertura -----------------------------------------------------------

  /// O conteúdo da aula não baixou: a tela mostra o aviso de indisponível.
  void unavailable() => unawaited(
    _analytics.log(AnalyticsEvents.aulaIndisponivel(origem: 'aula')),
  );

  Future<void> start() async {
    _script = await _scripts.script(scriptPath);
    _texts = await _scripts.texts(lessonId, language);
    _oracle = await _kpk.oracle();
    _table = await _tables?.table(scriptPath) ?? ScriptTable.empty;
    _judge = LayeredJudge(_oracle, _table, _engineJudge);
    try {
      _lessonRefs = await _source.references(lessonId);
    } on Object catch (error, stack) {
      reportHandledError(error, stack);
      _lessonRefs = const [];
    }
    final last = _script.stages.length - 1;
    final checkpoint = await _source.checkpoint();
    if (isClosed || _leaving) return;
    await _logOpened(checkpoint);
    final savedStage =
        checkpoint?.lessonId == lessonId && checkpoint?.part == partId
        ? checkpoint!.step
        : initialStage;
    await _enterStage(savedStage.clamp(0, last));
    if (!isClosed && _leftMidway(checkpoint)) {
      emit(state.copyWith(restartNotice: true));
    }
    await _checkpointWrites;
  }

  /// O ponto salvo é desta parte e já passou do começo dela: ao reabrir, a
  /// parte recomeça do início da etapa.
  bool _leftMidway(LessonCheckpoint? checkpoint) =>
      checkpoint != null &&
      checkpoint.lessonId == lessonId &&
      checkpoint.part == partId &&
      (checkpoint.step > 0 ||
          (checkpoint.scriptExample ?? 0) > 0 ||
          checkpoint.scriptHead > 0 ||
          checkpoint.moves.isNotEmpty ||
          checkpoint.collected.isNotEmpty);

  /// A tela já mostrou o aviso de recomeço.
  void noticeShown() {
    if (state.restartNotice) emit(state.copyWith(restartNotice: false));
  }

  String get _scriptIdentity => '${_stageData.id}/${_example.id}';

  /// Só cenas reproduzíveis do roteiro: erros e animações conservam o
  /// último ponto estável, sem guardar FENs ou lances transitórios.
  void _saveScriptCheckpoint() {
    if (!state.ready || _leaving) return;
    final track = _scene.track;
    final scripted = _isScriptTrack(track);
    if (!scripted && track != 'question' && track != 'pratica') return;
    if (state.machineThinking || _refutation != null) return;
    if (track == 'pratica' &&
        (state.fen != _gameFen ||
            (state.phase != ScriptPhase.praticaVez &&
                state.phase != ScriptPhase.praticaFim))) {
      return;
    }
    if (scripted &&
        (_scene.end <= _scene.head ||
            _scene.end > _scene.steps.length ||
            state.fen != _scene.steps[_scene.end - 1].fen)) {
      return;
    }
    final checkpoint = LessonCheckpoint(
      lessonId: lessonId,
      part: partId,
      step: _stage,
      stepId: _scriptIdentity,
      scriptExample: _exampleIndex,
      scriptTrack: track,
      scriptHead: scripted ? _scene.head : 0,
      scriptEnd: scripted ? _scene.end : 0,
      fen: state.fen,
      demoPlaying: _demoPlaying,
      moves: track == 'pratica' ? _pathUcis() : const [],
      collected: track == 'pratica' ? state.touched : const [],
    );
    final revision = ++_checkpointRevision;
    _checkpointPending = true;
    _checkpointWrites = _source.saveCheckpoint(checkpoint).whenComplete(() {
      if (revision == _checkpointRevision) _checkpointPending = false;
    });
  }

  // T85 §6: on process recreation only the stage is resumed. The first
  // example restarts; already completed previous stages remain completed.
  // Background/resume keeps the existing Cubit and its exact live state.

  /// Abre a etapa [index]. [keep]: veio da etapa anterior pelo botão, e o ◀
  /// pode voltar a ela.
  Future<void> _enterStage(int index, {bool keep = false}) async {
    _stage = index;
    _logStageStart(index);
    if (!keep) {
      _history.clear();
      _seenBy.clear();
    }
    _epoch++;
    await _enterExample(0, jump: true);
  }

  void _loadExample(int index) {
    _practiceSolution = false;
    _practiceIssue = null;
    _guidedMove = null;
    _exampleIndex = index;
    _example = _stageData.examples[index];
    _tree = MoveTree.build(_example);
    // Só a posição com curiosidade própria mostra o livro; sem ela, é só
    // um exemplo (Gabriel, 14/10/2026).
    final c = _example.curiosities;
    _curiosities = c == null
        ? null
        : ScriptCuriosities(
            text: _say(c.t),
            quote: c.quote == null ? null : _say(c.quote!),
            quoteAuthor: c.quoteAuthor,
            references: [
              for (final ref in c.references) ?ref.resolve(_lessonRefs),
            ],
          );
  }

  Future<void> _enterExample(int index, {bool jump = false}) async {
    final side = state.orientation;
    _loadExample(index);
    _refutation = null;
    _epoch++;
    // Troca de lado sem entrada que a anuncie (as posições da prática): o
    // Viktor avisa no balão e o tabuleiro gira à vista antes da posição nova.
    if (index > 0 && _example.entry.isEmpty && _example.student != side) {
      if (!await _announceSwitch()) return;
    }
    final from = state.fen.isEmpty ? _example.fen : state.fen;
    if (_example.isPractice) {
      _history.clear();
      await _startPractice(from);
      return;
    }
    if (_example.entry.isNotEmpty) {
      _present(
        _groupState(
          ScriptTracks.entry,
          _example.entry,
          0,
          fromFen: from,
          jump: true,
        ),
      );
    } else if (_example.question != null) {
      _showQuestion(fromFen: from, jump: true);
    } else {
      _present(
        _groupState(
          ScriptTracks.main,
          ScriptTracks.steps(_example, ScriptTracks.main),
          0,
          fromFen: from,
          jump: true,
        ),
      );
    }
  }

  /// Mostra a fala de troca de lado já na posição nova e virada: um
  /// crossfade só, sem passar pela posição que acabou virada (canvas
  /// `T70-etapa1-estados`, E13g3). Espera [switchDelay]. Falso se o aluno
  /// saiu dali no meio.
  Future<bool> _announceSwitch() async {
    final epoch = _epoch;
    final from = state.fen;
    _resetGame(_example.fen);
    _scene = const _Scene(track: 'switch');
    _publish(
      state.copyWith(
        fen: _example.fen,
        lastMove: null,
        currentMoveId: null,
        speech: [_say('gen.troca.${_example.student.name}')],
        tone: ScriptTone.neutral,
        marks: const [],
        arrows: const [],
        primary: null,
        secondary: null,
        movable: null,
        machineThinking: false,
        transition: _transition(const [], fromFen: from, jump: true),
      ),
    );
    await _delay(switchDelay);
    return !isClosed && epoch == _epoch;
  }

  // ---- Estado -------------------------------------------------------------

  Side _sideOf(String fen) =>
      fen.split(' ').elementAtOrNull(1) == 'b' ? Side.black : Side.white;

  /// Põe no estado o que vale para a tela toda e emite.
  void _publish(LessonScriptState s) {
    if (isClosed || _leaving) return;
    final seen = _seen;
    final demo = _inDemo;
    final game = _inGame;
    final right = _example.question?.rightStep;
    final touch =
        _practiceKind == PracticeKind.toque &&
        (s.phase == ScriptPhase.praticaVez ||
            s.phase == ScriptPhase.praticaFim);
    emit(
      s.copyWith(
        ready: true,
        stageIndex: _stage,
        stageCount: _script.stages.length,
        stageId: _stageData.id,
        exampleIndex: _exampleIndex,
        exampleCount: _stageData.examples.length,
        orientation: _example.student,
        canBack:
            _example.isPractice &&
                (_refutation != null ||
                    _practiceSolution ||
                    _practiceIssue != null)
            ? false
            : _history.isNotEmpty || (demo && _stage > 0),
        curiosities: _curiosities,
        currentMoveId: game ? _cursor : s.currentMoveId,
        moves: [
          for (final node in _tree.nodes)
            if (seen.containsKey(node.id) &&
                (!game || node.ref.track == ScriptTracks.entry))
              ScriptMoveEntry(
                id: node.id,
                san: node.san,
                number: node.number,
                side: node.side,
                variant: node.variant,
                symbol: identical(node.step, right) ? '!' : null,
              ),
          if (game) ..._gameEntries(),
        ],
        demo: _autoPlays(s) ? _demoState(s) : _demoStop(),
        dests: s.movable == null
            ? null
            : ScriptMoves.dests(s.fen, pieces: _movablePieces(s.phase)),
        stars: _starsLeft(s.phase),
        touching: touch && s.phase == ScriptPhase.praticaVez,
        touched: touch ? s.touched : const [],
        touchMiss: touch ? s.touchMiss : null,
        coordinates: !touch || _example.practice!.coordinates,
      ),
    );
    if (_scene.track == 'pratica') _saveScriptCheckpoint();
  }

  // ---- Tarefa sem adversário (curso de iniciante) -------------------------

  /// O exemplo é uma tarefa: a vez não passa.
  bool get _task => _example.goal == ScriptGoal.tarefa;

  PracticeKind? get _practiceKind => _example.practice?.kind;

  /// Os lances da partida, da posição de partida ao tabuleiro.
  List<String> _pathUcis() {
    final ucis = <String>[];
    for (var id = _cursor; id != null; id = _game[id]!.parent) {
      ucis.add(_game[id]!.uci);
    }
    return ucis.reversed.toList();
  }

  /// As casas das peças que o aluno pode mover na fase [phase]; nulo: todas
  /// do lado. Na prática, as peças andam: segue cada uma pela partida.
  List<String>? _movablePieces(ScriptPhase phase) {
    if (phase == ScriptPhase.pergunta) return _example.question?.pieces;
    final initial = _example.practice?.pieces;
    if (phase != ScriptPhase.praticaVez || initial == null) return null;
    final squares = [...initial];
    for (final uci in _pathUcis()) {
      final at = squares.indexOf(uci.substring(0, 2));
      if (at >= 0) squares[at] = uci.substring(2, 4);
    }
    return squares;
  }

  /// As estrelas que a partida ainda não pegou.
  List<String> _starsLeft([ScriptPhase? phase]) {
    final practice = _example.practice;
    if (practice == null || practice.kind != PracticeKind.estrelas) {
      return const [];
    }
    final landed = {for (final uci in _pathUcis()) uci.substring(2, 4)};
    return [
      for (final star in practice.stars)
        if (!landed.contains(star)) star,
    ];
  }

  // ---- Passo automático (etapas 1 e 2) -----------------------------------

  /// Etapa de demonstrações, num exemplo sem pergunta (com pergunta, segue a
  /// regra da etapa 1).
  bool get _inDemo =>
      _stageData.id == 'demos' &&
      _example.question == null &&
      !_example.isPractice;

  /// As fases da etapa 1 que só pedem "Continuar".
  static const _theoryPhases = {
    ScriptPhase.entrada,
    ScriptPhase.linha,
    ScriptPhase.fimExemplo,
  };

  /// Na etapa 1 (teoria), as falas que só pedem "Continuar" também passam
  /// sozinhas, no ritmo da voz do Viktor, com o anel e o ⏸ (Gabriel,
  /// 16/10/2026: "antes do aluno ficar clicando em continuar toda hora").
  /// A pergunta, a refutação de um erro, o jogo livre e o fim da etapa
  /// esperam o aluno.
  bool _inTheory(LessonScriptState s) =>
      _stageData.id == 'ideia' &&
      !_example.isPractice &&
      !_inGame &&
      _theoryPhases.contains(s.phase) &&
      s.primary == ScriptAction.continuar &&
      s.secondary == null;

  /// O passo em tela anda sozinho: a demonstração ou a teoria.
  bool _autoPlays(LessonScriptState s) => _inDemo || _inTheory(s);

  /// Fora da demonstração: para o relógio; a próxima começa andando.
  Null _demoStop() {
    _demoTimer?.cancel();
    _demoTimer = null;
    _demoKey = null;
    _demoPlaying = true;
    return null;
  }

  Duration get _demoSpent => _demoRunStart == null
      ? _demoElapsed
      : _demoElapsed + _now().difference(_demoRunStart!);

  /// Para o relógio do passo onde está (pausa, voz, segundo plano).
  void _demoHold() {
    _demoElapsed = _demoSpent;
    _demoRunStart = null;
    _demoTimer?.cancel();
    _demoTimer = null;
  }

  /// O estado da demonstração para [s]; num passo novo, zera o relógio e,
  /// andando, agenda o próximo.
  ScriptDemo _demoState(LessonScriptState s) {
    final ended = s.phase == ScriptPhase.fimEtapa;
    final key = '$_stage/$_exampleIndex/${_scene.track}/${_scene.head}';
    if (key != _demoKey) {
      _demoKey = key;
      _demoTick++;
      _demoTimer?.cancel();
      _demoTimer = null;
      _demoElapsed = Duration.zero;
      _demoRunStart = null;
      _demoSpeaking = false;
      _demoTotal = _inDemo
          ? readTime(s.speech.join(' '))
          : theoryReadTime(s.speech.join(' '));
      if (_demoPlaying && !ended) _demoRun();
    }
    final spent = _demoSpent;
    final remaining = spent >= _demoTotal ? Duration.zero : _demoTotal - spent;
    return ScriptDemo(
      playing: _demoPlaying && !ended,
      ended: ended,
      progress: _demoTotal == Duration.zero
          ? 0
          : min(spent.inMicroseconds / _demoTotal.inMicroseconds, 1),
      remaining: remaining,
      tick: _demoTick,
      canStepBack: _stepBackIndex(s.fen) >= 0,
      speaking: _demoSpeaking,
      full: _inDemo,
    );
  }

  /// Agenda o fim do passo com o tempo que falta (com a voz falando, espera
  /// ela acabar: [demoVoice], até o [speechCap]).
  void _demoRun() {
    _demoTimer?.cancel();
    if (_background) {
      _demoTimer = null;
      _demoRunStart = null;
      return;
    }
    if (_demoSpeaking) {
      _demoRunStart = null;
      _demoTimer = _timer(
        speechCap(state.speech.join(' ')) * (_inDemo ? 1 : 1.5),
        () {
          _demoTimer = null;
          if (isClosed || state.demo == null || !_demoSpeaking) return;
          demoVoice(speaking: false);
        },
      );
      return;
    }
    final left = _demoTotal - _demoElapsed;
    _demoRunStart = _now();
    _demoTimer = _timer(left.isNegative ? Duration.zero : left, () {
      _demoTimer = null;
      if (isClosed || state.demo == null) return;
      final action = state.primary;
      if (action != null) unawaited(onAction(action));
    });
  }

  /// A voz do Viktor começou ([speaking]) ou acabou de dizer a fala do passo
  /// em tela (a tela conta). Falando, o relógio para; quando ela acaba, o
  /// passo só espera [voicePause]. Sem voz, vale o [readTime].
  void demoVoice({required bool speaking}) {
    if (state.demo?.ended != false) return;
    if (speaking == _demoSpeaking) return;
    _demoHold();
    _demoSpeaking = speaking;
    if (!speaking) {
      _demoElapsed = Duration.zero;
      _demoTotal = _inDemo ? voicePause : theoryVoicePause;
    }
    _demoEmit();
    if (_demoPlaying) _demoRun();
  }

  /// Emite o estado da demonstração de novo (pausa, retomada).
  void _demoEmit() => emit(state.copyWith(demo: _demoState(state)));

  /// ⏸/▶: pausa onde está ou retoma de onde parou.
  void demoToggle() {
    if (state.demo?.ended != false) return;
    _logVoz(_demoPlaying ? 'pausa' : 'retoma');
    if (_demoPlaying) {
      _demoPause();
    } else {
      _demoPlaying = true;
      _demoRun();
    }
    _demoEmit();
    _saveScriptCheckpoint();
  }

  void _demoPause() {
    _demoHold();
    _demoPlaying = false;
  }

  /// O app foi para o segundo plano: tudo fica como está (a regra do
  /// Gabriel); a demonstração para o relógio onde está, sem pausar.
  void pauseForBackground() {
    if (_background) return;
    _background = true;
    _awaySince = _now();
    _demoHold();
  }

  /// Voltou do segundo plano: a demonstração andando segue de onde estava.
  void resumeFromBackground() {
    if (!_background || _leaving) return;
    _background = false;
    final away = _awaySince;
    if (away != null) _stageAway += _now().difference(away);
    _awaySince = null;
    if (isClosed || state.demo?.ended != false) return;
    if (_demoPlaying) _demoRun();
    _demoEmit();
  }

  /// ↻: recomeça a demonstração do exemplo, andando.
  Future<void> demoRepeat() async {
    if (!_inDemo) return;
    _logVoz('repetir');
    _history.removeWhere(
      (f) =>
          f.state.stageIndex == _stage && f.state.exampleIndex == _exampleIndex,
    );
    _seen.clear();
    _demoPlaying = true;
    _demoKey = null;
    await _enterExample(_exampleIndex, jump: true);
  }

  /// O quadro do ◀ com uma posição diferente de [fen], no mesmo exemplo;
  /// -1 se não tem.
  int _stepBackIndex(String fen) {
    for (var i = _history.length - 1; i >= 0; i--) {
      final f = _history[i].state;
      if (f.stageIndex != _stage || f.exampleIndex != _exampleIndex) break;
      if (f.fen != fen) return i;
    }
    return -1;
  }

  /// ⏮: volta ao lance anterior (a peça volta animando) e pausa.
  void demoStepBack() {
    if (!_inDemo) return;
    final index = _stepBackIndex(state.fen);
    if (index < 0) return;
    _logVoz('voltar_lance');
    _demoPause();
    final frame = _history[index];
    // O quadro que chegou à posição atual diz o lance que a desfaz.
    final arrived = index + 1 < _history.length
        ? _history[index + 1].state.transition
        : state.transition;
    _history.removeRange(index, _history.length);
    final undo =
        arrived.kind == TransitionKind.move &&
        arrived.fromFen == frame.state.fen;
    _restore(frame, undo: undo ? arrived.ucis : null);
  }

  @override
  Future<void> close() async {
    _demoTimer?.cancel();
    _demoTimer = null;
    await super.close();
    if (_checkpointPending) await _checkpointWrites;
  }

  /// Saída deliberada: cancela avanços e fecha só a retomada automática.
  /// Background e encerramento do processo conservam o checkpoint aberto.
  Future<void> leave() => _leaveFuture ??= _leave();

  Future<void> _leave() async {
    if (!_chapterDone && _chapterStart != null) {
      _log(
        AnalyticsEvents.aulaSaida(
          curso: _lessonKind,
          aulaId: lessonId,
          capituloId: partId,
          exercicioId: state.ready && _example.isPractice
              ? '$_stage/${_example.id}'
              : null,
          tempo: _chapterTime,
          etapa: _stageOpen == null ? null : _etapa(_stageOpen!),
        ),
      );
    }
    _saveScriptCheckpoint();
    final wasBackground = _background;
    _leaving = true;
    _epoch++;
    _background = true;
    _demoHold();
    try {
      await _checkpointWrites;
      await _source.leave();
    } catch (_) {
      _leaving = false;
      _leaveFuture = null;
      _background = wasBackground;
      rethrow;
    }
  }

  /// A lista mostra a partida (e não o roteiro): refutação, jogo livre e
  /// prática.
  bool get _inGame {
    final track = _scene.track;
    return track.startsWith('err:') ||
        track.startsWith('fora:') ||
        track == 'free' ||
        track == 'freeFora' ||
        track == 'pratica';
  }

  // ---- Partida contra a máquina -------------------------------------------

  /// Começa uma partida nova em [fen].
  void _resetGame(String fen) {
    _game.clear();
    _gameTop.clear();
    _gameRootFen = fen;
    _cursor = null;
    _gameSeq = 0;
  }

  /// Joga [uci] depois do lance no tabuleiro: segue um lance que já existe
  /// ali ou abre um novo (sublinha, se já havia continuação).
  _GameNode? _playGame(String uci, {String? symbol}) {
    final parent = _cursor == null ? null : _game[_cursor];
    final siblings = parent?.children ?? _gameTop;
    for (final id in siblings) {
      if (_game[id]!.uci == uci) {
        _cursor = id;
        return _game[id];
      }
    }
    final from = parent?.fen ?? _gameRootFen;
    final played = ScriptMoves.play(from, uci, keepTurn: _task);
    if (played == null) return null;
    // Na tarefa a vez não passa: os lances só se numeram, e o das pretas
    // fica com o número do lance das brancas que veio antes.
    final mover = _task
        ? ScriptMoves.moverOf(from, uci) ?? _example.student
        : _sideOf(from);
    final node = _GameNode(
      id: 'g:${++_gameSeq}',
      parent: _cursor,
      uci: uci,
      san: played.san,
      number: _task
          ? ScriptMoves.taskNumber(
              mover: mover,
              parentNumber: parent?.number,
              parentSide: parent?.side,
            )
          : int.tryParse(from.split(' ').elementAtOrNull(5) ?? '') ?? 1,
      side: mover,
      fen: played.fen,
      symbol: symbol,
    );
    _game[node.id] = node;
    siblings.add(node.id);
    _cursor = node.id;
    return node;
  }

  _GameNode? get _cursorNode => _cursor == null ? null : _game[_cursor];

  /// A posição no tabuleiro da partida.
  String get _gameFen => _cursorNode?.fen ?? _gameRootFen;

  /// As posições da partida, da de partida à do tabuleiro.
  List<String> _pathFens() {
    final fens = <String>[];
    for (var id = _cursor; id != null; id = _game[id]!.parent) {
      fens.add(_game[id]!.fen);
    }
    return [_gameRootFen, ...fens.reversed];
  }

  /// O fim da partida no lance do tabuleiro, marcado nele (a lista mostra o
  /// resultado); nulo se ela segue.
  Future<FreeEnd?> _markResult(int limit) async {
    var end = FreePlayReferee.check(_pathFens(), limit: limit, mate: _mateGoal);
    final node = _cursorNode;
    final position = GameRules.fromFen(_gameFen);
    // Com mais de 3 peças, a coroação fecha a partida se quem coroou ganha
    // (pelo juiz); senão, ela segue (T76).
    if (end == null &&
        !_mateGoal &&
        node != null &&
        node.uci.length == 5 &&
        position != null &&
        position.board.occupied.size > 3 &&
        await _judge.evaluate(position) == Wdl.loss) {
      end = FreeEnd.coroa;
    }
    if (node != null) {
      node.end = end;
      node.winner = switch (end) {
        FreeEnd.coroa || FreeEnd.material => _crownOwner(position) ?? node.side,
        FreeEnd.mate => node.side,
        _ => null,
      };
    }
    return end;
  }

  /// O dono da única peça além dos reis (a coroada), se há só três.
  static Side? _crownOwner(Position? position) {
    final board = position?.board;
    if (board == null || board.occupied.size != 3) return null;
    return board.occupied.squares
        .where((sq) => board.roleAt(sq) != Role.king)
        .map(board.sideAt)
        .firstOrNull;
  }

  /// A partida na ordem da notação: a continuação primeiro e, logo depois do
  /// lance que trocam, as sublinhas entre parênteses.
  List<ScriptMoveEntry> _gameEntries() {
    final out = <ScriptMoveEntry>[];
    ScriptMoveEntry entry(_GameNode n, int depth, {bool starts = false}) =>
        ScriptMoveEntry(
          id: n.id,
          san: n.san,
          number: n.number,
          side: n.side,
          variant: depth > 0,
          depth: depth,
          startsVariant: starts,
          symbol: n.symbol,
          result: n.result,
        );
    void line(List<String> kids, int depth) {
      while (kids.isNotEmpty) {
        final main = _game[kids.first]!;
        out.add(entry(main, depth));
        for (final id in kids.skip(1)) {
          final variant = _game[id]!;
          out.add(entry(variant, depth + 1, starts: true));
          line(variant.children, depth + 1);
        }
        kids = main.children;
      }
    }

    line(_gameTop, 0);
    return out;
  }

  /// A refutação (erro previsto ou lance fora que perde) é uma partida
  /// desde a pergunta, até o passo [stop] (exclusivo). Só o erro previsto
  /// leva "?": é o roteiro que o marca.
  void _refutationGame(String track, List<ScriptStep> steps, int stop) {
    _resetGame(_example.questionFen);
    final mark = track.startsWith('err:');
    for (var i = 0; i < stop; i++) {
      for (final uci in steps[i].moves) {
        _playGame(uci, symbol: mark && _gameTop.isEmpty ? '?' : null);
      }
    }
  }

  void _present((LessonScriptState, _Scene) built) {
    _scene = built.$2;
    _publish(built.$1);
    _saveScriptCheckpoint();
  }

  void _push() => _history.add(_Frame(state, _scene.at(_cursor)));

  ScriptTransition _transition(
    List<String> ucis, {
    required String fromFen,
    bool jump = false,
    bool seq = false,
  }) {
    final kind = jump
        ? TransitionKind.jump
        : ucis.isEmpty
        ? TransitionKind.none
        : seq || ucis.length > 1
        ? TransitionKind.seq
        : TransitionKind.move;
    return ScriptTransition(
      id: ++_tick,
      kind: kind,
      fromFen: fromFen,
      ucis: ucis,
    );
  }

  // ---- Trechos ------------------------------------------------------------

  ScriptStep _nodeStep(String track, List<ScriptStep> steps, int i) =>
      track == ScriptTracks.reveal && i == 0
      ? _example.question!.rightStep
      : steps[i];

  void _markSeen(String track, List<ScriptStep> steps, int from, int to) {
    if (!_isScriptTrack(track)) return;
    for (var i = from; i < to; i++) {
      for (final node in _tree.of(_nodeStep(track, steps, i))) {
        _seen[node.id] = ScriptRef(track, i);
      }
    }
  }

  bool _isScriptTrack(String track) =>
      track == ScriptTracks.entry ||
      track == ScriptTracks.main ||
      track == ScriptTracks.reveal ||
      track.startsWith(ScriptTracks.choicePrefix) ||
      track.startsWith(ScriptTracks.altPrefix);

  /// O último lance (UCI) jogado até o passo [stop] (exclusivo), para
  /// destacar, e o nó dele na lista.
  ({String? uci, String? nodeId}) _lastMove(
    String track,
    List<ScriptStep> steps,
    int stop,
  ) {
    for (var i = stop - 1; i >= 0; i--) {
      final step = steps[i];
      // O salto sem lance cai num lance já visto (ou no começo).
      final landing = _isScriptTrack(track) ? _nodeStep(track, steps, i) : step;
      if (!step.hasMove && _tree.anchors(landing)) {
        final id = _tree.anchorOf(landing);
        return (uci: id == null ? null : _tree.node(id)?.uci, nodeId: id);
      }
      if (!step.hasMove && _tree.of(landing).isEmpty) continue;
      final nodes = _isScriptTrack(track)
          ? _tree.of(_nodeStep(track, steps, i))
          : const <MoveNode>[];
      return (
        uci: step.hasMove ? step.moves.last : nodes.lastOrNull?.uci,
        nodeId: nodes.lastOrNull?.id,
      );
    }
    if (track != ScriptTracks.entry && _isScriptTrack(track)) {
      return _lastMove(
        ScriptTracks.entry,
        _example.entry,
        _example.entry.length,
      );
    }
    return (uci: null, nodeId: null);
  }

  /// A posição antes do passo [head]: de onde a peça sai.
  String _preFen(String track, List<ScriptStep> steps, int head) => head > 0
      ? steps[head - 1].fen
      : track == ScriptTracks.entry
      ? _example.fen
      : _example.questionFen;

  ScriptPhase _phaseOf(String track, bool last) {
    if (track == ScriptTracks.entry) {
      final over = last && _example.question == null && _example.line.isEmpty;
      return over ? _endPhase : ScriptPhase.entrada;
    }
    if (!_isScriptTrack(track)) return ScriptPhase.refutacao;
    return last ? _endPhase : ScriptPhase.linha;
  }

  ScriptPhase get _endPhase => _example.end == ScriptEnd.etapa
      ? ScriptPhase.fimEtapa
      : ScriptPhase.fimExemplo;

  /// O estado do trecho que começa em [head] de [steps].
  (LessonScriptState, _Scene) _groupState(
    String track,
    List<ScriptStep> steps,
    int head, {
    required String fromFen,
    bool jump = false,
    int? stop,
  }) {
    stop ??= GroupSpeech.end(steps, head, _say, _fits);
    final first = steps[head];
    final last = steps[stop - 1];
    _markSeen(track, steps, head, stop);
    if (!_isScriptTrack(track)) _refutationGame(track, steps, stop);
    final phase = _phaseOf(track, stop == steps.length);
    final move = _lastMove(track, steps, stop);
    final ScriptAction action = switch (phase) {
      ScriptPhase.fimEtapa => ScriptAction.proximaEtapa,
      _ => ScriptAction.continuar,
    };
    final built = state.copyWith(
      phase: phase,
      fen: last.fen,
      lastMove: move.uci,
      speech: [for (var i = head; i < stop; i++) _say(steps[i].t)],
      tone: track.startsWith(ScriptTracks.choicePrefix)
          ? (_example
                    .question!
                    .choices[int.parse(
                      track.substring(ScriptTracks.choicePrefix.length),
                    )]
                    .correct
                ? ScriptTone.good
                : ScriptTone.bad)
          : ScriptTone.neutral,
      marks: last.marks,
      arrows: last.arrows,
      primary: action,
      secondary: null,
      movable: null,
      machineThinking: false,
      currentMoveId: move.nodeId,
      transition: _transition(
        first.moves,
        fromFen: first.moves.isEmpty ? fromFen : _preFen(track, steps, head),
        jump: jump || first.jump,
        seq: first.seq.isNotEmpty,
      ),
    );
    return (
      built,
      _Scene(
        track: track,
        steps: steps,
        head: head,
        end: stop,
        cursor: _cursor,
      ),
    );
  }

  void _showQuestion({
    String? speechKey,
    required String fromFen,
    bool jump = false,
  }) => _present(_questionState(speechKey, fromFen, jump));

  (LessonScriptState, _Scene) _questionState(
    String? speechKey,
    String fromFen,
    bool jump,
  ) {
    final question = _example.question!;
    final fen = _example.questionFen;
    final move = _lastMove(
      ScriptTracks.entry,
      _example.entry,
      _example.entry.length,
    );
    return (
      state.copyWith(
        phase: ScriptPhase.pergunta,
        fen: fen,
        lastMove: move.uci,
        speech: [_say(speechKey ?? question.t)],
        tone: ScriptTone.neutral,
        marks: const [],
        arrows: const [],
        // Ver resposta é o botão cheio (canvas E2a).
        primary: question.choices.isEmpty ? ScriptAction.verResposta : null,
        secondary: null,
        movable: question.choices.isEmpty ? _sideOf(fen) : null,
        machineThinking: false,
        currentMoveId: move.nodeId,
        transition: _transition(const [], fromFen: fromFen, jump: jump),
      ),
      const _Scene(track: 'question'),
    );
  }

  // ---- Botões -------------------------------------------------------------

  Future<void> onAction(ScriptAction action) async {
    if (_leaving ||
        (_example.isPractice && (_inputBusy || state.machineThinking))) {
      return;
    }
    if (_refutation != null &&
        action != ScriptAction.tentarDeNovo &&
        action != ScriptAction.verResposta) {
      return;
    }
    switch (action) {
      case ScriptAction.continuar:
        await _continue();
      case ScriptAction.verResposta:
        if (_example.isPractice) {
          await _showPracticeSolution();
          break;
        }
        if (state.phase != ScriptPhase.pergunta) return;
        _chapterHints++;
        _push();
        _present(
          _groupState(
            ScriptTracks.reveal,
            ScriptTracks.steps(_example, ScriptTracks.reveal),
            0,
            fromFen: state.fen,
          ),
        );
      case ScriptAction.proximaEtapa:
        _push();
        await _nextStage();
      case ScriptAction.voltarInicio:
        await _backToStart();
      case ScriptAction.tentarDeNovo:
        _retryAfterError();
      case ScriptAction.linhaPrincipal:
        await _backToLine();
      case ScriptAction.reverIdeia:
        await _enterStage(0);
      case ScriptAction.proximaParte:
        await finishPart();
    }
    await _checkpointWrites;
  }

  Future<void> _continue() async {
    switch (state.phase) {
      case ScriptPhase.entrada:
        _push();
        if (_scene.end < _scene.steps.length) {
          _present(
            _groupState(
              _scene.track,
              _scene.steps,
              _scene.end,
              fromFen: state.fen,
            ),
          );
        } else if (_example.question != null) {
          _showQuestion(fromFen: state.fen);
        } else {
          _present(
            _groupState(
              ScriptTracks.main,
              ScriptTracks.steps(_example, ScriptTracks.main),
              0,
              fromFen: state.fen,
            ),
          );
        }
      case ScriptPhase.linha:
        _push();
        _present(
          _groupState(
            _scene.track,
            _scene.steps,
            _scene.end,
            fromFen: state.fen,
          ),
        );
      case ScriptPhase.refutacao:
        _push();
        if (_scene.end < _scene.steps.length) {
          _present(
            _groupState(
              _scene.track,
              _scene.steps,
              _scene.end,
              fromFen: state.fen,
            ),
          );
        } else if (_example.question!.free case final free?) {
          await _startFree(
            kept: false,
            speech: _say(free.t),
            offScript: _scene.track.startsWith('fora:'),
          );
        } else {
          _returnToQuestion();
        }
      case ScriptPhase.fimExemplo:
        _push();
        await _nextExample();
      case ScriptPhase.livreFim:
        if (state.primary != ScriptAction.continuar) {
          await _backToLine();
          return;
        }
        // Depois da fala do fim, o convite a ver a linha principal.
        _push();
        _publish(
          state.copyWith(
            speech: [_say(_seeLineKey)],
            primary: ScriptAction.linhaPrincipal,
          ),
        );
      case ScriptPhase.praticaFim:
        await _nextExample();
      default:
        break;
    }
  }

  Future<void> _nextExample() async {
    final next = _exampleIndex + 1;
    if (next < _stageData.examples.length) {
      await _enterExample(next, jump: true);
    } else {
      await _nextStage();
    }
  }

  Future<void> _nextStage() async {
    final next = _stage + 1;
    if (next < _script.stages.length) {
      if (_stageOpen == _stage) _logStageEnd();
      await _enterStage(next, keep: true);
    } else {
      await finishPart();
    }
  }

  /// Conclui a parte (`completePart`); a tela navega pelo `outcome`.
  Future<void> finishPart() async {
    await _checkpointWrites;
    final outcome = await _source.completePart(lessonId, partId);
    if (isClosed || _leaving) return;
    if (!_chapterDone && _chapterStart != null) {
      _logStageEnd();
      _chapterDone = true;
      _log(
        AnalyticsEvents.aulaCapituloFim(
          curso: _lessonKind,
          aulaId: lessonId,
          capituloId: partId,
          capitulo: _chapter,
          tempo: _chapterTime,
          exercicios: _chapterExercises,
          erros: _chapterErrors,
          dicas: _chapterHints,
        ),
      );
    }
    emit(state.copyWith(outcome: outcome));
  }

  /// Juiz lista: depois do erro, a pergunta de novo com a fala `volta`.
  void _returnToQuestion() {
    final question = _example.question!;
    final index = _history.lastIndexWhere(
      (f) => f.state.phase == ScriptPhase.pergunta,
    );
    if (index >= 0) _history.removeRange(index, _history.length);
    _epoch++;
    _showQuestion(
      speechKey: question.back ?? question.t,
      fromFen: state.fen,
      jump: true,
    );
  }

  /// Volta à pergunta depois do jogo livre, ou recomeça a prática.
  Future<void> _backToStart() async {
    if (state.phase == ScriptPhase.praticaFim) {
      await _enterExample(_exampleIndex);
      return;
    }
    final index = _history.lastIndexWhere(
      (f) => f.state.phase == ScriptPhase.pergunta,
    );
    if (index < 0) return;
    _epoch++;
    _history.removeRange(index, _history.length);
    _showQuestion(
      speechKey: _example.question!.free?.back,
      fromFen: state.fen,
      jump: true,
    );
  }

  /// O jogo livre acabou bem: volta à posição da pergunta e segue a linha a
  /// partir do lance certo, como se o aluno o tivesse jogado.
  Future<void> _backToLine() async {
    final index = _history.lastIndexWhere(
      (f) => f.state.phase == ScriptPhase.pergunta,
    );
    if (index < 0) return;
    _epoch++;
    _history.removeRange(index + 1, _history.length);
    final steps = ScriptTracks.steps(_example, ScriptTracks.main);
    _present(
      _groupState(ScriptTracks.main, steps, 0, fromFen: state.fen, jump: true),
    );
  }

  // ---- ◀ e lista ----------------------------------------------------------

  void back() {
    if (_example.isPractice &&
        (_refutation != null || _practiceSolution || _practiceIssue != null)) {
      return;
    }
    final demo = _inDemo;
    // Quem volta quer reler: o passo automático para onde está.
    if (state.demo != null) _demoPause();
    if (_history.isEmpty) {
      // Etapa 2 aberta direto: o ◀ volta ao começo da etapa 1.
      if (demo && _stage > 0) unawaited(_enterStage(_stage - 1, keep: true));
      return;
    }
    final phase = state.phase;
    final _Frame frame;
    if (phase == ScriptPhase.refutacao ||
        phase == ScriptPhase.livrePerdido ||
        phase == ScriptPhase.livreMantido) {
      final index = _history.lastIndexWhere(
        (f) => f.state.phase == ScriptPhase.pergunta,
      );
      if (index < 0) return;
      frame = _history[index];
      _history.removeRange(index, _history.length);
    } else {
      frame = _history.removeLast();
    }
    final last = state.transition;
    final undo =
        last.kind == TransitionKind.move && last.fromFen == frame.state.fen;
    _restore(frame, undo: undo ? last.ucis : null);
  }

  /// Volta ao quadro [frame]; [undo]: os lances que a peça desfaz animando
  /// (senão, corte).
  void _restore(_Frame frame, {List<String>? undo}) {
    _epoch++;
    _refutation = null;
    final from = state.fen;
    if (frame.state.stageIndex != _stage) {
      _stage = frame.state.stageIndex;
      _loadExample(frame.state.exampleIndex);
    } else if (frame.state.exampleIndex != _exampleIndex) {
      _loadExample(frame.state.exampleIndex);
    }
    _scene = frame.scene;
    _cursor = frame.scene.cursor;
    _publish(
      frame.state.copyWith(
        machineThinking: false,
        transition: ScriptTransition(
          id: ++_tick,
          kind: undo != null ? TransitionKind.back : TransitionKind.jump,
          fromFen: from,
          ucis: undo ?? const [],
        ),
      ),
    );
    _saveScriptCheckpoint();
  }

  /// Toque num lance já visto: mostra o passo dele (e a fala).
  Future<void> goToMove(String id) async {
    if (state.demo != null) _demoPause();
    if (_game.containsKey(id)) return _goToGameMove(id);
    final ref = _seen[id];
    if (ref == null || _example.isPractice) return;
    _epoch++;
    final steps = ScriptTracks.steps(_example, ref.track);
    final groups = GroupSpeech.groups(steps, _say, _fits);
    final target = groups.indexWhere(
      (g) => ref.index >= g.$1 && ref.index < g.$2,
    );
    if (target < 0) return;
    final frames = <_Frame>[];
    void collect(String track, List<ScriptStep> list, int count) {
      final all = GroupSpeech.groups(list, _say, _fits);
      for (var g = 0; g < count; g++) {
        final built = _groupState(track, list, all[g].$1, fromFen: state.fen);
        frames.add(_Frame(built.$1, built.$2));
      }
    }

    if (ref.track != ScriptTracks.entry) {
      collect(ScriptTracks.entry, _example.entry, _entryGroups);
      if (_example.question != null) {
        final built = _questionState(null, state.fen, false);
        frames.add(_Frame(built.$1, built.$2));
      }
    }
    collect(ref.track, steps, target);
    final current = _groupState(
      ref.track,
      steps,
      groups[target].$1,
      fromFen: state.fen,
      jump: true,
    );
    _history
      ..clear()
      ..addAll(frames);
    _present(current);
  }

  int get _entryGroups =>
      GroupSpeech.groups(_example.entry, _say, _fits).length;

  /// A tela mede se [fits] cabe; recompõe o trecho em tela.
  void setSpeechFits(SpeechFits? fits) {
    _fits = fits;
    if (!state.ready || _scene.steps.isEmpty) return;
    const grouped = {
      ScriptPhase.entrada,
      ScriptPhase.linha,
      ScriptPhase.fimExemplo,
      ScriptPhase.fimEtapa,
      ScriptPhase.refutacao,
    };
    if (!grouped.contains(state.phase)) return;
    final stop = GroupSpeech.end(_scene.steps, _scene.head, _say, fits);
    if (stop == _scene.end) return;
    final built = _groupState(
      _scene.track,
      _scene.steps,
      _scene.head,
      fromFen: state.fen,
    );
    _present((
      built.$1.copyWith(
        transition: ScriptTransition(id: ++_tick, fromFen: state.fen),
      ),
      built.$2,
    ));
  }

  // ---- Lance do aluno -----------------------------------------------------

  bool _inputBusy = false;

  Future<void> onMove(String uci) async {
    if (_inputBusy || _practiceIssue != null) return;
    if (_practiceSolution && _guidedMove != null && uci != _guidedMove) return;
    _inputBusy = true;
    try {
      await _onMove(uci);
      if (_practiceSolution &&
          state.phase == ScriptPhase.praticaVez &&
          !state.machineThinking &&
          !_leaving &&
          !isClosed) {
        await _guidePracticeSolution();
      }
    } finally {
      _inputBusy = false;
    }
  }

  Future<void> _onMove(String uci) async {
    if (_leaving) return;
    final movable = state.movable;
    if (!state.ready || movable == null || movable != _sideOf(state.fen)) {
      return;
    }
    final legal = ScriptMoves.legal(
      state.fen,
      uci,
      pieces: _movablePieces(state.phase),
    );
    if (legal == null) return;
    if (state.phase == ScriptPhase.pergunta) return _answer(legal);
    if (state.phase == ScriptPhase.praticaVez) {
      switch (_practiceKind) {
        case PracticeKind.estrelas:
          return _starMove(legal);
        case PracticeKind.lance:
          return _findMove(legal);
        case PracticeKind.toque:
          return;
        default:
          break;
      }
    }
    final position = GameRules.fromFen(state.fen);
    final move = Move.parse(legal);
    if (position == null || move == null) return;
    switch (state.phase) {
      case ScriptPhase.livrePerdido || ScriptPhase.livreMantido:
        await _freeMove(position, move);
      case ScriptPhase.praticaVez:
        await _practiceMove(position, move);
      default:
        break;
    }
  }

  bool get _wantsWin => _example.goal.wantsWin || _mateGoal;
  bool get _mateGoal => _example.goal == ScriptGoal.mate;

  /// O `mate` com tabela do roteiro (T77, bispo e cavalo): o lance do aluno é
  /// julgado como no `ganhar` e a máquina defende pela tabela. Sem tabela, o
  /// lance não é julgado e o Stockfish defende.
  bool get _mateByEngine => _mateGoal && _table.length == 0;

  /// O fim cumpre o objetivo: no `mate`, só o mate.
  /// Coroação, mate e peça ganha cumprem se o vencedor é o aluno (ganhar
  /// também cumpre o empatar); o resto cumpre só o empatar (T76, T78).
  bool _meets(FreeEnd end) {
    if (_mateGoal) return end == FreeEnd.mate;
    final winner = _cursorNode?.winner;
    if (winner != null &&
        (end == FreeEnd.coroa ||
            end == FreeEnd.mate ||
            end == FreeEnd.material)) {
      return winner == _example.student;
    }
    return end.meets(_wantsWin);
  }

  // `casa` usa as falas genéricas do `ganhar`.
  String get _goalName =>
      _example.goal == ScriptGoal.casa ? 'ganhar' : _example.goal.name;

  /// A fala genérica do erro na prática: o `mate` usa a do `ganhar` (o lance
  /// que deixa a vitória escapar).
  String get _refuteGoal => _mateGoal ? 'ganhar' : _goalName;

  /// O convite a ver a linha principal (a fala com o link).
  String get _seeLineKey => 'gen.verLinha.$_goalName';

  Future<void> _answer(String uci) async {
    final question = _example.question!;
    final from = state.fen;
    final covered = question.covers(uci);
    if (!covered && question.judge == ScriptJudge.lista) {
      return _bounce(uci, question.outside ?? 'ini.fora');
    }
    _push();
    final errors = question.errors[uci];
    final alternative = question.alternatives[uci];
    if (errors != null) {
      _present(_groupState('err:$uci', errors, 0, fromFen: from));
    } else if (alternative != null) {
      _present(
        _groupState(
          ScriptTracks.alt(uci),
          ScriptTracks.steps(_example, ScriptTracks.alt(uci)),
          0,
          fromFen: from,
        ),
      );
    } else if (question.right.contains(uci)) {
      _present(
        _groupState(
          ScriptTracks.main,
          ScriptTracks.steps(_example, ScriptTracks.main),
          0,
          fromFen: from,
        ),
      );
    } else {
      final position = GameRules.fromFen(from)!;
      final after = position.playUnchecked(Move.parse(uci)!);
      final verdict = JudgeMove.ofWdl(
        await _judge.evaluate(after),
        wantsWin: _wantsWin,
      );
      if (isClosed || _leaving) return;
      if (verdict == MoveVerdict.loses) {
        _present(
          _groupState(
            'fora:$uci',
            [
              ScriptStep(
                fen: after.fen,
                t: 'gen.foraPerde.$_goalName',
                move: uci,
              ),
            ],
            0,
            fromFen: from,
          ),
        );
      } else {
        _resetGame(from);
        _playGame(uci)?.kept = true;
        _freeSpeech = _say('gen.foraMantem.$_goalName');
        await _freeProceed(
          kept: true,
          speech: _freeSpeech,
          uci: uci,
          fromFen: from,
          offScript: true,
        );
      }
    }
  }

  // ---- Jogo livre ---------------------------------------------------------

  Side get _machineSide => _task
      ? _example.student.opposite
      : _example.isPractice
      ? _example.practice!.machine
      : _example.question!.free?.machine ?? _example.student.opposite;

  /// O jogo livre começou num lance fora do roteiro (e não num erro previsto).
  bool get _offScript => _scene.track == 'freeFora';

  /// O lado que joga na posição [fen] pode mexer: é a vez do aluno.
  Side? _studentTurn(String fen) =>
      _sideOf(fen) == _machineSide ? null : _sideOf(fen);

  /// Começa o jogo livre na posição da partida (depois da refutação).
  Future<void> _startFree({
    required bool kept,
    required String speech,
    required bool offScript,
  }) async {
    final fen = _gameFen;
    _freeSpeech = speech;
    _scene = _Scene(
      track: offScript ? 'freeFora' : 'free',
      kept: kept,
      cursor: _cursor,
    );
    final base = state.copyWith(
      phase: kept ? ScriptPhase.livreMantido : ScriptPhase.livrePerdido,
      fen: fen,
      speech: [speech],
      tone: ScriptTone.neutral,
      marks: const [],
      arrows: const [],
      primary: null,
      // Em todo jogo livre contra a máquina, a saída para a linha
      // principal fica embaixo (Gabriel, 14/10/2026).
      secondary: ScriptAction.linhaPrincipal,
      movable: _studentTurn(fen),
      machineThinking: false,
      transition: _transition(const [], fromFen: fen),
    );
    // A refutação pode ter acabado a partida (o rei capturou o peão).
    final end = await _markResult(freeLimit);
    if (isClosed || _leaving) return;
    if (end != null) {
      _publish(_finishFree(base, end, kept));
      return;
    }
    _publish(base);
    if (_sideOf(fen) == _machineSide) await _machineReply();
  }

  Future<void> _freeMove(Position position, Move move) async {
    final from = state.fen;
    _push();
    var kept = _scene.kept;
    var speech = state.speech.first;
    if (state.phase == ScriptPhase.livreMantido) {
      final verdict = await JudgeMove.judgeWith(
        _judge,
        position,
        move,
        wantsWin: _wantsWin,
      );
      if (isClosed || _leaving) return;
      kept = verdict == MoveVerdict.keeps;
      speech = _say(
        kept ? 'gen.segueBem.$_goalName' : 'gen.estragou.$_goalName',
      );
    }
    _playGame(move.uci)?.kept = kept;
    await _freeProceed(
      kept: kept,
      speech: speech,
      uci: move.uci,
      fromFen: from,
      offScript: _offScript,
    );
  }

  /// Emite a posição depois do lance do aluno (já na partida) e passa a
  /// vez: fim de jogo ou resposta da máquina.
  Future<void> _freeProceed({
    required bool kept,
    required String speech,
    required String uci,
    required String fromFen,
    required bool offScript,
  }) async {
    final end = await _markResult(freeLimit);
    if (isClosed || _leaving) return;
    _scene = _Scene(
      track: offScript ? 'freeFora' : 'free',
      kept: kept,
      cursor: _cursor,
    );
    final phase = kept ? ScriptPhase.livreMantido : ScriptPhase.livrePerdido;
    final base = state.copyWith(
      phase: phase,
      fen: _gameFen,
      lastMove: uci,
      speech: [speech],
      tone: ScriptTone.neutral,
      marks: const [],
      arrows: const [],
      primary: null,
      secondary: ScriptAction.linhaPrincipal,
      movable: null,
      machineThinking: false,
      transition: _transition([uci], fromFen: fromFen),
    );
    if (end != null) {
      _publish(_finishFree(base, end, kept));
      return;
    }
    // A fala do lance do aluno só vem com a resposta da máquina; até lá, os
    // pontinhos no balão.
    _publish(base.copyWith(speech: state.speech, machineThinking: true));
    await _machineReply(speech: base.speech, tone: base.tone);
  }

  LessonScriptState _finishFree(
    LessonScriptState base,
    FreeEnd end,
    bool kept,
  ) {
    final free = _example.question!.free;
    final text = free?.ends[end.name] ?? 'gen.fim.${end.name}';
    // Cumpriu o objetivo: o Viktor volta à ideia. Não cumpriu: diz o que a
    // posição dá e convida a ver a linha principal (Gabriel, 14/10/2026).
    final next = kept && _meets(end)
        ? 'gen.voltaIdeia'
        : _meets(end)
        ? null
        : _seeLineKey;
    if (next == _seeLineKey) {
      // A frase com o link é um passo sozinho, depois da fala do fim: no
      // balão de 2 linhas do 360 o link nunca fica no corte (T71, opção D).
      return base.copyWith(
        phase: ScriptPhase.livreFim,
        speech: [_say(text)],
        primary: ScriptAction.continuar,
        secondary: null,
        movable: null,
        machineThinking: false,
      );
    }
    return base.copyWith(
      phase: ScriptPhase.livreFim,
      speech: [_say(text), if (next != null) _say(next)],
      // Um botão só: voltar ao início e ver a linha davam no mesmo lugar
      // (Gabriel, 14/10/2026).
      primary: ScriptAction.linhaPrincipal,
      secondary: null,
      movable: null,
      machineThinking: false,
    );
  }

  /// A máquina responde depois de [machineDelay], com os pontinhos no balão;
  /// a resposta traz a fala [speech] (e o [tone]), se houver.
  Future<void> _machineReply({List<String>? speech, ScriptTone? tone}) async {
    if (_leaving) return;
    final epoch = _epoch;
    emit(state.copyWith(machineThinking: true, movable: null));
    await _delay(machineDelay);
    if (isClosed || epoch != _epoch) return;
    final from = _gameFen;
    final position = GameRules.fromFen(from);
    final uci = position == null ? null : await _machineMove(position);
    if (isClosed || epoch != _epoch) return;
    final node = uci == null ? null : _playGame(uci);
    if (node == null) {
      _practiceIssue = ScriptPracticeIssue.opponentUnavailable;
      _publish(
        state.copyWith(
          machineThinking: false,
          movable: null,
          primary: ScriptAction.tentarDeNovo,
        ),
      );
      return;
    }
    node.kept = _scene.kept;
    final practice = state.phase == ScriptPhase.praticaVez;
    final end = await _markResult(
      practice ? _example.practice!.limit : freeLimit,
    );
    if (isClosed || epoch != _epoch) return;
    _scene = _scene.at(_cursor);
    final base = state.copyWith(
      fen: node.fen,
      lastMove: uci,
      speech: speech ?? state.speech,
      tone: tone ?? state.tone,
      machineThinking: false,
      movable: null,
      transition: _transition([uci!], fromFen: from),
    );
    if (end != null) {
      _publish(
        practice
            ? _finishPractice(base, end)
            : _finishFree(base, end, _scene.kept),
      );
      return;
    }
    _publish(base.copyWith(movable: _sideOf(node.fen)));
  }

  /// O lance da máquina em [position]: no `mate` sem tabela, o do motor; até
  /// 3 peças, o da tabela KPK; com mais, o da tabela do roteiro e, fora dela,
  /// o do motor (T76). Sem fonte verificável, devolve nulo para permitir retry.
  Future<String?> _machineMove(Position position) async {
    if (_mateByEngine) return _engineMove(position);
    if (position.board.occupied.size > 3) {
      final best = _table.best(position.fen);
      final move = best == null ? null : Move.parse(best);
      if (move != null && position.isLegal(move)) return best;
      return _engineMove(position);
    }
    if (_oracle.evaluate(position).isOutside) return null;
    final best = MachineMove.choose(_oracle, position);
    final move = best == null ? null : Move.parse(best);
    if (move == null || !position.isLegal(move)) return null;
    final after = position.playUnchecked(move);
    return _oracle.evaluate(after).isOutside && !after.isGameOver ? null : best;
  }

  /// Only an actual legal engine result is accepted. Engine failure is not
  /// evidence for the alphabetically first legal move.
  Future<String?> _engineMove(Position position) async {
    try {
      final move = await _opponent?.pickMove(position, thinkTime: engineTime);
      if (move != null && position.isLegal(move)) return move.uci;
    } on Object {
      // The caller presents a retryable unavailable state.
    }
    return null;
  }

  /// Toque num lance da partida (jogo livre ou prática): o tabuleiro volta a
  /// ele e, se é a vez do aluno, ele pode jogar outro lance, que abre uma
  /// sublinha. Na refutação a lista só mostra.
  Future<void> _goToGameMove(String id) async {
    final node = _game[id]!;
    final practice = _example.isPractice;
    const free = {
      ScriptPhase.livrePerdido,
      ScriptPhase.livreMantido,
      ScriptPhase.livreFim,
    };
    const drill = {ScriptPhase.praticaVez, ScriptPhase.praticaFim};
    if (!(practice ? drill : free).contains(state.phase)) return;
    if (practice &&
        (_refutation != null || _practiceSolution || _practiceIssue != null)) {
      return;
    }
    if (id == _cursor && !state.machineThinking) return;
    _epoch++;
    _push();
    _cursor = id;
    _scene = _Scene(track: _scene.track, kept: node.kept, cursor: id);
    final base = state.copyWith(
      phase: practice
          ? ScriptPhase.praticaVez
          : node.kept
          ? ScriptPhase.livreMantido
          : ScriptPhase.livrePerdido,
      fen: node.fen,
      lastMove: node.uci,
      speech: [practice ? _say(_example.practice!.t) : _freeSpeech],
      tone: ScriptTone.neutral,
      marks: const [],
      arrows: const [],
      primary: null,
      secondary: practice ? null : ScriptAction.linhaPrincipal,
      movable: _studentTurn(node.fen),
      machineThinking: false,
      transition: _transition(const [], fromFen: state.fen, jump: true),
    );
    final end = node.end;
    if (end != null) {
      _publish(
        practice
            ? _finishPractice(base, end)
            : _finishFree(base, end, node.kept),
      );
      return;
    }
    if (_practiceKind == PracticeKind.estrelas && _starsLeft().isEmpty) {
      _publish(_finishTask(base, 'ini.estrelas.sucesso'));
      return;
    }
    _publish(base);
    // O lance do aluno ainda sem resposta (tocado enquanto a máquina
    // pensava): ela responde agora.
    final game = !practice || _practiceKind == PracticeKind.jogo;
    if (game && base.movable == null && node.children.isEmpty) {
      await _machineReply();
    }
  }

  // ---- Prática ------------------------------------------------------------

  bool _practiceSolution = false;
  String? _guidedMove;
  ScriptPracticeIssue? _practiceIssue;
  final Set<String> _assistedPractices = {};
  bool get showingPracticeSolution =>
      _practiceSolution && state.phase == ScriptPhase.praticaVez;
  ScriptPracticeIssue? get practiceIssue => _practiceIssue;

  Future<void> retryPracticeIssue() async {
    if (_leaving || _inputBusy || _practiceIssue == null) return;
    final issue = _practiceIssue;
    _practiceIssue = null;
    if (issue == ScriptPracticeIssue.opponentUnavailable) {
      await _machineReply();
      if (_practiceIssue == null &&
          _practiceSolution &&
          state.phase == ScriptPhase.praticaVez) {
        await _guidePracticeSolution();
      }
    } else {
      await _guidePracticeSolution();
    }
  }

  /// A complete authored continuation is checked before exposing its first
  /// move. Every reply and subsequent student move must remain legal.
  List<String>? _authoredPracticeLine(String fen, int turn) {
    final line = _example.practice!.line;
    if (turn >= line.length) return const [];
    final step = line[turn];
    for (final uci in step.right) {
      final played = ScriptMoves.play(fen, uci, keepTurn: _task);
      if (played == null) continue;
      var after = played.fen;
      final moves = [uci];
      if (turn + 1 < line.length && step.reply != null) {
        final reply = ScriptMoves.play(after, step.reply!, keepTurn: _task);
        if (reply == null) continue;
        moves.add(step.reply!);
        after = reply.fen;
      }
      final rest = _authoredPracticeLine(after, turn + 1);
      if (rest != null) return [...moves, ...rest];
    }
    return null;
  }

  Future<void> _showPracticeSolution() async {
    final targetError =
        _practiceKind == PracticeKind.toque &&
        state.phase == ScriptPhase.praticaVez &&
        state.tone == ScriptTone.bad;
    if (!targetError &&
        (state.phase != ScriptPhase.praticaFim ||
            state.tone == ScriptTone.good)) {
      return;
    }
    if (!targetError) {
      if (_refutation != null) {
        _retryAfterError();
      } else {
        await _startPractice(state.fen);
      }
    }
    final key = '$_stage/${_example.id}';
    if (_assistedPractices.add(key)) _chapterHints++;
    _practiceSolution = true;
    if (_practiceIssue != null) return;
    await _guidePracticeSolution();
  }

  Future<void> _guidePracticeSolution() async {
    final epoch = _epoch;
    _guidedMove = null;
    _publish(state.copyWith(machineThinking: true, movable: null));
    final practice = _example.practice!;
    if (practice.kind == PracticeKind.toque ||
        practice.kind == PracticeKind.estrelas) {
      final target = practice.kind == PracticeKind.toque
          ? practice.targets.elementAtOrNull(state.touched.length)
          : _starsLeft().firstOrNull;
      if (target != null) {
        _publish(
          state.copyWith(
            marks: [target],
            touchMiss: null,
            tone: ScriptTone.neutral,
            primary: null,
            secondary: null,
            machineThinking: false,
            movable: practice.kind == PracticeKind.toque
                ? null
                : _studentTurn(state.fen),
          ),
        );
        return;
      }
    } else {
      String? uci;
      if (practice.kind == PracticeKind.lance) {
        uci = _authoredPracticeLine(state.fen, _studentMoves())?.firstOrNull;
      } else {
        final position = GameRules.fromFen(state.fen);
        if (position != null) {
          final table = _table.best(state.fen);
          final tableMove = table == null ? null : Move.parse(table);
          if (tableMove != null && position.isLegal(tableMove)) {
            uci = table;
          } else {
            uci = await _machineMove(position);
          }
        }
      }
      if (isClosed || _leaving || epoch != _epoch) return;
      if (uci != null &&
          ScriptMoves.legal(
                state.fen,
                uci,
                pieces: _movablePieces(state.phase),
              ) !=
              null) {
        _guidedMove = uci;
        _publish(
          state.copyWith(
            marks: const [],
            arrows: [
              ScriptArrow(uci.substring(0, 2), uci.substring(2, 4), 'g'),
            ],
            tone: ScriptTone.neutral,
            primary: null,
            secondary: null,
            machineThinking: false,
            movable: _studentTurn(state.fen),
          ),
        );
        return;
      }
    }
    _practiceIssue = ScriptPracticeIssue.solutionUnavailable;
    _publish(
      state.copyWith(
        machineThinking: false,
        movable: null,
        primary: ScriptAction.tentarDeNovo,
        secondary: null,
        marks: const [],
        arrows: const [],
      ),
    );
  }

  Future<void> _startPractice(
    String fromFen, {
    LessonCheckpoint? checkpoint,
  }) async {
    final practice = _example.practice!;
    final fen = _example.fen;
    _resetGame(fen);
    for (final uci in checkpoint?.moves ?? const <String>[]) {
      _playGame(uci);
    }
    _scene = const _Scene(track: 'pratica');
    _scene = _scene.at(_cursor);
    final touch = practice.kind == PracticeKind.toque;
    final touched = checkpoint?.collected ?? const <String>[];
    final restoredFen = _gameFen;
    var base = state.copyWith(
      phase: ScriptPhase.praticaVez,
      fen: restoredFen,
      lastMove: _cursorNode?.uci,
      speech: [
        if (!touch || touched.isEmpty) _say(practice.t),
        if (touch && touched.length < practice.targets.length)
          _touchAsk(practice.targets[touched.length]),
      ],
      tone: ScriptTone.neutral,
      marks: const [],
      arrows: const [],
      primary: null,
      secondary: null,
      movable: touch ? null : _studentTurn(restoredFen),
      machineThinking: false,
      currentMoveId: null,
      transition: _transition(const [], fromFen: fromFen, jump: true),
      touched: touched,
      touchMiss: null,
    );
    if (checkpoint != null) {
      final done = switch (practice.kind) {
        PracticeKind.toque => touched.length == practice.targets.length,
        PracticeKind.estrelas => _starsLeft().isEmpty,
        PracticeKind.lance => _studentMoves() >= practice.line.length,
        PracticeKind.jogo => false,
      };
      if (done) {
        base = _finishTask(base, switch (practice.kind) {
          PracticeKind.toque => 'ini.toque.sucesso',
          PracticeKind.estrelas => 'ini.estrelas.sucesso',
          _ => 'ini.lance.certo',
        });
      } else if (practice.kind == PracticeKind.jogo) {
        final end = await _markResult(practice.limit);
        final arrived = _example.kingOnSquare(GameRules.fromFen(restoredFen)!);
        if (arrived || end != null) {
          base = _finishPractice(base, arrived ? null : end);
        }
      }
    }
    _publish(base);
    if (practice.kind == PracticeKind.jogo &&
        base.phase == ScriptPhase.praticaVez &&
        _sideOf(restoredFen) == practice.machine) {
      await _machineReply();
    }
  }

  /// "Clique na casa {casa}."
  String _touchAsk(String square) =>
      _say('ini.toque.pedido').replaceAll('{casa}', square);

  /// Toque numa casa (prática do tipo toque): a pedida fica verde e vem a
  /// próxima; outra fica vermelha e o pedido continua o mesmo.
  Future<void> onSquare(String square) async {
    if (_leaving || _practiceIssue != null || !state.ready || !state.touching) {
      return;
    }
    final targets = _example.practice!.targets;
    final done = state.touched.length;
    if (done >= targets.length) return;
    final target = targets[done];
    if (_practiceSolution && square != target) return;
    if (square != target) {
      _publish(
        state.copyWith(
          speech: [
            _say('ini.toque.errado')
                .replaceAll('{clicada}', square)
                .replaceAll('{casa}', target),
          ],
          tone: ScriptTone.bad,
          secondary: ScriptAction.verResposta,
          touchMiss: square,
        ),
      );
      return;
    }
    final touched = [...state.touched, square];
    final base = state.copyWith(
      touched: touched,
      touchMiss: null,
      tone: ScriptTone.good,
      secondary: null,
    );
    if (touched.length == targets.length) {
      _publish(_finishTask(base, 'ini.toque.sucesso'));
      return;
    }
    _publish(base.copyWith(speech: [_touchAsk(targets[touched.length])]));
    if (_practiceSolution) await _guidePracticeSolution();
  }

  /// Na prática, o erro permanece até uma ação explícita; na pergunta,
  /// o lance fora da lista volta após [undoDelay].
  Future<void> _bounce(String uci, String key) async {
    final from = state.fen;
    final played = ScriptMoves.play(from, uci, keepTurn: _task);
    if (played == null) return;
    final epoch = ++_epoch;
    final before = state;
    final practice = _example.isPractice;
    if (practice) {
      _refutation = _Refutation(
        before: before,
        scene: _scene,
        cursor: _cursor,
        known: _game.keys.toSet(),
      );
      _playGame(uci, symbol: '?');
      _scene = _scene.at(_cursor);
    }
    // Fala em duas partes (`.1` o que o lance perde, `.2` o porquê), como na
    // prática contra a máquina; sem partes, a chave inteira.
    final speech = _texts.has('$key.1')
        ? [_say('$key.1'), if (_texts.has('$key.2')) _say('$key.2')]
        : [_say(key)];
    _publish(
      state.copyWith(
        phase: practice ? ScriptPhase.praticaFim : state.phase,
        primary: practice ? ScriptAction.tentarDeNovo : state.primary,
        secondary: practice ? ScriptAction.verResposta : state.secondary,
        fen: played.fen,
        lastMove: uci,
        speech: speech,
        tone: ScriptTone.bad,
        movable: null,
        dests: null,
        transition: _transition([uci], fromFen: from),
      ),
    );
    if (practice) return;
    await _delay(undoDelay);
    if (isClosed || epoch != _epoch) return;
    emit(
      before.copyWith(
        speech: speech,
        tone: ScriptTone.bad,
        transition: ScriptTransition(
          id: ++_tick,
          kind: TransitionKind.back,
          fromFen: played.fen,
          ucis: [uci],
        ),
      ),
    );
  }

  /// Estrelas: a peça anda; pegou a última, acabou.
  Future<void> _starMove(String uci) async {
    final from = state.fen;
    _push();
    final node = _playGame(uci);
    if (node == null) return;
    _scene = _scene.at(_cursor);
    final base = state.copyWith(
      fen: node.fen,
      lastMove: uci,
      speech: [_say(_example.practice!.t)],
      tone: ScriptTone.neutral,
      movable: _example.student,
      transition: _transition([uci], fromFen: from),
    );
    _publish(
      _starsLeft().isEmpty ? _finishTask(base, 'ini.estrelas.sucesso') : base,
    );
  }

  /// Quantos lances do aluno a partida tem até o tabuleiro.
  int _studentMoves() {
    var count = 0;
    for (var id = _cursor; id != null; id = _game[id]!.parent) {
      if (_game[id]!.side == _example.student) count++;
    }
    return count;
  }

  /// Achar o lance: o certo segue (com a resposta, se há); o errado volta.
  Future<void> _findMove(String uci) async {
    final practice = _example.practice!;
    final turn = _studentMoves();
    if (turn >= practice.line.length) return;
    final step = practice.line[turn];
    if (!step.right.contains(uci)) {
      // Erro com fala própria: `erros` no primeiro lance, `errosPos` em
      // qualquer vez (pela posição).
      final error = practice.errorKey(state.fen, uci, start: _example.fen);
      return _bounce(uci, error ?? 'ini.lance.errado');
    }
    final from = state.fen;
    _push();
    if (_playGame(uci) == null) return;
    _scene = _scene.at(_cursor);
    var base = state.copyWith(
      fen: _gameFen,
      lastMove: uci,
      speech: [_say('ini.lance.certo')],
      tone: ScriptTone.good,
      movable: null,
      transition: _transition([uci], fromFen: from),
    );
    if (turn + 1 >= practice.line.length) {
      _publish(_finishTask(base, 'ini.lance.certo'));
      return;
    }
    final reply = step.reply;
    if (reply != null) {
      final epoch = ++_epoch;
      _publish(base.copyWith(machineThinking: true));
      await _delay(machineDelay);
      if (isClosed || epoch != _epoch) return;
      final before = _gameFen;
      if (_playGame(reply) == null) return;
      _scene = _scene.at(_cursor);
      base = state.copyWith(
        fen: _gameFen,
        lastMove: reply,
        machineThinking: false,
        transition: _transition([reply], fromFen: before),
      );
    }
    _publish(base.copyWith(movable: _example.student));
  }

  /// Fim da prática sem adversário: a fala de sucesso [key] e a do exemplo.
  LessonScriptState _finishTask(LessonScriptState base, String key) {
    _guidedMove = null;
    final practice = _example.practice!;
    final last = _exampleIndex == _stageData.examples.length - 1;
    return base.copyWith(
      phase: ScriptPhase.praticaFim,
      speech: [_say(key), if (practice.end != null) _say(practice.end!)],
      marks: const [],
      arrows: const [],
      tone: ScriptTone.good,
      primary: last ? ScriptAction.proximaParte : ScriptAction.continuar,
      secondary: last ? ScriptAction.reverIdeia : null,
      movable: null,
      machineThinking: false,
    );
  }

  Future<void> _practiceMove(Position position, Move move) async {
    final epoch = _epoch;
    final uci = move.uci;
    final from = state.fen;
    // No `mate` sem tabela o lance não é julgado: a partida corre.
    final verdict = _mateByEngine
        ? MoveVerdict.keeps
        : await JudgeMove.judgeWith(
            _judge,
            position,
            move,
            wantsWin: _wantsWin,
          );
    if (isClosed || _leaving || epoch != _epoch) return;
    if (verdict == MoveVerdict.loses) {
      return _refute(position, move, from);
    }
    _push();
    _playGame(uci);
    _scene = _scene.at(_cursor);
    final end = await _markResult(_example.practice!.limit);
    if (isClosed || _leaving || epoch != _epoch) return;
    final arrived = _example.kingOnSquare(GameRules.fromFen(_gameFen)!);
    final base = state.copyWith(
      fen: _gameFen,
      lastMove: uci,
      speech: _mateGoal ? state.speech : [_say('gen.pratica.certo')],
      tone: _mateGoal ? ScriptTone.neutral : ScriptTone.good,
      movable: null,
      transition: _transition([uci], fromFen: from),
    );
    if (arrived || end != null) {
      _publish(_finishPractice(base, arrived ? null : end));
      return;
    }
    _publish(
      base.copyWith(
        speech: state.speech,
        tone: state.tone,
        machineThinking: true,
      ),
    );
    await _machineReply(speech: base.speech, tone: base.tone);
  }

  /// A refutação em andamento ou na tela: o que o "Tentar de novo" desfaz.
  _Refutation? _refutation;

  /// Lance que deixa o objetivo escapar na prática: fica no tabuleiro, o
  /// Viktor diz por que falha e a refutação (2 a 4 lances, da tabela) é
  /// jogada lance a lance. No fim, "Tentar de novo" volta à posição de antes.
  Future<void> _refute(Position position, Move move, String from) async {
    final uci = move.uci;
    final epoch = ++_epoch;
    final saved = _Refutation(
      before: state,
      scene: _scene,
      cursor: _cursor,
      known: _game.keys.toSet(),
    );
    _refutation = saved;
    // A refutação: o adversário responde, o aluno segue pelo melhor e o
    // adversário fecha (a escolha é a do MachineMove, igual nos dois lados).
    final plies = <String>[uci];
    var current = position.playUnchecked(move);
    for (var i = 0; i < 3 && current.board.pawns.isNotEmpty; i++) {
      final reply = await _machineMove(current);
      if (isClosed || epoch != _epoch) return;
      if (reply == null) break;
      plies.add(reply);
      current = current.playUnchecked(Move.parse(reply)!);
    }
    final fens = [from];
    final labels = <String>[];
    var walk = from;
    for (final ply in plies) {
      final played = ScriptMoves.play(walk, ply);
      if (played == null) break;
      labels.add(_numbered(walk, played.san));
      walk = played.fen;
      fens.add(walk);
    }
    // A fala do roteiro cita o lance numerado: vale só no primeiro lance da
    // prática. Em duas partes, `.1` (o que o lance perde) entra com o erro e
    // `.2` (o porquê, com a resposta) entra com a resposta e fica até o fim.
    final custom = _example.practice!.errorKey(from, uci, start: _example.fen);
    final split = custom != null && _texts.has('$custom.1');
    final why = split && _texts.has('$custom.2') ? _say('$custom.2') : null;
    final intro = custom != null
        ? _say(split ? '$custom.1' : custom)
        : labels.length < 2
        ? _say('gen.pratica.errado.$_refuteGoal')
        : _say('gen.pratica.refuta.$_refuteGoal')
              .replaceAll('{lance}', labels[0])
              .replaceAll('{lado}', _say('gen.lado.${_sideOf(fens[1]).name}'))
              .replaceAll('{resposta}', labels[1]);
    _playGame(uci, symbol: '?');
    _scene = _scene.at(_cursor);
    _publish(
      state.copyWith(
        fen: fens[1],
        lastMove: uci,
        speech: [intro],
        tone: ScriptTone.bad,
        movable: null,
        machineThinking: false,
        transition: _transition([uci], fromFen: from),
      ),
    );
    for (var i = 1; i < labels.length; i++) {
      await _delay(refuteDelay);
      if (isClosed || epoch != _epoch) return;
      _playGame(plies[i]);
      _scene = _scene.at(_cursor);
      _publish(
        state.copyWith(
          fen: fens[i + 1],
          lastMove: plies[i],
          speech: i == 1 && why != null ? [why] : state.speech,
          transition: _transition([plies[i]], fromFen: fens[i]),
        ),
      );
    }
    await _delay(refuteDelay);
    if (isClosed || epoch != _epoch) return;
    _publish(
      state.copyWith(
        phase: ScriptPhase.praticaFim,
        speech: [why ?? intro],
        tone: ScriptTone.bad,
        primary: ScriptAction.tentarDeNovo,
        secondary: ScriptAction.verResposta,
        movable: null,
      ),
    );
  }

  /// O lance de [fen] com número e a marca de quem joga: `1.Re3`, `1...Rf7`.
  String _numbered(String fen, String san) {
    final number = fen.split(' ').elementAtOrNull(5) ?? '1';
    final dots = _sideOf(fen) == Side.white ? '.' : '...';
    return '$number$dots${SpokenText.localSan(san, language)}';
  }

  /// "Tentar de novo": tira a refutação da partida e volta à posição de
  /// antes do erro, com a vez do aluno.
  void _retryAfterError() {
    final saved = _refutation;
    if (saved == null || state.phase != ScriptPhase.praticaFim) return;
    _refutation = null;
    _practiceIssue = null;
    _practiceSolution = false;
    _guidedMove = null;
    _epoch++;
    final added = _game.keys.where((id) => !saved.known.contains(id)).toList();
    for (final id in added) {
      final node = _game.remove(id)!;
      (node.parent == null ? _gameTop : _game[node.parent]?.children)?.remove(
        id,
      );
    }
    _cursor = saved.cursor;
    _scene = saved.scene;
    _publish(
      saved.before.copyWith(
        tone: ScriptTone.neutral,
        transition: ScriptTransition(
          id: ++_tick,
          kind: TransitionKind.jump,
          fromFen: state.fen,
        ),
      ),
    );
  }

  /// [end] nulo: o rei do aluno chegou à casa do objetivo `casa` (sucesso).
  LessonScriptState _finishPractice(LessonScriptState base, FreeEnd? end) {
    _guidedMove = null;
    final met = end == null || _meets(end);
    final last = _exampleIndex == _stageData.examples.length - 1;
    return base.copyWith(
      phase: ScriptPhase.praticaFim,
      speech: [
        _say(
          met
              ? 'gen.pratica.sucesso.$_goalName'
              : _example.practice!.ends[end.name] ?? 'gen.fim.${end.name}',
        ),
        if (met && _example.practice!.end != null)
          _say(_example.practice!.end!),
      ],
      tone: met ? ScriptTone.good : ScriptTone.neutral,
      primary: !met
          ? ScriptAction.voltarInicio
          : last
          ? ScriptAction.proximaParte
          : ScriptAction.continuar,
      secondary: met
          ? (last ? ScriptAction.reverIdeia : null)
          : ScriptAction.verResposta,
      marks: const [],
      arrows: const [],
      movable: null,
      machineThinking: false,
    );
  }
}
