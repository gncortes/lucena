import 'package:lucena/data/repositories/coach/coach_repository.dart';
import 'package:lucena/data/repositories/account/account_invite_repository.dart';
import 'package:lucena/data/repositories/training/training_endgame_content.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:lucena/data/services/lesson_content_service.dart';
import 'package:lucena/data/services/lesson_package_service.dart';
import 'package:lucena/data/repositories/training/course_download_repository.dart';
import 'package:lucena/data/repositories/training/course_training_repository.dart'
    as course_training;
import 'package:lucena/data/repositories/training/course_training_repository_local.dart'
    as course_training;
import 'package:lucena/data/repositories/training/course_access_training_repository.dart'
    as course_training;
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:lucena/data/services/secure_storage_service.dart';
import 'package:lucena/domain/use_cases/now.dart';
import 'package:lucena/data/repositories/learning/learning_repository.dart';
import 'package:lucena/data/repositories/learning/learning_content_version.dart';
import 'package:lucena/data/repositories/training/training_learning_bridge.dart';
import 'package:lucena/data/repositories/training/training_school_content.dart';
import 'package:lucena/data/repositories/training/observed_training_repository.dart';
import 'package:lucena/data/repositories/training/school_training_observer.dart';
import 'package:lucena/data/repositories/training/school_training_observation_source.dart';
import 'package:lucena/domain/models/training/training_course_config.dart';
import 'package:lucena/domain/models/training/school_training_resources.dart';
import 'package:lucena/domain/use_cases/training/training_analytics.dart';

import 'training/e2e_training.dart';

import 'dart:async';

import 'fakes/fake_lesson_ad_repositories.dart';
import 'fakes/fake_deep_link_service.dart';
import 'fakes/fake_account_repository.dart';
import 'fakes/fake_sync_repository.dart';
import 'fakes/fake_avatar_repository.dart';
import 'fakes/fake_analytics_repository.dart';
import 'fakes/fake_mail_app_repository.dart';
import 'fakes/fake_photo_repository.dart';
import 'fakes/fake_chesscom_repository.dart';
import 'fakes/fake_lichess_repository.dart';
import 'fakes/fake_push_repository.dart';
import 'fakes/fake_notification_service.dart';

import 'package:lucena/data/services/notification_service.dart';
import 'package:lucena/data/repositories/lesson_ad/course_grants_repository.dart';
import 'package:lucena/data/repositories/push/push_repository.dart';

import 'package:lucena/data/repositories/reminders/reminders_repository.dart';

import 'fakes/fake_remote_flags_repository.dart';

import 'package:lucena/data/repositories/lesson_ad/course_access_repository.dart';
import 'package:lucena/data/repositories/lesson_ad/demo_ad_repository.dart';
import 'package:lucena/data/repositories/purchase/purchase_repository.dart';

import 'package:lucena/data/repositories/activity/activity_repository.dart';
import 'package:lucena/data/repositories/daily/daily_final_repository.dart';
import 'package:lucena/data/repositories/endgames/endgame_progress_repository_notifying.dart';
import 'package:lucena/data/repositories/deep_link/deep_link_repository.dart';

import 'fakes/fake_position_judge.dart';

import 'package:lucena/data/repositories/alerts/alerts_repository.dart';
import 'package:lucena/data/repositories/survey/survey_repository.dart';

import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'package:lucena/config/dependencies.dart';
import 'package:lucena/data/repositories/placement/placement_repository_local.dart';
import 'package:lucena/data/repositories/conclusion/conclusion_repository_local.dart';
import 'package:lucena/data/repositories/journey/journey_repository_asset.dart';
import 'package:lucena/data/repositories/maia/maia_repository_device.dart';
import 'package:lucena/data/repositories/race/race_repository_local.dart';
import 'package:lucena/data/repositories/speedrun/speedrun_repository_local.dart';
import 'package:lucena/data/repositories/opponent/opponent_repository_maia.dart';
import 'package:lucena/data/services/maia_service.dart';
import 'package:lucena/domain/models/game_setup.dart';
import 'package:lucena/domain/models/account.dart';
import 'package:lucena/data/repositories/ongoing_game/ongoing_game_repository_local.dart';
import 'package:dartchess/dartchess.dart';
import 'package:lucena/data/repositories/opponent/opponent_repository.dart';
import 'package:lucena/data/repositories/opponent/opponent_repository_stockfish.dart';
import 'package:lucena/data/repositories/positions/positions_repository_asset.dart';
import 'package:lucena/data/repositories/progress/progress_repository_local.dart';
import 'package:lucena/data/services/stockfish_service.dart';
import 'package:lucena/data/repositories/home/home_layout_repository.dart';
import 'package:lucena/data/repositories/profile/profile_repository_local.dart';
import 'package:lucena/data/repositories/settings/settings_repository_local.dart';
import 'package:lucena/data/repositories/training/training_repository_local.dart';
import 'package:lucena/data/services/asset_service.dart';
import 'package:lucena/data/services/database/app_database.dart';
import 'package:lucena/data/services/preferences_service.dart';
import 'package:lucena/data/repositories/journey/journey_repository.dart';
import 'package:lucena/domain/models/app_language.dart';
import 'package:lucena/domain/models/clock.dart';
import 'package:lucena/domain/models/endgame_lesson.dart';
import 'package:lucena/domain/models/endgame_position.dart';
import 'package:lucena/domain/models/journey.dart';
import 'package:lucena/domain/models/speedrun.dart';
import 'package:lucena/domain/use_cases/marathon.dart';

import 'package:lucena/data/repositories/achievements/achievements_repository_local.dart';
import 'package:lucena/data/repositories/characters/character_repository_asset.dart';
import 'package:lucena/data/repositories/characters/talk_repository.dart';
import 'package:lucena/data/repositories/maia/maia_repository.dart';
import 'package:lucena/data/repositories/onboarding/onboarding_repository.dart';
import 'package:lucena/data/repositories/pace/pace_repository.dart';
import 'package:lucena/data/repositories/school/lesson_repository_asset.dart';
import 'package:lucena/data/repositories/endgames/endgame_lesson_repository_asset.dart';
import 'package:lucena/data/repositories/endgames/visible_endgame_lesson_repository.dart';
import 'package:lucena/data/repositories/school/visible_lesson_repository.dart';
import 'package:lucena/data/repositories/school/lesson_script_repository_asset.dart';
import 'package:lucena/data/repositories/tablebase/kpk_repository.dart';
import 'package:lucena/data/repositories/tablebase/script_table_repository.dart';
import 'package:lucena/data/repositories/endgames/endgame_progress_repository.dart';
import 'package:lucena/data/repositories/endgames/exercise_feedback_repository_asset.dart';
import 'package:lucena/data/repositories/school/school_progress_repository.dart';
import 'package:lucena/data/repositories/school/star_challenge_repository.dart';
import 'package:lucena/data/repositories/rating/rating_repository_local.dart';
import 'package:lucena/data/repositories/deep_analysis/deep_analysis_repository.dart';
import 'package:lucena/data/repositories/review/game_review_repository.dart';
import 'package:lucena/domain/models/move_prediction.dart';
import 'package:lucena/domain/models/onboarding.dart';
import 'package:lucena/domain/use_cases/position_assessment.dart';
import 'package:lucena/data/repositories/analysis/analysis_repository_stockfish.dart';
import 'package:lucena/domain/models/attempt.dart';
import 'package:lucena/domain/models/game_review.dart';

import 'fakes/fake_draw_offer_repository.dart';
import 'fakes/fake_tts_service.dart';
import 'fakes/fake_speech_input_repository.dart';

import 'package:lucena/data/repositories/blind/blind_log_repository.dart';

import 'package:lucena/data/repositories/blind/blind_checkpoint_repository.dart';
import 'package:lucena/data/repositories/voice/voice_repository_local.dart';
import 'package:lucena/data/repositories/course_preview/course_preview_repository_asset.dart';
import 'package:lucena/data/repositories/featured/featured_alerts_repository.dart';
import 'package:lucena/data/repositories/featured/featured_progress_repository.dart';
import 'package:lucena/data/repositories/featured/featured_repository_asset.dart';
import 'package:lucena/data/repositories/wiki/wiki_links_repository_asset.dart';
import 'package:lucena/data/repositories/glossary/glossary_repository_asset.dart';

import 'fakes/fake_evaluation_repository.dart';
import 'fakes/fake_haptics_repository.dart';
import 'fakes/fake_share_repository.dart';
import 'fakes/fake_analysis_repository.dart';
import 'fakes/fake_sound_repository.dart';
import 'fakes/fake_now.dart';
import 'fakes/fake_opponent_repository.dart';

/// A engine da revisão nos cenários: a de mentira, determinística; com
/// [E2EAnalysis.useStockfish], o Stockfish de verdade (para ver a revisão
/// real no emulador).
final e2eAnalysis = E2EAnalysis();

class E2EAnalysis extends FakeAnalysisRepository {
  bool useStockfish = false;
  late final _stockfish = StockfishAnalysisRepository(StockfishService());

  @override
  Future<List<EngineLine>> analyse(
    Position position, {
    required int depth,
    int lines = 1,
    bool urgent = false,
    Duration? time,
    bool preemptible = false,
  }) => useStockfish
      ? _stockfish.analyse(
          position,
          depth: depth,
          lines: lines,
          urgent: urgent,
          time: time,
          preemptible: preemptible,
        )
      : super.analyse(
          position,
          depth: depth,
          lines: lines,
          time: time,
          preemptible: preemptible,
        );
}

/// Grava uma partida terminada no histórico do app aberto e devolve o id.
Future<int> seedAttempt(Attempt attempt) =>
    LocalProgressRepository(_database!).addAttempt(attempt);

/// Grava no histórico do rating os [ratings], um por dia, terminando hoje
/// (no relógio dos cenários): para o gráfico do Histórico ter curva.
Future<void> seedRatingHistory(List<int> ratings) async {
  final database = _database!;
  final today = e2eNow();
  for (final (index, rating) in ratings.indexed) {
    await database
        .into(database.ratingHistory)
        .insert(
          RatingHistoryCompanion.insert(
            at: today.subtract(Duration(days: ratings.length - 1 - index)),
            rating: rating.toDouble(),
            deviation: 80,
            volatility: 0.06,
          ),
        );
  }
}

/// Os sons dos cenários: nada toca; os pedidos ficam guardados para conferir.
final e2eSound = FakeSoundRepository();

/// A vibração dos cenários: nada vibra; os pedidos ficam guardados.
final e2eHaptics = FakeHapticsRepository();

/// O que foi compartilhado (o menu do sistema não abre nos testes).
final e2eShare = FakeShareRepository();
final e2eDeepLinks = FakeDeepLinkService();

/// Sem rede nos testes de ponta a ponta: o Lichess e o Chess.com são falsos.
final e2eLichess = FakeLichessRepository();
final e2eChessCom = FakeChessComRepository();

/// O relógio dos cenários: só anda quando o cenário manda.
final e2eNow = FakeNow(_e2eStart);
final e2eReviews = LocalGameReviewRepository(PreferencesService());

/// Real reminder composition, with an inspectable device boundary in Patrol.
final e2eNotifications = FakeNotificationService();
final e2ePush = FakePushRepository(allowed: true);

final _e2eStart = DateTime.utc(2026, 1, 1, 12);

/// O Maia de verdade, um só para todos os cenários (o modelo fica carregado).
final _maia = MaiaService(
  () => const AssetService().loadBytes(MaiaService.weightsAsset),
);

/// O adversário dos cenários: previsível e controlado pelo cenário (o relógio
/// dele anda o tempo que ele pensa). Com [E2EOpponent.useStockfish] ou
/// [E2EOpponent.useMaia], quem joga é o motor de verdade.
final e2eOpponent = E2EOpponent();

class E2EOpponent implements OpponentRepository {
  final fake = FakeOpponentRepository(now: e2eNow);
  bool useStockfish = false;
  bool useMaia = false;

  /// Quanto o Maia de verdade pensou em cada lance (além da conta do modelo).
  final maiaThinkTimes = <Duration>[];

  late final _stockfish = StockfishOpponentRepository(StockfishService());

  // O Maia de verdade, com o sorteio fixo. Em vez de esperar, o relógio do
  // cenário anda o tempo que ele "pensou".
  late final _realMaia = MaiaOpponentRepository(
    _maia,
    now: e2eNow,
    pace: AssetPaceRepository(const AssetService()),
    random: Random(7),
    wait: (duration) async {
      maiaThinkTimes.add(duration);
      e2eNow.advance(duration);
    },
  );

  @override
  Future<Move?> pickMove(
    Position position, {
    required Duration thinkTime,
    OpponentKind kind = OpponentKind.stockfish,
    int? level,
    List<Position> history = const [],
    TimeControl? time,
  }) {
    final OpponentRepository engine;
    if (kind == OpponentKind.maia && useMaia) {
      engine = _realMaia;
    } else if (kind == OpponentKind.stockfish && useStockfish) {
      engine = _stockfish;
    } else {
      engine = fake;
    }
    return engine.pickMove(
      position,
      thinkTime: thinkTime,
      kind: kind,
      level: level,
      history: history,
      time: time,
    );
  }

  void reset() {
    useStockfish = false;
    useMaia = false;
    maiaThinkTimes.clear();
    fake.release();
    fake.requests.clear();
    fake.thinkTimes.clear();
    fake.kinds.clear();
    fake.levels.clear();
    fake.histories.clear();
    fake.times.clear();
  }
}

// O banco aberto pelo app em execução: fechado antes de abrir o próximo.
AppDatabase? _database;
bool _courseFixturePackages = false;
FakeAccountRepository? _courseFixtureAccount;

/// Composição dos cenários Patrol: relógio controlado e o pseudo-idioma na lista,
/// mas com a gravação de verdade no aparelho (preferências e banco), para os
/// cenários de persistência (reiniciar o app e conferir o dado) valerem.
///
/// Cada chamada fecha o banco da anterior e abre outro, como um app reaberto.
///
/// Com [demo], a pessoa está na demonstração do Pilares: aviso e anúncio
/// (desenhado pelo app, sem SDK) antes das lições, capítulos 2+ trancados;
/// sem ela, o curso está aberto e os outros cenários não veem anúncio.
/// [nativeInitialAccount] permite iniciar como visitante os pacotes locais.
/// [realCourseTraining] usa bancos reais e não aceita cenários pré-preenchidos.
Future<Dependencies> e2eDependencies({
  bool demo = false,
  E2ETrainingScenario? trainingScenario,
  NotificationService? notifications,
  PushRepository? push,
  bool localContentPackages = false,
  bool realCourseTraining = false,
  Account? nativeInitialAccount = FakeAccountRepository.google,
  Now? now,
  PurchaseRepository? purchases,
  bool signedIn = false,
  bool accountInvite = false,
  CourseGrantsRepository? courseGrants,
  CoachRepository? coach,
}) async {
  if (realCourseTraining && trainingScenario != null) {
    throw ArgumentError('Real course training cannot use a seeded scenario');
  }
  final clock = now ?? e2eNow;
  // Reabrir fecha o banco, mas conserva a instalação e a sessão da fixture.
  // Um cenário novo (resetE2EData) começa novamente sem esse contexto.
  final startCourseFixture = localContentPackages || trainingScenario != null;
  final withCoursePackages = startCourseFixture || _courseFixturePackages;
  await _database?.close();
  final database = _database = AppDatabase();
  var source = createLessonContentAssets(
    releaseBuild: kReleaseMode,
    firebase: false,
    localUrl: const String.fromEnvironment('CONTENT_URL'),
  );
  final account = FakeAccountRepository(
    account: startCourseFixture
        ? nativeInitialAccount
        : signedIn
        ? FakeAccountRepository.google
        : _courseFixtureAccount?.current,
  );
  _courseFixturePackages = withCoursePackages;
  _courseFixtureAccount = withCoursePackages ? account : null;
  final localReader = source.reader;
  if (withCoursePackages && localReader is LocalHttpLessonContentReader) {
    // Native local evidence exercises the production manifest/cache contract.
    // This synthetic release exists only on the loopback fixture server.
    source = LessonContentAssets(
      reader: PublishedLessonContentReader(
        release: 't85-local-fixture',
        currentUser: () => account.current?.uid,
        cache: DeviceSecureStorageService(),
        download: (object) async {
          final response = await http
              .get(localReader.base.resolve('/$object'))
              .timeout(const Duration(seconds: 15));
          if (response.statusCode == 404) return null;
          if (response.statusCode != 200) {
            throw const LessonContentUnavailable();
          }
          return response.bodyBytes;
        },
      ),
    );
  }
  final packages = withCoursePackages && source.reader != null
      ? LessonPackageService(
          source: source.reader!,
          directory: getApplicationSupportDirectory,
          identity: () => account.current?.uid,
        )
      : null;
  final content = packages == null
      ? source
      : LessonContentAssets(reader: packages);
  final positions = AssetPositionsRepository(const AssetService());
  final lessons = AssetLessonRepository(content);
  final progress = LocalProgressRepository(database);
  final activity = LocalActivityRepository(
    PreferencesService(),
    progress,
    clock,
  );
  final flags = FakeRemoteFlagsRepository();
  final trainingSchool = TrainingSchoolContent(lessons, includeAll: true);
  late final TrainingAnalytics trainingAnalytics;
  schoolContent() async => schoolTrainingResources(
    await trainingSchool.course(),
    await trainingSchool.texts('pt'),
  );
  final CourseAccessRepository courseAccess = purchases != null
      ? PurchaseCourseAccessRepository(purchases)
      : demo
      ? FakeCourseAccessRepository()
      : const FullCourseAccessRepository();
  final course_training.TrainingRepository courseTrainingRaw =
      realCourseTraining
      ? course_training.TrainingRepositoryLocal(
          PreferencesService(),
          content,
          installSeed: await Dependencies.trainingInstallSeed(),
          onSaved: (before, after) => trainingAnalytics.onSaved(before, after),
          configs: {
            for (final config in TrainingCourseConfig.all)
              config.course: config,
          },
          contentSources: {
            TrainingCourseConfig.escola.indexSource: schoolContent,
          },
        )
      : E2ETrainingRepository(
          PreferencesService(),
          content,
          onSaved: (before, after) => trainingAnalytics.onSaved(before, after),
          schoolContent: schoolContent,
        );
  trainingAnalytics = TrainingAnalytics(
    now: clock,
    log: e2eAnalytics.log,
    read: courseTrainingRaw.load,
    write: courseTrainingRaw.update,
  );
  final stars = LocalStarChallengeRepository(PreferencesService());
  final speedruns = LocalSpeedrunRepository(database);
  final journey = E2EJourneyRepository(
    AssetJourneyRepository(const AssetService(), positions),
  );
  final courseTraining = ObservedTrainingRepository(
    course_training.CourseAccessTrainingRepository(
      courseTrainingRaw,
      courseAccess,
    ),
    observers: {
      TrainingCourseConfig.escola.course: SchoolTrainingObserver(
        now: clock,
        source: SchoolTrainingObservationSource(
          now: clock,
          stars: stars,
          progress: progress,
          speedruns: speedruns,
          journey: journey,
        ),
        analytics: trainingAnalytics,
      ).call,
    },
  );
  if (trainingScenario != null && courseTrainingRaw is E2ETrainingRepository) {
    if (packages != null) {
      // A seeded native scenario starts with installed course metadata. Fresh
      // emulators must download it through the same verified package service
      // before the repository can construct the requested fixture state.
      await CourseDownloadRepository(packages).prepare(
        trainingScenario.name.startsWith('school')
            ? TrainingCourseConfig.escola
            : TrainingCourseConfig.pilares,
      );
    }
    await courseTrainingRaw.seed(
      trainingScenario,
      e2eNow,
      access: courseAccess.access,
    );
  }
  return Dependencies(
    now: clock,
    // Como no app de verdade (`main.dart`): a versão instalada aparece nas
    // Configurações e no Sobre (PropV1ConfigB, PropV1LegalSobre).
    version: await Dependencies.installedVersion(),
    remoteFlagsRepository: flags,
    courseAccessRepository: courseAccess,
    purchaseRepository: purchases ?? const NoPurchaseRepository(),
    demoAdRepository: demo
        ? LocalDemoAdRepository(PreferencesService())
        : const NoDemoAdRepository(),
    settingsRepository: LocalSettingsRepository(PreferencesService()),
    profileRepository: LocalProfileRepository(database),
    hapticsRepository: e2eHaptics,
    shareRepository: e2eShare,
    deepLinkRepository: ServiceDeepLinkRepository(e2eDeepLinks),
    accountRepository: account,
    // Os cenários não esperam o convite da conta; o print do Progresso
    // (PropV2UxProgresso) o mostra pendente, como para o visitante novo.
    accountInviteRepository: accountInvite
        ? LocalAccountInviteRepository(PreferencesService())
        : const NoAccountInviteRepository(),
    syncRepository: FakeSyncRepository(),
    avatarRepository: FakeAvatarRepository(),
    photoRepository: FakePhotoRepository(),
    mailAppRepository: FakeMailAppRepository(),
    // Patrol nunca manda nada (E1.03 §10).
    analyticsRepository: e2eAnalytics,
    lichessRepository: e2eLichess,
    chessComRepository: e2eChessCom,
    pushRepository: push ?? e2ePush,
    // O acesso aos cursos que o cenário do presente controla (H-R5-63).
    courseGrantsRepository: courseGrants ?? const NoCourseGrantsRepository(),
    // O Treinador de partidas (T87): o cenário passa o fake.
    coachRepository: coach ?? const NoCoachRepository(),
    remindersRepository: LocalRemindersRepository(
      notifications ?? e2eNotifications,
      progress: LocalEndgameProgressRepository(PreferencesService()),
      lessons: VisibleEndgameLessonRepository(
        AssetEndgameLessonRepository(content, school: lessons),
      ),
    ),
    alertsRepository: LocalAlertsRepository(PreferencesService()),
    placementRepository: LocalPlacementRepository(
      const AssetService(),
      PreferencesService(),
    ),
    soundRepository: e2eSound,
    analysisRepository: e2eAnalysis,
    gameReviewRepository: e2eReviews,
    deepAnalysisRepository: EngineDeepAnalysisRepository(
      analysis: e2eAnalysis,
      reviews: e2eReviews,
      now: e2eNow,
    ),
    ongoingGameRepository: LocalOngoingGameRepository(PreferencesService()),
    conclusionRepository: LocalConclusionRepository(PreferencesService()),
    // O catálogo de verdade: os cenários abrem posições conhecidas dele.
    positionsRepository: positions,
    trainingRepository: LocalTrainingRepository(PreferencesService()),
    courseTrainingRepository: courseTraining,
    courseDownloads: CourseDownloadRepository(
      packages,
      openingProfile: () async =>
          (await courseTraining.load(TrainingCourseConfig.pilares.course))
              .openingProfile,
    ),
    trainingAnalytics: trainingAnalytics,
    learningRepository: LearningRepository(
      PreferencesService(),
      clock,
      currentUid: () => null,
      versionOf: LearningContentVersion(content).call,
      onUnitCompleted: TrainingLearningBridge(
        courseTraining,
        courses: TrainingCourseConfig.all,
      ).call,
    ),
    opponentRepository: e2eOpponent,
    // O modelo de verdade: a tela de depuração mostra o que ele responde.
    maiaRepository: e2eMaia,
    progressRepository: progress,
    // A Jornada e os speedruns de verdade.
    journeyRepository: journey,
    speedrunRepository: speedruns,
    // Sem a oferta de aquecimento: os cenários seguem direto para a partida.
    raceRepository: LocalRaceRepository(
      const AssetService(),
      PreferencesService(),
      clock,
      offersWarmUpByDefault: false,
    ),
    ratingRepository: LocalRatingRepository(
      database,
      maia: e2eMaia,
      profile: LocalProfileRepository(database),
      now: clock,
    ),
    achievementsRepository: LocalAchievementsRepository(
      const AssetService(),
      database,
    ),
    // Os personagens e as falas de verdade.
    characterRepository: AssetCharacterRepository(const AssetService()),
    evaluationRepository: e2eEvaluation,
    talkRepository: LocalTalkRepository(PreferencesService()),
    onboardingRepository: LocalOnboardingRepository(PreferencesService()),
    homeLayoutRepository: LocalHomeLayoutRepository(PreferencesService()),
    paceRepository: AssetPaceRepository(const AssetService()),
    // As aulas de verdade.
    lessonRepository: VisibleLessonRepository(lessons),
    trainingSchoolContent: trainingSchool,
    schoolProgressRepository: ActiveSchoolProgressRepository(
      LocalSchoolProgressRepository(PreferencesService()),
      activity,
    ),
    starChallengeRepository: stars,
    // Só as aulas liberadas, como no app (VisibleLessons).
    trainingEndgameContent: showsDevTools
        ? TrainingEndgameContent.fromConfigs(
            content,
            school: lessons,
            configs: activeTrainingCourses,
          )
        : null,
    endgameLessonRepository: VisibleEndgameLessonRepository(
      AssetEndgameLessonRepository(content, school: lessons),
    ),
    lessonScriptRepository: AssetLessonScriptRepository(content),
    kpkRepository: AssetKpkRepository(const AssetService()),
    scriptTableRepository: AssetScriptTableRepository(const AssetService()),
    engineJudge: FakePositionJudge(),
    endgameProgressRepository: NotifyingEndgameProgressRepository(
      LocalEndgameProgressRepository(PreferencesService()),
      () => unawaited(activity.markToday()),
    ),
    // As explicações de erro de verdade (o painel da lição V2).
    exerciseFeedbackRepository: AssetExerciseFeedbackRepository(content),
    drawOfferRepository: e2eDraws,
    // As preferências de verdade; o sintetizador, sem som.
    voiceRepository: LocalVoiceRepository(
      PreferencesService(),
      const AssetService(),
      e2eTts,
    ),
    speechInputRepository: e2eSpeechInput,
    // Real: a partida às cegas guardada tem de sobreviver ao restart().
    blindCheckpointRepository: LocalBlindCheckpointRepository(
      PreferencesService(),
    ),
    // Real: o rascunho e a resposta têm de sobreviver ao restart() do cenário.
    surveyRepository: LocalSurveyRepository(PreferencesService(), clock),
    blindLogRepository: LocalBlindLogRepository(PreferencesService()),
    wikiLinksRepository: AssetWikiLinksRepository(content),
    glossaryRepository: AssetGlossaryRepository(const AssetService()),
    featuredRepository: AssetFeaturedRepository(const AssetService()),
    coursePreviewRepository: AssetCoursePreviewRepository(content),
    featuredProgressRepository: ActiveFeaturedProgressRepository(
      LocalFeaturedProgressRepository(PreferencesService()),
      activity,
    ),
    featuredAlertsRepository: LocalFeaturedAlertsRepository(
      PreferencesService(),
    ),
    activityRepository: activity,
    dailyFinalRepository: LocalDailyFinalRepository(
      const AssetService(),
      positions,
      PreferencesService(),
    ),
    languages: AppLanguage.values,
  );
}

/// O microfone dos cenários: o cenário diz o que foi "ouvido".
final e2eSpeechInput = FakeSpeechInputRepository();

/// A voz dos cenários: vozes prontas e as falas guardadas.
final e2eTts = FakeTtsService();

/// A resposta da máquina às propostas de empate, combinada pelo cenário.
final e2eDraws = FakeDrawOfferRepository();

/// A avaliação da posição para os personagens, combinada pelo cenário.
final e2eEvaluation = FakeEvaluationRepository();

/// O Maia do rating: a chance de cada partida é a combinada pelo cenário
/// (meio a meio), sem esperar o modelo. As outras previsões são as do modelo.
final e2eMaia = E2EMaia();

class E2EMaia implements MaiaRepository {
  final _real = DeviceMaiaRepository(_maia);

  /// A chance de quem joga ganhar, empatar e perder, em toda partida.
  MovePrediction match = _even;

  static const _even = MovePrediction(
    moves: {},
    win: 0.5,
    draw: 0,
    loss: 0.5,
    elapsed: Duration.zero,
  );

  @override
  Future<MovePrediction> predict(Position position, {required int level}) =>
      _real.predict(position, level: level);

  @override
  Future<MovePrediction> predictMatch(
    Position position, {
    required int selfElo,
    required int oppoElo,
  }) async => match;

  void reset() => match = _even;
}

/// Apaga o que os cenários anteriores gravaram: cada cenário começa do zero.
Future<void> resetE2EData() async {
  _courseFixturePackages = false;
  _courseFixtureAccount = null;
  e2eNow.value = _e2eStart;
  e2eNotifications
    ..allowed = true
    ..permissionResult = null
    ..permissionRequests = 0
    ..shown.clear()
    ..scheduled.clear();
  e2ePush
    ..initial = null
    ..allowed = true
    ..granted = false
    ..available = true
    ..followed.clear()
    ..settingsOpened = 0
    ..permissionRequests = 0
    ..shown.clear();
  e2eOpponent.reset();
  e2eMaia.reset();
  e2eSound.played.clear();
  e2eHaptics.events.clear();
  e2eTts.reset();
  e2eSpeechInput
    ..permitted = true
    ..grants = true;
  e2eAnalysis
    ..useStockfish = false
    ..requests.clear()
    ..answer.clear();
  e2eDraws
    ..accept = false
    ..offers = 0;
  e2eEvaluation
    ..next.clear()
    ..requests.clear()
    ..fallback = const Evaluation(centipawns: 0);
  await PreferencesService().clear();
  // O tour da primeira abertura só aparece nos cenários dele.
  await LocalOnboardingRepository(PreferencesService())
      .save(const Onboarding(done: true));
  // O aviso de "dá para escolher os caminhos" só nos cenários dele.
  await LocalHomeLayoutRepository(PreferencesService()).markNoticeSeen();
  await _database?.close();
  _database = null;
  final database = AppDatabase();
  await database.deleteEverything();
  await database.close();
}

/// Grava o progresso das aulas de finais como se o aluno já o tivesse feito.
/// O próximo `AppRobot.restart` abre o app com ele.
Future<void> seedEndgameProgress(EndgameProgress progress) =>
    LocalEndgameProgressRepository(PreferencesService()).save(progress);

/// A Jornada de verdade e, antes dos speedruns de verdade, dois curtos de
/// mate em um lance: os cenários percorrem um speedrun inteiro em segundos.
class E2EJourneyRepository implements JourneyRepository {
  E2EJourneyRepository(this._real);

  final JourneyRepository _real;

  static const mateInOne = EndgamePosition(
    id: 'e2e.queen.0001',
    category: 'basic',
    subcategory: 'queen',
    fen: '3k4/8/3K4/8/8/8/8/7Q w - - 0 1',
    goal: PositionGoal.win,
  );

  /// O lance que dá o mate em [mateInOne].
  static const mate = ('h1', 'h8');

  static const time = TimeControl(
    initial: Duration(minutes: 3),
    increment: Duration(seconds: 2),
  );

  @override
  Future<List<Rung>> ladder() => _real.ladder();

  @override
  Future<List<Speedrun>> speedruns() async {
    final ladder = await _real.ladder();
    final maia1000 = ladder.first.opponent;
    // Três adversários da escada: o primeiro, o segundo e o Stockfish.
    final opponents = [ladder[0], ladder[1], ladder.last];
    final ending = Speedrun(
      id: 'e2e.ending',
      kind: SpeedrunKind.ending,
      positionId: mateInOne.id,
      // Mate de dama, como os de verdade: na lista de iniciante (sem a
      // categoria, o Stockfish na última etapa o mandaria para a avançada).
      category: SpeedrunCategory.beginner,
      time: time,
      stages: [
        for (final rung in opponents)
          Challenge(
            id: 'e2e.ending/${rung.id}',
            position: mateInOne,
            opponent: rung.opponent,
            time: time,
          ),
      ],
    );
    return [
      Speedrun(
        id: 'e2e.rung',
        kind: SpeedrunKind.rung,
        rungId: ladder.first.id,
        time: time,
        stages: [
          for (var index = 0; index < 2; index++)
            Challenge(
              id: 'e2e.rung/$index',
              position: mateInOne,
              opponent: maia1000,
              time: time,
            ),
        ],
      ),
      ending,
      // A Maratona do mesmo final: três etapas, uma emendando na outra.
      Marathon.of(ending),
      // A campanha inteira e os exercícios, em três e duas etapas.
      Speedrun(
        id: 'e2e.full',
        kind: SpeedrunKind.full,
        time: time,
        stages: [
          for (final rung in opponents)
            Challenge(
              id: 'e2e.full/${rung.id}',
              position: mateInOne,
              opponent: rung.opponent,
              time: time,
            ),
        ],
      ),
      Speedrun(
        id: 'e2e.exercises',
        kind: SpeedrunKind.exercises,
        time: time,
        stages: [
          for (var index = 0; index < 2; index++)
            Challenge(
              id: 'e2e.exercises/$index',
              position: mateInOne,
              opponent: ladder[index].opponent,
              time: time,
            ),
        ],
      ),
      ...await _real.speedruns(),
    ];
  }
}

/// Troca o banco do aparelho por um da versão 3 do app (antes da Jornada),
/// com as partidas [rows] na tabela antiga `attempts`: cada uma é
/// `(posição, cumprida, adversário)`. O próximo `AppRobot.restart` abre o app
/// novo sobre ele, como numa atualização.
Future<void> installVersion3Database(List<(String, bool, String)> rows) async {
  await _database?.close();
  _database = null;
  final executor = driftDatabase(name: 'lucena');
  await executor.ensureOpen(_Version3(rows));
  await executor.close();
}

class _Version3 extends QueryExecutorUser {
  _Version3(this.rows);

  final List<(String, bool, String)> rows;

  @override
  int get schemaVersion => 3;

  @override
  Future<void> beforeOpen(
    QueryExecutor executor,
    OpeningDetails details,
  ) async {
    // O executor recebido aqui também precisa ser aberto antes de usar.
    await executor.ensureOpen(this);
    for (final table in [
      'games',
      'speedrun_attempts',
      'rating_history',
      'unlocked_achievements',
      'attempts',
      'profiles',
    ]) {
      await executor.runCustom('DROP TABLE IF EXISTS $table');
    }
    // O perfil da versão 3 (sem objetivo, contas, avatar nem foto): as
    // migrações seguintes acrescentam as colunas, como no aparelho de verdade.
    await executor.runCustom(
      'CREATE TABLE profiles (id INTEGER NOT NULL, nickname TEXT NOT NULL, '
      'rating INTEGER NOT NULL, PRIMARY KEY (id))',
    );
    await executor.runCustom(
      'CREATE TABLE attempts (id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, '
      'position_id TEXT NOT NULL, played_at INTEGER NOT NULL, '
      'outcome TEXT NOT NULL, '
      'fulfilled INTEGER NOT NULL CHECK (fulfilled IN (0, 1)), '
      'opponent TEXT NOT NULL, opponent_level INTEGER NULL)',
    );
    for (final (position, fulfilled, opponent) in rows) {
      await executor.runCustom(
        'INSERT INTO attempts (position_id, played_at, outcome, fulfilled, '
        'opponent) VALUES (?, ?, ?, ?, ?)',
        [
          position,
          _e2eStart.millisecondsSinceEpoch ~/ 1000,
          fulfilled ? 'win' : 'loss',
          fulfilled ? 1 : 0,
          opponent,
        ],
      );
    }
  }
}

/// O Analytics dos cenários Patrol: só anota, para a varredura de dado pessoal.
final e2eAnalytics = FakeAnalyticsRepository();
