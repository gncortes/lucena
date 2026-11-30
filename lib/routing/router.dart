import '../data/repositories/lesson_voice/lesson_voice_housekeeping.dart';
import '../data/repositories/lesson_voice/lesson_voice_repository.dart';
import '../data/services/voice_audio_service.dart';
import 'training_lesson_scope.dart';
import 'abre_do_cartao.dart';
import '../domain/models/load_failure.dart';
import '../data/repositories/diagnostics/failure_report_repository.dart';
import '../ui/core/widgets/load_error.dart';
import '../domain/models/learning_analysis.dart';
import '../data/repositories/analysis/learning_analysis_repository.dart';
import '../ui/learning_analysis/view_models/learning_analysis_cubit.dart';
import '../ui/learning_analysis/widgets/learning_analysis_screen.dart';
import '../data/repositories/training/course_training_repository.dart'
    as course_training;
import '../domain/models/training/training_course_config.dart';
import '../domain/models/training/training_content.dart';
import 'frentes/frentes_routes.dart';
import 'route_names.dart';
import 'training_launch.dart';
import 'training_goal_return.dart';
import '../data/repositories/training/training_school_content.dart';
import '../ui/home/view_models/training_lesson_preview.dart';
import '../data/repositories/survey/survey_repository.dart';
import '../data/repositories/glossary/glossary_repository.dart';
import '../ui/glossary/view_models/glossary_cubit.dart';
import '../ui/glossary/widgets/glossary_screen.dart';
import '../ui/glossary/widgets/glossary_text.dart';
import '../domain/models/glossary_term.dart';
import '../domain/models/survey.dart';
import '../ui/lesson_finished/view_models/lesson_finished_cubit.dart';
import '../ui/lesson_finished/widgets/lesson_finished_screen.dart';
import '../ui/survey/view_models/survey_cubit.dart';
import '../ui/survey/widgets/survey_screen.dart';
import '../data/repositories/feedback/feedback_draft_repository.dart';
import '../data/repositories/feedback/feedback_repository.dart';
import '../data/repositories/review/review_repository.dart';
import '../ui/feedback/view_models/feedback_cubit.dart';
import '../ui/feedback/widgets/feedback_screen.dart';
import '../ui/review/widgets/review_prompt.dart';

import 'package:animations/animations.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/material.dart';

import '../ui/board_controls/view_models/board_controls_cubit.dart';
import '../ui/board_controls/widgets/board_controls_screen.dart';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../data/repositories/alerts/alerts_repository.dart';
import '../data/repositories/featured/featured_alerts_repository.dart';
import '../data/repositories/featured/featured_progress_repository.dart';
import '../data/repositories/featured/featured_repository.dart';
import '../data/repositories/push/push_repository.dart';
import '../ui/featured/view_models/featured_catalog_cubit.dart';
import '../ui/featured/view_models/featured_alert_cubit.dart';
import '../ui/featured/view_models/featured_endgame_cubit.dart';
import '../ui/featured/view_models/featured_tournament_cubit.dart';
import '../ui/featured/widgets/featured_endgame_screen.dart';
import '../ui/featured/widgets/featured_list_screen.dart';
import '../ui/featured/widgets/featured_tournament_screen.dart';
import '../data/repositories/conclusion/conclusion_repository.dart';
import '../data/repositories/chesscom/chesscom_repository.dart';
import '../data/repositories/lichess/lichess_repository.dart';
import '../data/repositories/purchase/opening_offer_repository.dart';
import '../data/repositories/purchase/purchase_repository.dart';
import '../data/repositories/blind/blind_log_repository.dart';
import '../data/repositories/blind/blind_checkpoint_repository.dart';
import '../data/repositories/blind/speech_input_repository.dart';
import '../ui/conclusion/view_models/conclusion_cubit.dart';
import '../ui/conclusion/widgets/conclusion_screen.dart';
import '../ui/core/analytics/analytics_context.dart';
import '../data/repositories/campaign/linked_lesson_catalog.dart';
import '../domain/models/linked_lesson.dart';
import '../domain/models/campaign.dart';
import '../domain/models/app_links.dart';
import 'linked_lesson_redirect.dart';
import '../domain/models/app_version.dart';
import '../ui/blind/view_models/blind_game_cubit.dart';
import '../ui/blind/widgets/blind_game_screen.dart';
import '../ui/core/l10n/l10n.dart';
import '../data/repositories/voice/voice_repository.dart';
import '../data/repositories/haptics/haptics_repository.dart';
import '../data/repositories/ongoing_game/ongoing_game_repository.dart';
import '../data/repositories/settings/settings_repository.dart';
import '../data/repositories/sync/sync_repository.dart';
import '../config/ambiente.dart';
import '../config/dependencies.dart';
import 'review_destinations.dart';
import '../domain/models/clock.dart';
import '../domain/use_cases/course_availability.dart';
import '../domain/use_cases/game_rules.dart';
import '../domain/use_cases/now.dart';
import '../ui/board_settings/widgets/board_appearance_screen.dart';
import '../ui/board_settings/widgets/board_behavior_screen.dart';
import '../ui/board_settings/widgets/clock_settings_screen.dart';
import '../ui/voice/widgets/voice_settings_screen.dart';
import '../data/repositories/home/home_layout_repository.dart';
import '../data/repositories/journey/journey_repository.dart';
import '../data/repositories/maia/maia_repository.dart';
import '../data/repositories/speedrun/speedrun_repository.dart';
import '../data/repositories/opponent/opponent_repository.dart';
import '../data/repositories/placement/placement_repository.dart';
import '../data/repositories/profile/profile_repository.dart';
import '../data/repositories/positions/positions_repository.dart';
import '../data/repositories/progress/progress_repository.dart';
import '../data/repositories/training/training_repository.dart';
import '../domain/models/endgame_position.dart';
import '../domain/models/game_mode.dart';
import '../domain/models/challenge_link.dart';
import '../domain/models/game_setup.dart';
import '../domain/models/maia_level.dart';
import '../ui/challenge/view_models/challenge_link_cubit.dart';
import '../ui/challenge/widgets/challenge_link_screen.dart';
import '../ui/challenge/widgets/invalid_link_screen.dart';
import '../ui/catalog/view_models/catalog_cubit.dart';
import '../ui/catalog/widgets/catalog_screen.dart';
import '../ui/catalog/widgets/category_screen.dart';
import '../ui/next_steps/widgets/next_steps_screen.dart';
import '../ui/custom_position/view_models/custom_position_cubit.dart';
import '../ui/custom_position/widgets/custom_position_screen.dart';
import '../ui/game_setup/view_models/game_setup_cubit.dart';
import '../ui/game_setup/widgets/game_setup_screen.dart';
import '../ui/free_board/view_models/free_board_cubit.dart';
import '../ui/free_board/view_models/link_lesson_cubit.dart';
import '../ui/campaign/widgets/linked_lesson_gate.dart';
import '../ui/free_board/view_models/talk_cubit.dart';
import '../ui/free_board/widgets/free_board_screen.dart';
import '../data/repositories/activity/activity_repository.dart';
import '../ui/streak/view_models/streak_cubit.dart';
import '../data/repositories/daily/daily_final_repository.dart';
import '../ui/daily/view_models/daily_game_cubit.dart';
import '../ui/daily/view_models/daily_start_cubit.dart';
import '../ui/daily/widgets/daily_start_screen.dart';
import '../ui/streak/widgets/streak_screen.dart';
import '../data/repositories/achievements/achievements_repository.dart';
import '../data/repositories/characters/character_repository.dart';
import '../domain/models/character.dart';
import '../data/repositories/characters/talk_repository.dart';
import '../data/repositories/evaluation/evaluation_repository.dart';
import '../data/repositories/rating/rating_repository.dart';
import '../data/repositories/pace/pace_repository.dart';
import '../data/repositories/draw/draw_offer_repository.dart';
import '../ui/all_modes/widgets/all_modes_screen.dart';
import '../ui/home/view_models/home_cubit.dart';
import '../ui/home_layout/view_models/home_layout_cubit.dart';
import '../ui/home_layout/widgets/home_layout_screen.dart';
import '../ui/home/widgets/home_screen.dart';
import '../ui/achievements/view_models/achievement_facts_loader.dart';
import '../ui/achievements/view_models/achievements_cubit.dart';
import '../ui/achievements/widgets/achievements_screen.dart';
import '../data/repositories/endgames/endgame_lesson_repository.dart';
import '../data/repositories/endgames/endgame_progress_repository.dart';
import '../data/repositories/endgames/exercise_feedback_repository.dart';
import '../data/repositories/school/lesson_repository.dart';
import '../data/repositories/lesson_video/lesson_video_repository.dart';
import '../data/repositories/lesson_video/video_interruptions_repository.dart';
import '../data/repositories/school/lesson_script_repository.dart';
import '../data/repositories/school/lesson_script_repository_asset.dart';
import '../data/repositories/school/lesson_source.dart';
import '../data/repositories/learning/learning_repository.dart';
import '../data/repositories/analytics/analytics_repository.dart';
import '../data/repositories/campaign/campaign_repository.dart';
import '../data/repositories/learning/learning_lesson_source.dart';
import '../data/repositories/tablebase/kpk_repository.dart';
import '../data/repositories/tablebase/script_table_repository.dart';
import '../domain/use_cases/position_judge.dart';
import '../ui/endgames/view_models/endgame_lesson_cubit.dart';
import '../ui/endgames/view_models/endgames_cubit.dart';
import '../ui/endgames/view_models/exercise_cubit.dart';
import '../ui/endgames/widgets/endgame_info_screen.dart';
import '../ui/endgames/widgets/endgame_lesson_screen.dart';
import '../ui/endgames/widgets/endgames_screen.dart';
import '../ui/endgames/widgets/exercise_screen.dart';
import '../ui/endgames/widgets/exercises_done_screen.dart';
import '../ui/endgames/widgets/exercises_intro_screen.dart';
import '../data/repositories/school/school_progress_repository.dart';
import '../data/repositories/school/star_challenge_repository.dart';
import '../domain/models/star_challenge.dart';
import '../ui/school/view_models/star_challenge_cubit.dart';
import '../domain/use_cases/visible_lessons.dart';
import '../ui/school/widgets/star_challenge_screen.dart';
import '../ui/school/widgets/star_challenges_screen.dart';
import '../ui/school/view_models/school_cubit.dart';
import '../ui/lesson_script/view_models/lesson_script_cubit.dart';
import '../ui/lesson_script/widgets/lesson_script_screen.dart';
import '../ui/lesson_video/view_models/lesson_video_cubit.dart';
import '../ui/lesson_video/widgets/lesson_video_screen.dart';
import '../ui/school/widgets/school_screen.dart';
import '../ui/placement/view_models/placement_cubit.dart';
import '../ui/placement/widgets/placement_screen.dart';
import '../ui/challenge/view_models/link_setup_cubit.dart';
import '../ui/challenge/widgets/link_setup_screen.dart';
import '../ui/account/widgets/account_consent_screen.dart';
import '../ui/account/widgets/account_data_screen.dart';
import '../ui/account/widgets/account_email_screen.dart';
import '../ui/account/widgets/account_restored_screen.dart';
import '../ui/account/widgets/account_screen.dart';
import '../ui/goal/view_models/goal_cubit.dart';
import '../ui/goal/widgets/goal_screen.dart';
import '../ui/level/view_models/level_cubit.dart';
import '../ui/level/widgets/level_chess_screen.dart';
import '../ui/level/widgets/level_lichess_screen.dart';
import '../ui/level/widgets/level_rating_screen.dart';
import '../ui/level/widgets/level_screen.dart';
import '../ui/tour/view_models/tour_cubit.dart';
import '../ui/tour/widgets/tour_screen.dart';
import '../data/repositories/onboarding/onboarding_repository.dart';
import '../data/repositories/analysis/analysis_repository.dart';
import '../data/repositories/review/game_review_repository.dart';
import '../ui/journey/view_models/journey_cubit.dart';
import '../ui/journey/widgets/challenge_screen.dart';
import '../ui/journey/widgets/journey_screen.dart';
import '../ui/journey/widgets/rung_screen.dart';
import '../data/repositories/race/race_repository.dart';
import '../ui/race/view_models/race_cubit.dart';
import '../ui/race/view_models/race_performance_cubit.dart';
import '../ui/race/view_models/race_warm_up_cubit.dart';
import '../ui/race/widgets/race_performance_screen.dart';
import '../ui/race/widgets/race_screen.dart';
import '../ui/race/widgets/race_warm_up_screen.dart';
import '../ui/speedrun/view_models/speedrun_cubit.dart';
import '../ui/speedrun/view_models/speedrun_history_cubit.dart';
import '../ui/speedrun/widgets/speedrun_attempt_screen.dart';
import '../ui/speedrun/widgets/speedrun_list_screen.dart';
import '../ui/speedrun/widgets/speedrun_history_screen.dart';
import '../ui/speedrun/widgets/speedrun_screen.dart';
import '../ui/maia_debug/view_models/maia_debug_cubit.dart';
import '../ui/maia_debug/widgets/maia_debug_screen.dart';
import '../ui/profile/view_models/profile_cubit.dart';
import '../ui/profile/widgets/profile_screen.dart';
import '../ui/settings/widgets/language_screen.dart';
import '../ui/alerts/widgets/alerts_screen.dart';
import '../ui/region/widgets/country_screen.dart';
import '../ui/settings/widgets/about_screen.dart';
import '../ui/settings/widgets/settings_screen.dart';
import '../ui/settings/widgets/settings_tiles.dart';
import '../ui/settings/widgets/theme_screen.dart';
import '../ui/core/theme/app_motion.dart';
import '../ui/core/motion/tabuleiro_hero.dart';
import '../ui/core/motion/transicao_eixo_x.dart';
import '../ui/core/widgets/reload_on_return.dart';
import '../ui/core/sound/game_haptics.dart';
import '../ui/core/sound/game_sounds.dart';
import '../data/repositories/week/week_repository.dart';
import '../ui/week/view_models/week_cubit.dart';
import '../ui/week/widgets/week_screen.dart';
import '../ui/update/widgets/update_recommended_screen.dart';
import '../ui/update/widgets/update_required_screen.dart';
import 'routes.dart';
import 'training_routes.dart';
import '../ui/blind/widgets/blind_entry_screen.dart';
import '../data/repositories/account/account_repository.dart';
import '../data/repositories/device/device_settings_repository.dart';
import '../data/repositories/sync/sync_scheduler.dart';
import '../data/repositories/lesson_ad/course_access_repository.dart';
import '../domain/models/course_access.dart';
import 'locked_chapter_redirect.dart';
import '../ui/privacy/view_models/privacy_cubit.dart';
import '../ui/privacy/widgets/privacy_screen.dart';
import '../domain/use_cases/game_intro.dart';

/// [initialLocation] é a tela em que o app abre; as telas de baixo dela na
/// árvore de rotas entram junto, para o botão de voltar funcionar.
/// A rota da lição roteirizada que abre no lugar de [part] da aula [id]: nula
/// se [part] é uma parte visível (a aula só mostra partes com roteiro, ver
/// `VisibleLessons`); senão (retomada salva de um capítulo que não aparece
/// mais, ou nenhuma parte), o início da primeira parte visível. Nula também
/// se a aula não tem parte visível.
Future<String?> resolveScriptPart(
  EndgameLessonRepository lessons,
  String id,
  String? part, {
  Uri? retryLocation,
}) async {
  try {
    final visible = (await lessons.trail()).lesson(id)?.lesson.parts;
    if (visible == null || visible.isEmpty) return null;
    if (part != null && visible.any((each) => each.id == part)) return null;
    return Routes.endgameLessonScript(id, part: visible.first.id);
  } on Object catch (error, stack) {
    reportHandledError(error, stack);
    if (retryLocation == null) rethrow;
    return Routes.loadFailed(retryLocation, LoadFailure.of(error));
  }
}

/// Com [updateRequired] verdadeiro, toda rota vai para a atualização
/// obrigatória (E1.32); [refresh] avisa quando ele muda. A Política de
/// privacidade abre no navegador, fora das rotas: continua alcançável.
CourseAccess _courseAccess(BuildContext context) {
  try {
    return context.read<CourseAccessRepository>().access;
  } on ProviderNotFoundException {
    return CourseAccess.owned;
  }
}

GoRouter buildRouter({
  String initialLocation = Routes.home,
  bool requireLessonAccount = false,
  bool Function()? updateRequired,
  Listenable? refresh,
}) {
  return GoRouter(
    errorBuilder: (context, state) => LoadErrorScreen(
      kind: LoadErrorKind.notFound,
      onAction: () => context.go(Routes.home),
    ),
    initialLocation: initialLocation,
    refreshListenable: refresh,
    redirect: (context, state) {
      final update = updateRedirect(
        state.matchedLocation,
        required: updateRequired,
      );
      if (update != null) return update;
      final locked = lockedChapterRedirect(state.uri, _courseAccess(context));
      if (locked != null) return locked;
      if (!requireLessonAccount) return null;
      return lessonAccountRedirect(
        state.uri,
        required: true,
        hasAccount: context.read<AccountRepository>().current != null,
      );
    },
    routes: [
      _route(
        name: RouteNames.loadError,
        path: Routes.loadError,
        builder: (context, state) {
          final requested = Uri.tryParse(
            state.uri.queryParameters['return'] ?? '',
          );
          final target =
              requested != null &&
                  !requested.hasScheme &&
                  !requested.hasAuthority &&
                  requested.path.startsWith('/') &&
                  requested.path != Routes.loadError
              ? requested.toString()
              : Routes.home;
          final failure =
              LoadFailure.values
                  .where(
                    (value) => value.name == state.uri.queryParameters['kind'],
                  )
                  .firstOrNull ??
              LoadFailure.generic;
          return LoadErrorScreen(
            kind: LoadErrorKind.fromFailure(failure),
            onAction: () => context.go(target),
            onBack: () =>
                context.canPop() ? context.pop() : context.go(Routes.home),
          );
        },
      ),
      _route(
        name: RouteNames.learningAnalysis,
        path: Routes.learningAnalysis,
        builder: (context, state) {
          final fen = state.uri.queryParameters['fen'] ?? '';
          if (GameRules.fromFen(fen) == null) return const InvalidLinkScreen();
          final launch = LearningAnalysisLaunch(
            fen: fen,
            moves: (state.uri.queryParameters['moves'] ?? '')
                .split(',')
                .where((move) => move.isNotEmpty)
                .toList(),
            orientation: state.uri.queryParameters['view'] == 'black'
                ? Side.black
                : Side.white,
          );
          return BlocProvider(
            create: (_) => LearningAnalysisCubit(
              launch: launch,
              repository: context.read<LearningAnalysisRepository>(),
              engine: context.read<AnalysisRepository>(),
            )..load(),
            child: const LearningAnalysisScreen(),
          );
        },
      ),
      trainingRoute(),
      // Telas novas do T85: cada frente registra as suas no próprio arquivo.
      ...frentesRoutes,
      _route(
        name: RouteNames.invalidLink,
        path: Routes.invalidLink,
        builder: (context, state) => const InvalidLinkScreen(),
      ),
      GoRoute(
        name: RouteNames.legacyDaily,
        path: '/dia',
        redirect: (context, state) => Routes.daily,
      ),
      _route(
        name: RouteNames.boardControls,
        path: Routes.boardControls,
        builder: (context, state) => BlocProvider(
          create: (_) =>
              BoardControlsCubit(context.read<OnboardingRepository>())..load(),
          child: const BoardControlsScreen(),
        ),
      ),
      _route(
        name: RouteNames.glossary,
        path: Routes.glossary,
        builder: (context, state) => BlocProvider(
          create: (_) => GlossaryCubit(
            context.read<GlossaryRepository>(),
            context.read<ConnectivityRepository>(),
          )..load(query: state.uri.queryParameters['q'] ?? ''),
          child: GlossaryScreen(openTermId: state.uri.queryParameters['term']),
        ),
      ),
      _route(
        name: RouteNames.updateRequired,
        path: Routes.updateRequired,
        builder: (context, state) => const UpdateRequiredScreen(),
      ),
      _route(
        name: RouteNames.updateRecommended,
        path: Routes.updateRecommended,
        builder: (context, state) => const UpdateRecommendedScreen(),
      ),
      _route(
        name: RouteNames.tour,
        path: Routes.tour,
        builder: (context, state) => BlocProvider(
          create: (_) =>
              TourCubit(
                onboarding: context.read<OnboardingRepository>(),
                profile: context.read<ProfileRepository>(),
                characters: context.read<CharacterRepository>(),
                voice: context.read<VoiceRepository>(),
                analytics: context.analytics,
              )..load(
                _language(context),
                phoneCountry: context.read<ProfileCubit>().phoneCountry,
              ),
          child: const TourScreen(),
        ),
      ),
      _route(
        name: RouteNames.survey,
        path: '/survey/:kind',
        redirect: (context, state) =>
            SurveyKind.byCode(state.pathParameters['kind'] ?? '') == null
            ? Routes.home
            : null,
        builder: (context, state) {
          final kind = SurveyKind.byCode(state.pathParameters['kind']!)!;
          return BlocProvider(
            create: (_) {
              // Viu o questionário: nesta sessão não pede avaliação.
              context.read<ReviewRepository>().noteSurveySeen();
              return SurveyCubit(
                kind: kind,
                surveys: context.read<SurveyRepository>(),
                characters: context.read<CharacterRepository>(),
                origin: state.uri.queryParameters['origem'],
                analytics: context.analytics,
              )..load();
            },
            child: const SurveyScreen(),
          );
        },
      ),
      _route(
        name: RouteNames.lessonFinished,
        path: '/lesson-finished/:kind/:id',
        lessonScopeId: (state) =>
            state.pathParameters['kind'] == SurveyKind.pilares.code
            ? state.pathParameters['id']
            : null,
        redirect: (context, state) =>
            SurveyKind.byCode(state.pathParameters['kind'] ?? '') == null
            ? Routes.home
            : null,
        builder: (context, state) {
          final kind = SurveyKind.byCode(state.pathParameters['kind']!)!;
          return BlocProvider(
            create: (_) => LessonFinishedCubit(
              kind: kind,
              lessonId: state.pathParameters['id']!,
              nextId: state.uri.queryParameters['next'],
              school:
                  state.uri.queryParameters['origem']?.startsWith('treino_') ==
                          true &&
                      kind == SurveyKind.school
                  ? context.read<TrainingSchoolContent>()
                  : context.read<LessonRepository>(),
              endgames: context.read<EndgameLessonRepository>(),
              race: context.read<RaceRepository>(),
              analytics: context.analytics,
              campaigns: context.campaigns,
            )..load(_language(context)),
            child: LessonReviewPrompt(child: LessonFinishedScreen(kind: kind)),
          );
        },
      ),
      _route(
        name: RouteNames.streak,
        path: Routes.streak,
        builder: (context, state) => BlocProvider(
          create: (context) => StreakCubit(
            activity: context.read<ActivityRepository>(),
            now: context.read<Now>(),
            analytics: context.analytics,
          )..load(),
          child: const StreakScreen(),
        ),
      ),
      _route(
        name: RouteNames.week,
        path: Routes.week,
        builder: (context, state) => BlocProvider(
          create: (context) =>
              WeekCubit(context.read<WeekRepository>())..load(),
          child: const WeekScreen(),
        ),
      ),
      _route(
        name: RouteNames.daily,
        path: Routes.daily,
        builder: (context, state) => BlocProvider(
          create: (context) => DailyStartCubit(
            daily: context.read<DailyFinalRepository>(),
            rating: context.read<RatingRepository>(),
            now: context.read<Now>(),
            activity: context.read<ActivityRepository>(),
            analytics: context.analytics,
            entry: state.uri.queryParameters['entrada'] ?? 'home',
          )..load(),
          child: const DailyStartScreen(),
        ),
      ),
      _route(
        name: RouteNames.accountEnter,
        path: Routes.accountEnter,
        eixoX: true,
        builder: (context, state) =>
            AccountScreen(from: state.uri.queryParameters['from'] ?? 'tour'),
      ),
      _route(
        name: RouteNames.accountEmail,
        path: Routes.accountEmail,
        eixoX: true,
        builder: (context, state) => AccountEmailScreen(
          from: state.uri.queryParameters['from'] ?? 'tour',
          signIn: state.uri.queryParameters['entrar'] == '1',
          reauth: state.uri.queryParameters['reauth'] == '1',
        ),
      ),
      _route(
        name: RouteNames.accountData,
        path: Routes.accountData,
        eixoX: true,
        builder: (context, state) => AccountDataScreen(
          from: state.uri.queryParameters['from'] ?? 'tour',
          welcome: state.uri.queryParameters['novo'] == '1',
        ),
      ),
      _route(
        name: RouteNames.accountConsent,
        path: Routes.accountConsent,
        eixoX: true,
        builder: (context, state) => AccountConsentScreen(
          from: state.uri.queryParameters['from'] ?? 'tour',
          offline: state.uri.queryParameters['offline'] == '1',
        ),
      ),
      // Sem o resultado da leitura (link aberto de fora), volta ao início.
      _route(
        name: RouteNames.accountRestored,
        path: Routes.accountRestored,
        eixoX: true,
        redirect: (context, state) =>
            state.extra is SyncResult ? null : Routes.home,
        builder: (context, state) => AccountRestoredScreen(
          result: state.extra! as SyncResult,
          from: state.uri.queryParameters['from'] ?? 'tour',
        ),
      ),
      _route(
        name: RouteNames.goal,
        path: Routes.goal,
        // Vindo do fim de um desafio por link, quem já fez a primeira
        // abertura não responde de novo: vai à tela inicial.
        redirect: (context, state) async =>
            state.uri.queryParameters['link'] == '1' &&
                (await context.read<OnboardingRepository>().load()).done
            ? Routes.home
            : null,
        builder: (context, state) => BlocProvider(
          key: ValueKey(state.uri),
          create: (_) => GoalCubit(
            fromLink: state.uri.queryParameters['link'] == '1',
            onboarding: context.read<OnboardingRepository>(),
            profile: context.read<ProfileRepository>(),
            characters: context.read<CharacterRepository>(),
            home: context.read<HomeLayoutRepository>(),
            analytics: context.analytics,
          )..load(),
          child: const GoalScreen(),
        ),
      ),
      _route(
        name: RouteNames.level,
        path: Routes.level,
        builder: (context, state) => BlocProvider(
          create: (_) => LevelCubit(
            onboarding: context.read<OnboardingRepository>(),
            profile: context.read<ProfileRepository>(),
            characters: context.read<CharacterRepository>(),
            lichess: context.read<LichessRepository>(),
            chessCom: context.read<ChessComRepository>(),
            home: context.read<HomeLayoutRepository>(),
            fromProfile: state.uri.queryParameters['from'] == 'profile',
            analytics: context.analytics,
            accounts: context.read<AccountRepository>(),
            sync: context.read<SyncScheduler>(),
            now: context.read<Now>(),
            rating: context.read<RatingRepository>(),
          )..load(),
          child: const LevelScreen(),
        ),
      ),
      _levelPart(
        RouteNames.levelLichess,
        Routes.levelLichess,
        const LevelLichessScreen(),
      ),
      _levelPart(
        RouteNames.levelChess,
        Routes.levelChess,
        const LevelChessScreen(),
      ),
      _levelPart(
        RouteNames.levelRating,
        Routes.levelRating,
        const LevelRatingScreen(),
      ),
      _route(
        name: RouteNames.placement,
        path: Routes.placement,
        builder: (context, state) {
          return BlocProvider(
            create: (_) => PlacementCubit(
              placement: context.read<PlacementRepository>(),
              profile: context.read<ProfileRepository>(),
              now: context.read<Now>(),
              onboarding: context.read<OnboardingRepository>(),
              characters: context.read<CharacterRepository>(),
              school: context.read<LessonRepository>(),
              schoolProgress: context.read<SchoolProgressRepository>(),
              endgames: context.read<EndgameLessonRepository>(),
              endgameProgress: context.read<EndgameProgressRepository>(),
              language: _language(context),
              // Nos testes de ponta a ponta, sempre as mesmas perguntas.
              seed: isE2E ? 52 : null,
              analytics: context.analytics,
              rating: context.read<RatingRepository>(),
            )..load(),
            // Volta com true quando o resultado foi usado.
            child: Builder(
              builder: (context) => PlacementScreen(
                onDone: () => context.pop(true),
                // Vindo do passo Nível, dá para desistir do teste.
                onPreferRating: state.uri.queryParameters['from'] == 'level'
                    ? () => context.pop(false)
                    : null,
              ),
            ),
          );
        },
      ),
      _route(
        name: RouteNames.home,
        path: Routes.home,
        builder: (context, state) => BlocProvider(
          create: (_) => HomeCubit(
            journey: context.read<JourneyRepository>(),
            progress: context.read<ProgressRepository>(),
            onboarding: context.read<OnboardingRepository>(),
            characters: context.read<CharacterRepository>(),
            rating: context.read<RatingRepository>(),
            lessons: context.read<LessonRepository>(),
            school: context.read<SchoolProgressRepository>(),
            profile: context.read<ProfileRepository>(),
            endgameLessons: context.read<EndgameLessonRepository>(),
            endgameProgress: context.read<EndgameProgressRepository>(),
            placement: context.read<PlacementRepository>(),
            homeLayout: context.read<HomeLayoutRepository>(),
            featured: context.read<FeaturedRepository>(),
            featuredProgress: context.read<FeaturedProgressRepository>(),
            now: context.read<Now>(),
            positions: context.read<PositionsRepository>(),
            activity: context.read<ActivityRepository>(),
            games: context.read<OngoingGameRepository>(),
            analytics: context.analytics,
            courseTraining: context.read<course_training.TrainingRepository>(),
            trainingCourses: activeTrainingCourses,
            openingOffer: context.read<OpeningOfferRepository>(),
            purchases: context.read<PurchaseRepository>(),
            trainingLessonPreview: trainingLessonPreviewLoader(
              scripts: context.read<LessonScriptRepository>(),
              language: _language(context),
            ),
          )..load(_language(context)),
          child: Builder(
            builder: (context) => ReloadOnReturn(
              onResume: true,
              onReturn: () =>
                  context.read<HomeCubit>().load(_language(context)),
              child: const HomeScreen(),
            ),
          ),
        ),
        routes: [
          _route(
            name: RouteNames.blind,
            path: 'blind',
            builder: (context, state) {
              final query = state.uri.queryParameters;
              return BlocProvider(
                create: (_) =>
                    BlindGameCubit(
                      opponent: context.read<OpponentRepository>(),
                      voice: context.read<VoiceRepository>(),
                      input: context.read<SpeechInputRepository>(),
                      log: context.read<BlindLogRepository>(),
                      checkpoints: context.read<BlindCheckpointRepository>(),
                      now: context.read<Now>(),
                      draws: context.read<DrawOfferRepository>(),
                      progress: context.read<ProgressRepository>(),
                    )..load(
                      restore: query['new'] != 'true',
                      resumeAny: query.isEmpty,
                      view: BlindView.values.asNameMap()[query['view']],
                      challengeId: query['challenge'],
                      positionId: query['position'],
                      goal:
                          PositionGoal.fromCode(query['goal']) ??
                          PositionGoal.win,
                      fen: query['fen'] ?? GameRules.initial.fen,
                      userSide:
                          Side.values.asNameMap()[query['user']] ?? Side.white,
                      kind: OpponentKind.fromCode(query['opponent']),
                      level: int.tryParse(query['level'] ?? ''),
                      language: Localizations.localeOf(context).toLanguageTag(),
                      phrases: blindPhrases(context.l10n),
                      clock: _blindClock(query),
                    ),
                child: const BlindGameScreen(),
              );
            },
          ),
          _route(
            name: RouteNames.freeBoard,
            path: 'board',
            fade: true,
            builder: (context, state) {
              // Sem parâmetros, a tela continua a partida em andamento (ou
              // começa uma do início). Com parâmetros, começa uma partida nova:
              // `?fen=` abre numa posição preparada; FEN inválido cai na inicial.
              // `?side=` deixa o jogador mover só as peças de um lado.
              final fen = state.uri.queryParameters['fen'];
              final side = state.uri.queryParameters['side'];
              final view = state.uri.queryParameters['view'];
              // `?white=` e `?black=` (tempo de cada lado) ligam o relógio.
              final white = TimeControl.tryParse(
                state.uri.queryParameters['white'],
              );
              final black = TimeControl.tryParse(
                state.uri.queryParameters['black'],
              );
              final isNewGame = state.uri.queryParameters.isNotEmpty;
              final query = state.uri.queryParameters;
              final sides = Side.values.asNameMap();
              final opponent = query['opponent'];
              final mode = GameMode(
                opponent: opponent == null
                    ? OpponentKind.twoPlayers
                    : OpponentKind.fromCode(opponent),
                level: int.tryParse(query['level'] ?? ''),
                userSide: sides[query['user']],
                goal: PositionGoal.fromCode(query['goal']),
                positionId: query['position'],
                challengeId: query['challenge'],
                speedrunId: query['speedrun'],
                speedrunAttemptId: int.tryParse(query['attempt'] ?? ''),
                speedrunStage: int.tryParse(query['stage'] ?? ''),
                fromLink: query['link'] != null,
                link: switch (query['link']) {
                  null || '1' => null,
                  final url => ChallengeLink.tryParse(Uri.parse(url)),
                },
                featuredId: query['featured'],
                dailyDate: query['daily'],
              );
              final start = fen == null ? null : GameRules.fromFen(fen);
              // As falas vêm no idioma do app (as que faltam, em inglês).
              final language = Localizations.localeOf(context).languageCode;
              return MultiBlocProvider(
                key: ValueKey(state.uri),
                providers: [
                  BlocProvider(
                    create: (context) => FreeBoardCubit(
                      sounds: context.read<GameSounds>(),
                      haptics: context.read<HapticsRepository>(),
                      now: context.read<Now>(),
                      settings: context.read<SettingsRepository>(),
                      games: context.read<OngoingGameRepository>(),
                      opponent: context.read<OpponentRepository>(),
                      progress: context.read<ProgressRepository>(),
                      draws: context.read<DrawOfferRepository>(),
                      speedruns: context.read<SpeedrunRepository>(),
                      analytics: context.analytics,
                      reporter: GameReporter(
                        rating: context.read<RatingRepository>(),
                        achievements: context.read<AchievementsRepository>(),
                        journey: context.read<JourneyRepository>(),
                        progress: context.read<ProgressRepository>(),
                        speedruns: context.read<SpeedrunRepository>(),
                        positions: context.read<PositionsRepository>(),
                        now: context.read<Now>(),
                        onboarding: context.read<OnboardingRepository>(),
                        characters: context.read<CharacterRepository>(),
                      ),
                      mode: mode,
                      // Partida nova contra a máquina: o relógio espera o
                      // versus sair (T51, A2).
                      hold: GameIntroRule.of(mode) != GameIntro.none,
                      start: isNewGame ? start ?? GameRules.initial : null,
                      playerSide: Side.values.asNameMap()[side],
                      orientation: Side.values.asNameMap()[view],
                      clock: white == null || black == null
                          ? null
                          : ClockConfig(white: white, black: black),
                    )..open(),
                  ),
                  // O link de campanha com aula (T84): a oferta do fim.
                  if (mode.link case final link? when link.lesson != null)
                    BlocProvider(
                      create: (context) => LinkLessonCubit(
                        campaign: Campaign.fromChallenge(link),
                        accounts: context.read<AccountRepository>(),
                        catalog: LinkedLessonCatalog(
                          endgames: context.read<EndgameLessonRepository>(),
                          school: context.read<LessonRepository>(),
                        ),
                        campaigns: context.campaigns,
                        analytics: context.analytics,
                      )..check(),
                    ),
                  if (mode.dailyDate case final date?)
                    BlocProvider(
                      create: (context) => DailyGameCubit(
                        date: date,
                        daily: context.read<DailyFinalRepository>(),
                        activity: context.read<ActivityRepository>(),
                        kpk: context.read<KpkRepository>(),
                        engine: context.read<PositionJudge>(),
                        analytics: context.analytics,
                        now: context.read<Now>(),
                      )..load(),
                    ),
                  if (mode.featuredId case final featuredId?)
                    BlocProvider(
                      create: (context) => FeaturedEndgameCubit(
                        id: featuredId,
                        featured: context.read<FeaturedRepository>(),
                        progress: context.read<FeaturedProgressRepository>(),
                        characters: context.read<CharacterRepository>(),
                      )..load(),
                    ),
                  if (mode.featuredId case final featuredId?)
                    BlocProvider(
                      create: (context) => FeaturedAlertCubit(
                        id: featuredId,
                        prompts: context.read<FeaturedAlertsRepository>(),
                        alerts: context.read<AlertsRepository>(),
                        push: context.read<PushRepository>(),
                        analytics: context.analytics,
                      )..load(),
                    ),
                  BlocProvider(
                    create: (context) => TalkCubit(
                      characters: context.read<CharacterRepository>(),
                      evaluation: context.read<EvaluationRepository>(),
                      talk: context.read<TalkRepository>(),
                      settings: context.read<SettingsRepository>(),
                      now: context.read<Now>(),
                      language: language,
                      school: context.read<SchoolProgressRepository>(),
                    ),
                  ),
                ],
                child: const FreeBoardScreen(),
              );
            },
          ),
          _route(
            name: RouteNames.conclusionNow,
            path: 'result',
            builder: (context, state) {
              final args = state.extra;
              if (args is! ConclusionArgs) {
                return LoadErrorScreen(
                  kind: LoadErrorKind.notFound,
                  onAction: () => context.go(Routes.home),
                );
              }
              final language = Localizations.localeOf(context).languageCode;
              return BlocProvider(
                key: ValueKey(state.uri),
                create: (context) {
                  final cubit = _conclusionCubit(context);
                  cubit.show(
                    args.conclusion,
                    opponent: args.opponent,
                    replay: args.replay,
                    setup: args.setup,
                    language: language,
                  );
                  return cubit;
                },
                child: const ConclusionScreen(),
              );
            },
          ),
          _route(
            name: RouteNames.conclusion,
            path: 'result/:id',
            builder: (context, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '');
              final language = Localizations.localeOf(context).languageCode;
              return BlocProvider(
                key: ValueKey(state.uri),
                create: (context) =>
                    _conclusionCubit(context)..load(id ?? -1, language),
                child: ConclusionReviewPrompt(
                  fresh: state.uri.queryParameters['fresh'] == '1',
                  child: ConclusionScreen(
                    fresh: state.uri.queryParameters['fresh'] == '1',
                  ),
                ),
              );
            },
          ),
          _route(
            name: RouteNames.allModes,
            path: 'modes',
            builder: (context, state) => AllModesScreen(
              hasBlindCheckpoint: () async =>
                  await context.read<BlindCheckpointRepository>().load() !=
                  null,
            ),
          ),
          _route(
            name: RouteNames.blindEntry,
            path: 'blind-entry',
            builder: (context, state) => BlindEntryScreen(
              resume: state.uri.queryParameters['resume'] == '1',
            ),
          ),
          _route(
            name: RouteNames.achievements,
            path: 'achievements',
            builder: (context, state) => BlocProvider(
              create: (context) => AchievementsCubit(
                context.read<AchievementsRepository>(),
                now: context.read<Now>(),
                characters: context.read<CharacterRepository>(),
                facts: AchievementFactsLoader(
                  journey: context.read<JourneyRepository>(),
                  progress: context.read<ProgressRepository>(),
                  speedruns: context.read<SpeedrunRepository>(),
                  positions: context.read<PositionsRepository>(),
                ),
                speedruns: context.read<SpeedrunRepository>(),
              )..load(),
              child: const AchievementsScreen(),
            ),
          ),
          _route(
            name: RouteNames.school,
            path: 'school',
            // Escola escondida (VisibleLessons): a lista e as aulas dela
            // levam à tela inicial; os desafios de estrelas continuam.
            redirect: (context, state) {
              final training = activeTrainingCourses.contains(
                TrainingCourseConfig.escola,
              );
              if (training && state.uri.path == Routes.school) {
                return Routes.training(TrainingCourseConfig.escola.course.name);
              }
              if (VisibleLessons.school ||
                  state.uri.path.startsWith(Routes.starChallenges) ||
                  training &&
                      (state.uri.queryParameters['origem']?.startsWith(
                            'treino_',
                          ) ??
                          false)) {
                return null;
              }
              return Routes.home;
            },
            builder: (context, state) => BlocProvider(
              create: (_) => SchoolCubit(
                lessons: context.read<LessonRepository>(),
                progress: context.read<SchoolProgressRepository>(),
                characters: context.read<CharacterRepository>(),
                profile: context.read<ProfileRepository>(),
                placement: context.read<PlacementRepository>(),
                endgames: context.read<EndgameLessonRepository>(),
                endgameProgress: context.read<EndgameProgressRepository>(),
                analytics: context.analytics,
              )..load(_language(context)),
              child: Builder(
                builder: (context) => ReloadOnReturn(
                  onReturn: () =>
                      context.read<SchoolCubit>().load(_language(context)),
                  child: const SchoolScreen(),
                ),
              ),
            ),
            routes: [
              // Antes de ':lesson', para 'challenges' não virar id de aula.
              _route(
                name: RouteNames.starChallenges,
                path: 'challenges',
                builder: (context, state) => BlocProvider(
                  create: (_) => StarChallengesCubit(
                    progress: context.read<StarChallengeRepository>(),
                  )..load(),
                  child: Builder(
                    builder: (context) => ReloadOnReturn(
                      onReturn: () =>
                          context.read<StarChallengesCubit>().load(),
                      child: const StarChallengesScreen(),
                    ),
                  ),
                ),
                routes: [
                  _route(
                    name: RouteNames.starChallenge,
                    path: ':piece/:level',
                    builder: (context, state) {
                      final piece = state.pathParameters['piece']!;
                      final level = state.pathParameters['level']!;
                      return BlocProvider(
                        key: ValueKey('starChallenge.$piece.$level'),
                        create: (_) {
                          final cubit = StarChallengeCubit(
                            sounds: context.read<GameSounds>(),
                            haptics: context.read<GameHaptics>(),
                            progress: context.read<StarChallengeRepository>(),
                            now: context.read<Now>(),
                          );
                          final which = ChallengePiece.byName(piece);
                          final how = ChallengeLevel.byName(level);
                          if (which != null && how != null) {
                            cubit.load(which, how);
                          }
                          return cubit;
                        },
                        child: StarChallengeScreen(
                          trainingGoalDone: _trainingGoalDone(context, state),
                          onNextGoal: _trainingNextGoal(context, state),
                        ),
                      );
                    },
                  ),
                ],
              ),
              // A aula com roteiro (curso de iniciante, T71): a tela
              // roteirizada, com o progresso da escola.
              _route(
                name: RouteNames.schoolLessonScript,
                path: ':lesson/roteiro',
                builder: (context, state) {
                  final id = state.pathParameters['lesson']!;
                  final stage =
                      int.tryParse(state.uri.queryParameters['etapa'] ?? '') ??
                      0;
                  final language = _language(context);
                  final LessonRepository lessons =
                      state.uri.queryParameters['origem']?.startsWith(
                            'treino_',
                          ) ==
                          true
                      ? context.read<TrainingSchoolContent>()
                      : context.read<LessonRepository>();
                  return BlocProvider(
                    key: ValueKey('script.$id'),
                    create: (_) => LessonScriptCubit(
                      lessonId: id,
                      partId: id,
                      scriptPath: AssetLessonScriptRepository.scriptPath(id),
                      language: language,
                      scripts: context.read<LessonScriptRepository>(),
                      kpk: context.read<KpkRepository>(),
                      tables: context.read<ScriptTableRepository>(),
                      engineJudge: context.read<PositionJudge>(),
                      opponent: context.read<OpponentRepository>(),
                      sounds: context.read<GameSounds>(),
                      source: LearningLessonSource(
                        SchoolLessonSource(
                          lessons,
                          context.read<SchoolProgressRepository>(),
                        ),
                        learning: context.read<LearningRepository?>(),
                        analytics: context.analytics,
                        campaigns: context.read<CampaignRepository>(),
                        analyticsOrigin: state.uri.queryParameters['origem'],
                      ),
                      initialStage: stage,
                      now: context.read<Now>(),
                      analytics: context.analytics,
                      origin: state.uri.queryParameters['origem'],
                    ),
                    child: Builder(
                      builder: (context) => LessonScriptScreen(
                        onAnalyze: (_) => _openLearningAnalysis(context),
                        key: ValueKey('script.$id'),
                        preview: _trainingLaunch(state)?.lessonPreview,
                        previewTeacher: _trainingLaunch(state)?.teacher,
                        previewTitle: _trainingTitle(state),
                        title: lessons
                            .texts(language)
                            .then((texts) => texts.lessonTitle(id)),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          _route(
            name: RouteNames.endgames,
            path: 'endgames',
            builder: (context, state) => BlocProvider(
              create: (_) => EndgamesCubit(
                lessons: context.read<EndgameLessonRepository>(),
                progress: context.read<EndgameProgressRepository>(),
                characters: context.read<CharacterRepository>(),
                placement: context.read<PlacementRepository>(),
                school: context.read<LessonRepository>(),
                schoolProgress: context.read<SchoolProgressRepository>(),
                settings: context.read<SettingsRepository>(),
                analytics: context.analytics,
              )..load(_language(context), showAll: _endgamesFilter(state)),
              child: Builder(
                builder: (context) => ReloadOnReturn(
                  onReturn: () => context.read<EndgamesCubit>().load(
                    _language(context),
                    showAll: _endgamesFilter(state),
                  ),
                  child: const EndgamesScreen(),
                ),
              ),
            ),
            routes: [
              // Antes de ':lesson', para 'challenges' não virar id de aula.
              _route(
                name: RouteNames.endgameChallenges,
                path: 'challenges',
                builder: (context, state) => BlocProvider(
                  create: (_) => StarChallengesCubit(
                    progress: context.read<StarChallengeRepository>(),
                  )..load(),
                  child: Builder(
                    builder: (context) => ReloadOnReturn(
                      onReturn: () =>
                          context.read<StarChallengesCubit>().load(),
                      child: const StarChallengesScreen(),
                    ),
                  ),
                ),
                routes: [
                  _route(
                    name: RouteNames.endgameChallenge,
                    path: ':piece/:level',
                    builder: (context, state) {
                      final piece = state.pathParameters['piece']!;
                      final level = state.pathParameters['level']!;
                      return BlocProvider(
                        key: ValueKey('starChallenge.$piece.$level'),
                        create: (_) {
                          final cubit = StarChallengeCubit(
                            sounds: context.read<GameSounds>(),
                            haptics: context.read<GameHaptics>(),
                            progress: context.read<StarChallengeRepository>(),
                            now: context.read<Now>(),
                          );
                          final which = ChallengePiece.byName(piece);
                          final how = ChallengeLevel.byName(level);
                          if (which != null && how != null) {
                            cubit.load(which, how);
                          }
                          return cubit;
                        },
                        child: const StarChallengeScreen(),
                      );
                    },
                  ),
                ],
              ),
              _route(
                name: RouteNames.endgameLesson,
                path: ':lesson',
                builder: (context, state) {
                  final id = state.pathParameters['lesson']!;
                  return BlocProvider(
                    key: ValueKey(id),
                    create: (_) =>
                        EndgameLessonCubit(
                          lessons: context.read<EndgameLessonRepository>(),
                          progress: context.read<EndgameProgressRepository>(),
                          journey: context.read<JourneyRepository>(),
                          characters: context.read<CharacterRepository>(),
                          analytics: context.analytics,
                        )..load(
                          id,
                          _language(context),
                          origin:
                              state.uri.queryParameters['origem'] ?? 'trilha',
                        ),
                    child: Builder(
                      builder: (context) => ReloadOnReturn(
                        onReturn: () => context.read<EndgameLessonCubit>().load(
                          id,
                          _language(context),
                        ),
                        child: EndgameLessonScreen(
                          key: ValueKey('endgameLesson.$id'),
                        ),
                      ),
                    ),
                  );
                },
                routes: [
                  // A lição: a mesma tela das aulas da escola.
                  // A lição roteirizada (T70): as três etapas da parte.
                  _route(
                    name: RouteNames.endgameLessonScript,
                    path: 'roteiro',
                    // Parte que não abre mais (retomada salva de um capítulo
                    // sem roteiro): cai no início da primeira parte.
                    redirect: (context, state) => resolveScriptPart(
                      trainingLessonRepository(
                        context,
                        state.pathParameters['lesson'],
                      ),
                      state.pathParameters['lesson']!,
                      state.uri.queryParameters['part'],
                      retryLocation: state.uri,
                    ),
                    builder: (context, state) {
                      final id = state.pathParameters['lesson']!;
                      final part = state.uri.queryParameters['part'] ?? '';
                      final stage =
                          int.tryParse(
                            state.uri.queryParameters['etapa'] ?? '',
                          ) ??
                          0;
                      final language = _language(context);
                      final lessons = context.read<EndgameLessonRepository>();
                      return BlocProvider(
                        key: ValueKey('script.$id.$part'),
                        create: (_) => LessonScriptCubit(
                          lessonId: id,
                          partId: part,
                          scriptPath:
                              AssetLessonScriptRepository.chapterScriptPath(
                                id,
                                part,
                              ),
                          language: language,
                          scripts: context.read<LessonScriptRepository>(),
                          kpk: context.read<KpkRepository>(),
                          tables: context.read<ScriptTableRepository>(),
                          engineJudge: context.read<PositionJudge>(),
                          opponent: context.read<OpponentRepository>(),
                          sounds: context.read<GameSounds>(),
                          source: LearningLessonSource(
                            EndgameLessonSource(
                              lessons,
                              context.read<EndgameProgressRepository>(),
                            ),
                            learning: context.read<LearningRepository?>(),
                            analytics: context.analytics,
                            campaigns: context.read<CampaignRepository>(),
                            analyticsLessonType: id.startsWith('pilares.')
                                ? 'pilares'
                                : null,
                            analyticsOrigin:
                                state.uri.queryParameters['origem'] ??
                                'catalogo',
                          ),
                          initialStage: stage,
                          now: context.read<Now>(),
                          analytics: context.analytics,
                          origin: state.uri.queryParameters['origem'],
                          analyticsLessonType: id.startsWith('pilares.')
                              ? 'pilares'
                              : null,
                        ),
                        child: Builder(
                          builder: (context) => LessonScriptScreen(
                            onAnalyze: (_) => _openLearningAnalysis(context),
                            key: ValueKey('script.$id.$part'),
                            preview: _trainingLaunch(state)?.lessonPreview,
                            previewTeacher: _trainingLaunch(state)?.teacher,
                            previewTitle: _trainingTitle(state),
                            // Só o assunto na barra, sem "Lição N ·": poupa
                            // espaço (Gabriel, 05/11).
                            title: lessons
                                .texts(language)
                                .then((texts) => texts.partTitle(id, part)),
                          ),
                        ),
                      );
                    },
                  ),
                  // A aula em vídeo (L1, atrás da flag; nunca no prod).
                  if (AulaVideo.ligada())
                    _route(
                      name: RouteNames.endgameLessonVideo,
                      path: 'video',
                      builder: (context, state) {
                        final id = state.pathParameters['lesson']!;
                        final part = state.uri.queryParameters['part'] ?? '';
                        final stage =
                            state.uri.queryParameters['etapa'] ?? 'ideia';
                        final language = _language(context);
                        final lessons = context.read<EndgameLessonRepository>();
                        return BlocProvider(
                          key: ValueKey('video.$id.$part.$stage'),
                          create: (_) => LessonVideoCubit(
                            scripts: context.read<LessonScriptRepository>(),
                            videos: context.read<LessonVideoRepository>(),
                            interruptions: context
                                .read<VideoInterruptionsRepository>(),
                            now: context.read<Now>(),
                            lessonId: id,
                            partId: part,
                            scriptPath:
                                AssetLessonScriptRepository.chapterScriptPath(
                                  id,
                                  part,
                                ),
                            stage: stage,
                            language: language,
                            voice: context.read<LessonVoiceRepository?>(),
                            housekeeping: context
                                .read<LessonVoiceHousekeeping?>(),
                            audio: JustAudioVoiceAudioService.create,
                            buttons: {
                              'verResposta': context.l10n.lessonShowAnswer,
                              'linhaPrincipal': context.l10n.lessonMainLine,
                            },
                          )..start(),
                          child:
                              FutureBuilder<
                                (String, Character?, List<GlossaryTerm>)
                              >(
                                future: (
                                  lessons
                                      .texts(language)
                                      .then((t) => t.partTitle(id, part) ?? ''),
                                  context
                                      .read<CharacterRepository>()
                                      .characters()
                                      .then(
                                        (all) => all
                                            .where((c) => c.isMaster)
                                            .firstOrNull,
                                      ),
                                  context.read<GlossaryRepository>().terms(),
                                ).wait,
                                // Livro do topo e termo sublinhado: pausa o
                                // vídeo e abre o Glossário (filtrado pelo termo,
                                // com a folha/Wikipédia); na volta, continua só
                                // se tocava (Vídeo 17, E8).
                                builder: (context, loaded) => LessonVideoScreen(
                                  title: loaded.data?.$1 ?? '',
                                  viktor: loaded.data?.$2,
                                  terms: loaded.data?.$3 ?? const [],
                                  onGlossary: () => context
                                      .read<LessonVideoCubit>()
                                      .pauseWhile(
                                        () => context.push(Routes.glossary),
                                      ),
                                  onTerm: (term) => context
                                      .read<LessonVideoCubit>()
                                      .pauseWhile(
                                        () => GlossaryText.open(context, term),
                                      ),
                                ),
                              ),
                        );
                      },
                    ),
                  _route(
                    name: RouteNames.endgameInfo,
                    path: 'info',
                    builder: (context, state) {
                      final id = state.pathParameters['lesson']!;
                      return BlocProvider(
                        create: (_) => EndgameLessonCubit(
                          lessons: context.read<EndgameLessonRepository>(),
                          progress: context.read<EndgameProgressRepository>(),
                          journey: context.read<JourneyRepository>(),
                          characters: context.read<CharacterRepository>(),
                        )..load(id, _language(context)),
                        child: const EndgameInfoScreen(),
                      );
                    },
                  ),
                  _route(
                    name: RouteNames.endgameExercisesIntro,
                    path: 'intro',
                    builder: (context, state) {
                      final id = state.pathParameters['lesson']!;
                      return BlocProvider(
                        create: (_) => EndgameLessonCubit(
                          lessons: context.read<EndgameLessonRepository>(),
                          progress: context.read<EndgameProgressRepository>(),
                          journey: context.read<JourneyRepository>(),
                          characters: context.read<CharacterRepository>(),
                        )..load(id, _language(context)),
                        child: const ExercisesIntroScreen(),
                      );
                    },
                  ),
                  _route(
                    name: RouteNames.endgameExercisesDone,
                    path: 'done',
                    builder: (context, state) {
                      final id = state.pathParameters['lesson']!;
                      return BlocProvider(
                        create: (_) => EndgameLessonCubit(
                          lessons: context.read<EndgameLessonRepository>(),
                          progress: context.read<EndgameProgressRepository>(),
                          journey: context.read<JourneyRepository>(),
                          characters: context.read<CharacterRepository>(),
                        )..load(id, _language(context)),
                        child: const ExercisesDoneScreen(),
                      );
                    },
                  ),
                  _route(
                    name: RouteNames.endgameExercise,
                    path: 'ex/:exercise',
                    fade: true,
                    builder: (context, state) {
                      final id = state.pathParameters['lesson']!;
                      final exercise = state.pathParameters['exercise']!;
                      return BlocProvider(
                        // O exercício seguinte troca o view model.
                        key: ValueKey('$id.$exercise'),
                        create: (_) =>
                            ExerciseCubit(
                              learning: context.read<LearningRepository?>(),
                              feedback: context
                                  .read<ExerciseFeedbackRepository?>(),
                              now: context.read<Now>(),
                              sounds: context.read<GameSounds>(),
                              haptics: context.read<GameHaptics>(),
                              analytics: context.analytics,
                              lessons: context.read<EndgameLessonRepository>(),
                              progress: context
                                  .read<EndgameProgressRepository>(),
                              characters: context.read<CharacterRepository>(),
                            )..load(
                              id,
                              exercise,
                              _language(context),
                              restartPosition: id.startsWith('pilares.'),
                            ),
                        child: ExerciseScreen(
                          key: ValueKey('exercise.$id.$exercise'),
                          trainingTest: id.startsWith('pilares.'),
                          lessonId: id,
                          exerciseId: exercise,
                          // A lista manda a posição, para a miniatura voar.
                          previewFen: state.extra as String?,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          _route(
            name: RouteNames.journey,
            path: 'journey',
            builder: (context, state) => BlocProvider(
              create: (_) => _journeyCubit(context)..load(),
              child: const JourneyScreen(),
            ),
            routes: [
              _route(
                name: RouteNames.journeyRung,
                path: ':rung',
                builder: (context, state) => BlocProvider(
                  create: (_) =>
                      _journeyCubit(context, initial: state.extra)..load(),
                  // A partida termina na conclusão (T51): fechar a conclusão
                  // volta aqui com o desafio já gravado.
                  child: Builder(
                    builder: (context) => ReloadOnReturn(
                      onReturn: () => context.read<JourneyCubit>().load(),
                      child: RungScreen(rungId: state.pathParameters['rung']!),
                    ),
                  ),
                ),
                routes: [
                  _route(
                    name: RouteNames.journeyChallenge,
                    path: ':position',
                    builder: (context, state) => BlocProvider(
                      create: (_) =>
                          _journeyCubit(context, initial: state.extra)..load(
                            rungId: state.pathParameters['rung'],
                            positionId: state.pathParameters['position'],
                          ),
                      child: Builder(
                        builder: (context) => ReloadOnReturn(
                          onReturn: () => context.read<JourneyCubit>().load(
                            rungId: state.pathParameters['rung'],
                            positionId: state.pathParameters['position'],
                          ),
                          child: ChallengeScreen(
                            rungId: state.pathParameters['rung']!,
                            homeHero: _trainingLaunch(state)?.challenge != null,
                            trainingGoalDone: _trainingGoalDone(context, state),
                            onNextGoal: _trainingNextGoal(context, state),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          _route(
            name: RouteNames.nextSteps,
            path: 'next',
            builder: (context, state) =>
                NextStepsScreen(courseAvailable: _courseAvailable(context)),
          ),
          _route(
            name: RouteNames.race,
            path: 'race',
            builder: (context, state) => BlocProvider(
              create: (context) => RaceCubit(
                context.read<RaceRepository>(),
                context.read<Now>(),
                onlySubcategory: state.uri.queryParameters['only'],
                onlyCategory: state.uri.queryParameters['category'],
                analytics: context.analytics,
              )..load(),
              child: const RaceScreen(),
            ),
            routes: [
              _route(
                name: RouteNames.racePerformance,
                path: 'performance',
                builder: (context, state) => BlocProvider(
                  create: (context) =>
                      RacePerformanceCubit(context.read<RaceRepository>())
                        ..load(),
                  child: const RacePerformanceScreen(),
                ),
              ),
              _route(
                name: RouteNames.raceWarmUp,
                path: 'warm-up',
                builder: (context, state) {
                  final args = state.extra;
                  if (args is! RaceWarmUpArgs) {
                    return LoadErrorScreen(
                      kind: LoadErrorKind.notFound,
                      onAction: () => context.go(Routes.home),
                    );
                  }
                  return BlocProvider(
                    create: (context) =>
                        RaceWarmUpCubit(context.read<RaceRepository>())..load(
                          subcategory: args.subcategory,
                          category: args.category,
                        ),
                    child: RaceWarmUpScreen(args: args),
                  );
                },
              ),
            ],
          ),
          _route(
            name: RouteNames.speedruns,
            path: 'speedruns',
            builder: (context, state) => BlocProvider(
              create: (context) => _speedrunCubit(context)..load(),
              child: Builder(
                builder: (context) => ReloadOnReturn(
                  onReturn: () => context.read<SpeedrunCubit>().load(),
                  child: const SpeedrunListScreen(),
                ),
              ),
            ),
            routes: [
              _route(
                name: RouteNames.speedrun,
                path: ':speedrun',
                builder: (context, state) => BlocProvider(
                  create: (context) =>
                      _speedrunCubit(context)
                        ..load(speedrunId: state.pathParameters['speedrun']),
                  child: Builder(
                    builder: (context) => ReloadOnReturn(
                      onReturn: () => context.read<SpeedrunCubit>().load(
                        speedrunId: state.pathParameters['speedrun'],
                      ),
                      child: SpeedrunScreen(
                        preview: _trainingLaunch(state)?.speedrun,
                        trainingGoalDone: _trainingGoalDone(context, state),
                        onNextGoal: _trainingNextGoal(context, state),
                      ),
                    ),
                  ),
                ),
                routes: [
                  // Antes de `:attempt`, que pegaria "history" como id.
                  _route(
                    name: RouteNames.speedrunHistory,
                    path: 'history',
                    builder: (context, state) => BlocProvider(
                      create: (context) => SpeedrunHistoryCubit(
                        journey: context.read<JourneyRepository>(),
                        speedruns: context.read<SpeedrunRepository>(),
                        rating: context.read<RatingRepository>(),
                        characters: context.read<CharacterRepository>(),
                        now: context.read<Now>(),
                      )..load(state.pathParameters['speedrun']!),
                      child: Builder(
                        builder: (context) => ReloadOnReturn(
                          onReturn: () => context
                              .read<SpeedrunHistoryCubit>()
                              .load(state.pathParameters['speedrun']!),
                          child: const SpeedrunHistoryScreen(),
                        ),
                      ),
                    ),
                  ),
                  _route(
                    name: RouteNames.speedrunAttempt,
                    path: ':attempt',
                    builder: (context, state) => BlocProvider(
                      // A tentativa é refeita a cada visita (as etapas
                      // terminam no tabuleiro).
                      key: ValueKey(state.uri),
                      create: (context) => _speedrunCubit(context)
                        ..load(
                          speedrunId: state.pathParameters['speedrun'],
                          attemptId: int.tryParse(
                            state.pathParameters['attempt']!,
                          ),
                        ),
                      child: const SpeedrunAttemptScreen(),
                    ),
                  ),
                ],
              ),
            ],
          ),
          _route(
            name: RouteNames.featured,
            path: 'featured',
            builder: (context, state) => BlocProvider(
              create: (context) => FeaturedCatalogCubit(
                featured: context.read<FeaturedRepository>(),
                progress: context.read<FeaturedProgressRepository>(),
                alerts: context.read<FeaturedAlertsRepository>(),
                push: context.read<PushRepository>(),
                now: context.read<Now>(),
                country: context.read<ProfileCubit>().state?.country,
              )..load(),
              child: const FeaturedListScreen(),
            ),
            routes: [
              _route(
                name: RouteNames.featuredTournament,
                path: 'tournament/:id',
                builder: (context, state) => BlocProvider(
                  create: (context) => FeaturedTournamentCubit(
                    id: state.pathParameters['id']!,
                    featured: context.read<FeaturedRepository>(),
                    progress: context.read<FeaturedProgressRepository>(),
                    now: context.read<Now>(),
                  )..load(),
                  child: const FeaturedTournamentScreen(),
                ),
              ),
              _route(
                name: RouteNames.featuredEndgame,
                path: ':id',
                builder: (context, state) => BlocProvider(
                  create: (context) => FeaturedEndgameCubit(
                    id: state.pathParameters['id']!,
                    featured: context.read<FeaturedRepository>(),
                    progress: context.read<FeaturedProgressRepository>(),
                    characters: context.read<CharacterRepository>(),
                  )..load(),
                  child: const FeaturedEndgameScreen(),
                ),
              ),
            ],
          ),
          _route(
            name: RouteNames.catalog,
            path: 'catalog',
            builder: (context, state) => BlocProvider(
              create: (context) => _catalogCubit(context)..load(),
              child: CatalogScreen(
                blind: state.uri.queryParameters['blind'] == '1',
              ),
            ),
            routes: [
              _route(
                name: RouteNames.catalogCategory,
                path: ':category',
                builder: (context, state) {
                  final category = state.pathParameters['category']!;
                  final subcategory = state.uri.queryParameters['subcategory'];
                  return BlocProvider(
                    create: (context) =>
                        _catalogCubit(context)
                          ..load(category: category, subcategory: subcategory),
                    child: CategoryScreen(
                      category: category,
                      subcategory: subcategory,
                      blind: state.uri.queryParameters['blind'] == '1',
                    ),
                  );
                },
              ),
            ],
          ),
          // A aula de um link de campanha (T84): `/aula/<id>` (finais) e
          // `/escola/<id>` (Escola), do link só de aula ou da oferta no fim do
          // desafio. Só redireciona: a aula, ou a trilha se ela não abre.
          for (final kind in LinkedLessonKind.values)
            _route(
              name: '${RouteNames.linkedLesson}.${kind.code}',
              path: '${kind.code}/:id',
              redirect: (context, state) => linkedLessonRedirect(
                LinkedLesson(kind, state.pathParameters['id']!),
                hasAccount: context.read<AccountRepository>().current != null,
                catalog: LinkedLessonCatalog(
                  endgames: context.read<EndgameLessonRepository>(),
                  school: context.read<LessonRepository>(),
                ),
                campaigns: context.campaigns,
                analytics: context.analytics,
                returnTo: state.uri.queryParameters['retorno'],
              ),
              // Sem conta: o convite antes da aula.
              builder: (context, state) => BlocProvider(
                key: ValueKey(state.uri),
                create: (context) => LinkLessonCubit(
                  campaign: Campaign(
                    lesson: LinkedLesson(kind, state.pathParameters['id']!),
                    utm:
                        LessonLink.tryParse(
                          AppLinks.uri(
                            state.uri.path,
                            state.uri.queryParameters,
                          ),
                        )?.utm ??
                        const {},
                  ),
                  accounts: context.read<AccountRepository>(),
                  catalog: LinkedLessonCatalog(
                    endgames: context.read<EndgameLessonRepository>(),
                    school: context.read<LessonRepository>(),
                  ),
                  campaigns: state.uri.queryParameters.containsKey('retorno')
                      ? MemoryCampaignRepository()
                      : context.campaigns,
                  analytics: state.uri.queryParameters.containsKey('retorno')
                      ? const NoAnalyticsRepository()
                      : context.analytics,
                ),
                child: LinkedLessonGate(returnEntry: state.uri.toString()),
              ),
            ),
          // O desafio por link (`/p/<código>?...`): fechado, a tela do desafio;
          // aberto, a Nova partida já preenchida.
          _route(
            name: RouteNames.challengeLink,
            path: 'p/:code',
            redirect: (context, state) async {
              try {
                final link = ChallengeLink.tryParse(state.uri);
                if (link == null) return Routes.invalidLink;
                // Primeira abertura: antes do desafio, uma tela só (cores,
                // peças e som), sem o tour.
                final profiles = context.read<ProfileRepository>();
                final ratings = context.read<RatingRepository>();
                final onboarding = await context
                    .read<OnboardingRepository>()
                    .load();
                if (!onboarding.done && !onboarding.linkSetupDone) {
                  return state.uri
                      .replace(
                        path:
                            '${state.uri.path.replaceFirst(RegExp(r'/$'), '')}/inicio',
                      )
                      .toString();
                }
                // Só a posição (sem lado, adversário nem nível): joga o lado da
                // vez contra o Maia do nível de quem abre, sem configurar.
                if (ChallengeLink.isBare(state.uri)) {
                  final profile = await profiles.load();
                  final history = await ratings.history();
                  final rating = history.isEmpty
                      ? profile.rating
                      : history.last.rating.rounded;
                  return Routes.linkGame(
                    link,
                    level: MaiaLevels.nearest(rating),
                  );
                }
                return null;
              } on Object catch (error, stack) {
                reportHandledError(error, stack);
                return Routes.loadFailed(state.uri, LoadFailure.of(error));
              }
            },
            builder: (context, state) {
              final link = ChallengeLink.tryParse(state.uri)!;
              if (link.locked) {
                return BlocProvider(
                  key: ValueKey(state.uri),
                  create: (context) => ChallengeLinkCubit(
                    context.read<CharacterRepository>(),
                    context.read<ProfileRepository>(),
                    context.read<RatingRepository>(),
                    link: link,
                  )..load(),
                  child: const ChallengeLinkScreen(),
                );
              }
              return BlocProvider(
                key: ValueKey(state.uri),
                create: (context) => GameSetupCubit(
                  context.read<TrainingRepository>(),
                  position: GameRules.fromFen(link.fen)!,
                  progress: context.read<ProgressRepository>(),
                  profile: context.read<ProfileRepository>(),
                  rating: context.read<RatingRepository>(),
                  pace: context.read<PaceRepository>(),
                  characters: context.read<CharacterRepository>(),
                  goal: link.goal,
                  positionId: link.positionId,
                  link: link,
                )..load(),
                child: const GameSetupScreen(),
              );
            },
          ),
          _route(
            name: RouteNames.challengeLinkSetup,
            path: 'p/:code/inicio',
            redirect: (context, state) =>
                ChallengeLink.tryParse(state.uri) == null
                ? Routes.invalidLink
                : null,
            builder: (context, state) => BlocProvider(
              key: ValueKey(state.uri),
              create: (context) =>
                  LinkSetupCubit(context.read<OnboardingRepository>()),
              child: LinkSetupScreen(
                next: state.uri
                    .replace(
                      path: state.uri.path.replaceFirst(
                        RegExp(r'/inicio/?$'),
                        '',
                      ),
                    )
                    .toString(),
                fen: ChallengeLink.tryParse(state.uri)!.fen,
              ),
            ),
          ),
          _route(
            name: RouteNames.setup,
            path: 'setup',
            builder: (context, state) {
              final query = state.uri.queryParameters;
              // FEN inválido aqui só viria de um link quebrado: cai na inicial.
              final position =
                  GameRules.fromFen(query['fen'] ?? '') ?? GameRules.initial;
              return BlocProvider(
                key: ValueKey(state.uri),
                create: (context) => GameSetupCubit(
                  context.read<TrainingRepository>(),
                  position: position,
                  progress: context.read<ProgressRepository>(),
                  profile: context.read<ProfileRepository>(),
                  rating: context.read<RatingRepository>(),
                  pace: context.read<PaceRepository>(),
                  characters: context.read<CharacterRepository>(),
                  goal:
                      PositionGoal.fromCode(query['goal']) ?? PositionGoal.win,
                  positionId: query['position'],
                  initialBlind: query['blind'] == '1',
                )..load(),
                child: const GameSetupScreen(),
              );
            },
          ),
          _route(
            name: RouteNames.customPosition,
            path: 'custom',
            builder: (context, state) => BlocProvider(
              create: (context) =>
                  CustomPositionCubit(context.read<TrainingRepository>())
                    ..load(),
              child: const CustomPositionScreen(),
            ),
          ),
          _route(
            name: RouteNames.country,
            path: 'country',
            eixoX: true,
            builder: (context, state) => const CountryScreen(),
          ),
          _route(
            name: RouteNames.rating,
            path: 'rating',
            sharedAxis: true,
            builder: (context, state) => ratingDestination(
              context,
              highlightedGame: int.tryParse(
                state.uri.queryParameters['game'] ?? '',
              ),
            ),
            routes: [
              _route(
                name: RouteNames.gameDetails,
                path: 'game/:id',
                sharedAxis: true,
                builder: (context, state) => gameDetailsDestination(
                  context,
                  int.tryParse(state.pathParameters['id'] ?? '') ?? -1,
                ),
              ),
            ],
          ),
          _route(
            name: RouteNames.settings,
            path: 'settings',
            builder: (context, state) =>
                SettingsScreen(version: context.read<AppVersion>().name),
            routes: [
              _route(
                name: RouteNames.settingsProfile,
                path: 'profile',
                builder: (context, state) => const ProfileScreen(),
              ),
              _route(
                name: RouteNames.privacy,
                path: 'privacy',
                builder: (context, state) => BlocProvider(
                  create: (context) => PrivacyCubit(
                    accounts: context.read<AccountRepository>(),
                    device: context.read<DeviceSettingsRepository>(),
                  )..load(),
                  child: const PrivacyScreen(),
                ),
              ),
              _route(
                name: RouteNames.settingsAppearance,
                path: 'appearance',
                builder: (context, state) => const AppearanceSettingsScreen(),
                routes: [
                  _route(
                    name: RouteNames.settingsLanguage,
                    path: 'language',
                    builder: (context, state) => const LanguageScreen(),
                  ),
                  _route(
                    name: RouteNames.settingsTheme,
                    path: 'theme',
                    builder: (context, state) => const ThemeScreen(),
                  ),
                  _route(
                    name: RouteNames.settingsBoardAppearance,
                    path: 'board',
                    builder: (context, state) => const BoardAppearanceScreen(),
                  ),
                  _route(
                    name: RouteNames.homeLayout,
                    path: 'home',
                    builder: (context, state) => BlocProvider(
                      create: (context) => HomeLayoutCubit(
                        layouts: context.read<HomeLayoutRepository>(),
                        profile: context.read<ProfileRepository>(),
                      )..load(),
                      child: const HomeLayoutScreen(),
                    ),
                  ),
                ],
              ),
              _route(
                name: RouteNames.settingsGame,
                path: 'game',
                builder: (context, state) => const GameSettingsScreen(),
                routes: [
                  _route(
                    name: RouteNames.settingsBoardBehavior,
                    path: 'board',
                    builder: (context, state) => const BoardBehaviorScreen(),
                  ),
                  _route(
                    name: RouteNames.settingsClock,
                    path: 'clock',
                    builder: (context, state) => const ClockSettingsScreen(),
                  ),
                ],
              ),
              _route(
                name: RouteNames.settingsSound,
                path: 'sound',
                builder: (context, state) => const SoundSettingsScreen(),
                routes: [
                  _route(
                    name: RouteNames.settingsVoice,
                    path: 'voice',
                    builder: (context, state) => const VoiceSettingsScreen(),
                  ),
                ],
              ),
              _route(
                name: RouteNames.feedback,
                path: 'feedback',
                builder: (context, state) => BlocProvider(
                  create: (_) => FeedbackCubit(
                    feedback: context.read<FeedbackRepository>(),
                    drafts: context.read<FeedbackDraftRepository>(),
                    characters: context.read<CharacterRepository>(),
                    language: _language(context),
                    analytics: context.analytics,
                  )..load(),
                  child: const FeedbackScreen(),
                ),
              ),
              _route(
                name: RouteNames.alerts,
                path: 'alerts',
                builder: (context, state) => const AlertsScreen(),
              ),
              _route(
                name: RouteNames.settingsAbout,
                path: 'about',
                builder: (context, state) =>
                    AboutScreen(version: context.read<AppVersion>().name),
              ),
              _route(
                name: RouteNames.settingsMaia,
                path: 'maia',
                // Só existe em build de desenvolvimento e de teste.
                redirect: (context, state) =>
                    showsDevTools ? null : Routes.settings,
                builder: (context, state) => BlocProvider(
                  create: (context) =>
                      MaiaDebugCubit(context.read<MaiaRepository>()),
                  child: const MaiaDebugScreen(),
                ),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

CatalogCubit _catalogCubit(BuildContext context) => CatalogCubit(
  context.read<PositionsRepository>(),
  context.read<TrainingRepository>(),
  context.read<ProgressRepository>(),
);

/// [initial]: o que a tela de antes já leu (vem no `extra` da rota). A tela
/// abre pronta, e o retrato e o tabuleiro voam até ela.
JourneyCubit _journeyCubit(BuildContext context, {Object? initial}) =>
    JourneyCubit(
      context.read<JourneyRepository>(),
      context.read<ProgressRepository>(),
      initial: initial is JourneyState
          ? initial
          : initial is TrainingLaunch && initial.challenge != null
          ? JourneyState(challenge: initial.challenge)
          : null,
      onboarding: context.read<OnboardingRepository>(),
      characters: context.read<CharacterRepository>(),
      school: context.read<SchoolProgressRepository>(),
      lessons: context.read<LessonRepository>(),
      speedruns: context.read<SpeedrunRepository>(),
      language: _language(context),
    );

/// O idioma do app, lido no `builder` da rota (no `create` de um provider não
/// se pode ouvir o `Localizations`).
/// O relógio da partida às cegas (`?white=` e `?black=`). Nulo sem eles.
ClockConfig? _blindClock(Map<String, String> query) {
  final white = TimeControl.tryParse(query['white']);
  final black = TimeControl.tryParse(query['black']);
  if (white == null || black == null) return null;
  return ClockConfig(white: white, black: black);
}

/// Há aula de final liberada (T83 B1): as telas que recomendam o curso
/// esperam esta resposta.
Future<bool> Function() _courseAvailable(BuildContext context) =>
    CourseAvailability(context.read<EndgameLessonRepository>().trail).call;

String _language(BuildContext context) =>
    Localizations.localeOf(context).languageCode;

SpeedrunCubit _speedrunCubit(BuildContext context) => SpeedrunCubit(
  journey: context.read<JourneyRepository>(),
  speedruns: context.read<SpeedrunRepository>(),
  games: context.read<OngoingGameRepository>(),
  now: context.read<Now>(),
  settings: context.read<SettingsRepository>(),
  characters: context.read<CharacterRepository>(),
  profile: context.read<ProfileRepository>(),
  rating: context.read<RatingRepository>(),
);

/// Uma tela ligada a "Seu nível", com o `LevelCubit` dela no `extra`. Sem ele
/// (o app reaberto nesse endereço), volta para "Seu nível".
GoRoute _levelPart(String name, String path, Widget screen) => _route(
  name: name,
  path: path,
  redirect: (context, state) => state.extra is LevelCubit ? null : Routes.level,
  builder: (context, state) =>
      BlocProvider.value(value: state.extra! as LevelCubit, child: screen),
);

/// Para onde a atualização obrigatória manda quem está em [location]: nulo
/// fica onde está.
String? updateRedirect(String location, {bool Function()? required}) {
  final blocked = required?.call() ?? false;
  final here = location == Routes.updateRequired;
  if (blocked && !here) return Routes.updateRequired;
  if (!blocked && here) return Routes.home;
  return null;
}

/// O `GoRoute` padrão do app (transição, escopo da lição do treino), para as
/// frentes registrarem as telas novas em `frentes/`.
GoRoute appRoute({
  required String name,
  required String path,
  required GoRouterWidgetBuilder builder,
  GoRouterRedirect? redirect,
  List<RouteBase> routes = const [],
  bool fade = false,
  bool sharedAxis = false,
  bool eixoX = false,
}) => _route(
  name: name,
  path: path,
  builder: builder,
  redirect: redirect,
  routes: routes,
  fade: fade,
  sharedAxis: sharedAxis,
  eixoX: eixoX,
);

/// Uma rota com página Material (com a transição do tema). O go_router 18
/// procura o `MaterialApp` do pacote `material_ui` e não reconhece o do
/// Flutter: sem isto, as páginas ficariam sem transição nenhuma.
///
/// Com [fade], a tela só aparece (e some) num fade, e a de baixo fica parada:
/// é a partida, em que o tabuleiro da tela de antes chega voando até o
/// centro e o resto aparece em volta dele.
GoRoute _route({
  required String name,
  required String path,
  required GoRouterWidgetBuilder builder,
  GoRouterRedirect? redirect,
  String? Function(GoRouterState)? lessonScopeId,
  List<RouteBase> routes = const [],
  bool fade = false,
  bool sharedAxis = false,
  bool eixoX = false,
}) => GoRoute(
  name: name,
  path: path,
  redirect: redirect,
  pageBuilder: (context, state) {
    Widget buildChild() => scopeTrainingLesson(
      context,
      lessonScopeId == null
          ? state.pathParameters['lesson']
          : lessonScopeId(state),
      (scoped) => builder(scoped, state),
    );
    // H-ANI-03: os passos da Conta e da Meta deslizam no eixo X.
    if (eixoX) {
      return PaginaEixoX<void>(
        context: context,
        key: state.pageKey,
        child: buildChild(),
      );
    }
    if (sharedAxis) {
      final duration = AppMotion.of(context).screen;
      return CustomTransitionPage<void>(
        key: state.pageKey,
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            SharedAxisTransition(
              animation: animation,
              secondaryAnimation: secondaryAnimation,
              transitionType: SharedAxisTransitionType.scaled,
              child: child,
            ),
        child: buildChild(),
      );
    }
    // H-ANI-04: a aula aberta pelo cartão da Escola cresce dele.
    final doCartao = paginaQueAbre(context, state, buildChild());
    if (doCartao != null) return doCartao;
    if (!fade && state.extra is! TrainingLaunch) {
      return MaterialPage<void>(key: state.pageKey, child: buildChild());
    }
    // H-ANI-02: a lição aberta do Início recebe o tabuleiro do cartão.
    if (state.extra case TrainingLaunch(lessonPreview: _?)) {
      return PaginaComTabuleiro<void>(
        context: context,
        key: state.pageKey,
        child: buildChild(),
      );
    }
    return gamePage(context, state, buildChild());
  },
  routes: routes,
);

TrainingLaunch? _trainingLaunch(GoRouterState state) =>
    state.extra is TrainingLaunch ? state.extra as TrainingLaunch : null;

String? _trainingTitle(GoRouterState state) =>
    _trainingLaunch(state)?.title ??
    switch (AbreDoCartao.licaoDe(state.extra)) {
      final TrainingLesson lesson => lesson.title,
      _ => null,
    };

Future<bool> Function()? _trainingGoalDone(
  BuildContext context,
  GoRouterState state,
) {
  final link = TrainingGoalReturn.from(state);
  return link == null ? null : () => link.done(context);
}

VoidCallback? _trainingNextGoal(BuildContext context, GoRouterState state) {
  final link = TrainingGoalReturn.from(state);
  return link == null
      ? null
      : () async {
          try {
            await link.next(context);
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(context.l10n.trainingExerciseSaveError)),
              );
            }
          }
        };
}

/// A página da partida: só um fade, com a tela de baixo parada. O tabuleiro
/// da tela de antes (com a marca de `gameBoardTag`) voa até o centro dela, e
/// o resto aparece em volta.
Page<void> gamePage(BuildContext context, GoRouterState state, Widget child) {
  final duration = AppMotion.of(context).screen;
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(
          opacity: animation.drive(CurveTween(curve: AppMotion.enter)),
          child: child,
        ),
    child: child,
  );
}

ConclusionCubit _conclusionCubit(BuildContext context) => ConclusionCubit(
  progress: context.read<ProgressRepository>(),
  rating: context.read<RatingRepository>(),
  achievements: context.read<AchievementsRepository>(),
  journey: context.read<JourneyRepository>(),
  speedruns: context.read<SpeedrunRepository>(),
  positions: context.read<PositionsRepository>(),
  characters: context.read<CharacterRepository>(),
  now: context.read<Now>(),
  onboarding: context.read<OnboardingRepository>(),
  pending: context.read<ConclusionRepository>(),
  analysis: context.read<AnalysisRepository>(),
  reviews: context.read<GameReviewRepository>(),
  opponent: context.read<OpponentRepository>(),
  profile: context.read<ProfileRepository>(),
);

/// O filtro pedido na rota das aulas de finais: "Todos" (true), "Para você"
/// (false) ou nenhum (o gravado).
bool? _endgamesFilter(GoRouterState state) =>
    switch (state.uri.queryParameters['filter']) {
      'all' => true,
      'forYou' => false,
      _ => null,
    };

void _openLearningAnalysis(BuildContext context) {
  final launch = context.read<LessonScriptCubit>().analysisLaunch;
  if (GameRules.fromFen(launch.fen) == null) return;
  context.push(
    Routes.learningAnalysisAt(
      launch.fen,
      moves: launch.moves,
      orientation: launch.orientation.name,
    ),
  );
}
