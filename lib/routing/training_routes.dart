import 'training_lesson_scope.dart';
import 'abre_do_cartao.dart';
import '../data/repositories/activity/activity_repository.dart';
import '../data/repositories/placement/placement_repository.dart';
import '../data/repositories/school/school_progress_repository.dart';

import 'dart:async';

import '../domain/models/load_failure.dart';
import '../data/repositories/diagnostics/failure_report_repository.dart';
import '../ui/core/widgets/skeleton.dart';
import '../ui/course_guide/widgets/training_load_error.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../config/dependencies.dart';
import '../data/repositories/characters/character_repository.dart';
import '../data/repositories/endgames/endgame_progress_repository.dart';
import '../data/repositories/training/training_history_source.dart';
import '../data/repositories/training/course_download_repository.dart';
import '../data/repositories/push/push_repository.dart';
import 'frentes/d1_routes.dart' show showLessonEndSteps;
import 'frentes/d3_routes.dart' show D3Paths;
import '../data/repositories/training/course_training_repository.dart'
    as course_training;
import '../domain/models/training/day_goals.dart';
import '../domain/models/analytics_event.dart';
import '../domain/models/character.dart';
import '../domain/models/training/training_content.dart';
import '../domain/models/training/training_course.dart';
import '../domain/models/training/training_course_config.dart';
import '../domain/use_cases/now.dart';
import '../domain/use_cases/training/needs_opening_profile.dart';
import '../ui/training_profile/widgets/training_profile_screen.dart';
import '../ui/training_profile/widgets/training_profile_why_screen.dart';
import '../ui/core/widgets/reload_on_return.dart';
import '../ui/core/analytics/analytics_context.dart';
import '../ui/core/l10n/l10n.dart';
import '../ui/core/keys/training_keys.dart';
import '../ui/course_entry/widgets/course_entry_gate.dart';
import '../ui/course_preview/widgets/course_details_screen.dart';
import '../ui/course_entry/widgets/course_content_session.dart';
import '../ui/core/motion/tabuleiro_hero.dart';
import '../ui/core/motion/transicao_eixo_x.dart';
import '../ui/course_guide/view_models/course_guide_cubit.dart';
import '../ui/course_guide/view_models/training_plan_cubit.dart';
import '../ui/course_guide/widgets/course_chapter_screen.dart';
import '../ui/course_guide/widgets/course_guide_screen.dart';
import '../ui/course_guide/widgets/training_goals_tab.dart';
import '../ui/course_guide/widgets/training_plan_screen.dart';
import '../ui/course_guide/widgets/training_progress_tab.dart';
import '../ui/reminders/view_models/reminders_cubit.dart';
import '../ui/training_exercise/widgets/training_exercise_screen.dart';
import '../ui/training_opening/widgets/training_opening_screen.dart';
import '../ui/training_opening/widgets/training_opening_progress_screen.dart';
import '../ui/training_progress/widgets/training_theme_screen.dart';
import '../ui/training_help/widgets/training_help_screen.dart';
import '../ui/training_help/widgets/training_tour.dart';
import '../domain/use_cases/training/goal/goal_actions.dart';
import '../domain/use_cases/training/goal/goal_dates.dart';
import 'routes.dart';
import '../ui/lesson_ad/widgets/lesson_entry.dart';
import '../ui/pilares_sale/widgets/pilares_demo_tabs.dart';
import '../ui/coach_your_game/widgets/coach_goals_highlight.dart';
import '../ui/core/keys/purchase_keys.dart';
import 'route_names.dart';
import 'training_launch.dart';
import 'training_goal_destination.dart';

TrainingCourseConfig _config(GoRouterState state) =>
    TrainingCourseConfig.fromName(state.pathParameters['course']!)!;

/// Both variants share this route tree and all guide screens.
GoRoute trainingRoute() => GoRoute(
  name: RouteNames.trainingGuide,
  path: '/training/:course',
  redirect: (context, state) =>
      activeTrainingCourses.any(
        (c) => c.course.name == state.pathParameters['course'],
      )
      ? null
      : Routes.settings,
  builder: (context, state) => _guide(
    const _Guide(),
    config: _config(state),
    origin: state.uri.queryParameters['origem'] == 'home' ? 'home' : 'toque',
    initialTab: switch (state.uri.queryParameters['aba']) {
      'goals' => CourseGuideTab.goals,
      'catalog' => CourseGuideTab.catalog,
      _ => null,
    },
  ),
  routes: [
    GoRoute(
      name: RouteNames.trainingProfile,
      path: 'profile',
      builder: (context, state) => _guide(
        _Profile(startPart: state.uri.queryParameters['part']),
        config: _config(state),
      ),
      routes: [
        GoRoute(
          name: RouteNames.trainingProfileWhy,
          path: 'why',
          builder: (context, state) => TrainingProfileWhyScreen(
            openingName: state.uri.queryParameters['name'] ?? '',
            onClose: () => _back(context),
          ),
        ),
        GoRoute(
          name: RouteNames.trainingProfileWhyLondon,
          path: 'why-london',
          builder: (context, state) =>
              TrainingProfileWhyScreen(onClose: () => _back(context)),
        ),
      ],
    ),
    GoRoute(
      name: RouteNames.trainingContent,
      path: 'content/:chapter',
      pageBuilder: (context, state) {
        final child = state.uri.queryParameters['destination'] == null
            ? trainingLoadError(context, LoadFailure.notFound, () {})
            : CourseEntryGate(
                config: _config(state),
                chapterId: state.pathParameters['chapter'] == 'entry'
                    ? null
                    : state.pathParameters['chapter'],
                title: state.uri.queryParameters['title'],
                // O extra segue inteiro: a aula também cresce do cartão.
                child: _DownloadedLesson(
                  destination: state.uri.queryParameters['destination']!,
                  lesson: state.extra,
                ),
              );
        return paginaQueAbre(context, state, child) ??
            MaterialPage<void>(key: state.pageKey, child: child);
      },
    ),
    GoRoute(
      name: RouteNames.trainingHelp,
      path: 'help',
      builder: (context, state) => TrainingHelpScreen(
        onBack: () => _back(context),
        onTour: () => context.push(
          '${Routes.training(_config(state).course.name)}/tour?help=1',
        ),
        footer: _config(state).course == TrainingCourse.pilares
            ? const CourseAboutTile()
            : null,
      ),
    ),
    GoRoute(
      name: RouteNames.trainingTour,
      path: 'tour',
      builder: (context, state) => _guide(
        _Guide(tour: true, fromHelp: state.uri.queryParameters['help'] == '1'),
        config: _config(state),
      ),
    ),
    GoRoute(
      name: RouteNames.trainingTheme,
      path: 'theme/:theme',
      builder: (context, state) => _guide(
        _Guide(theme: state.pathParameters['theme']),
        config: _config(state),
      ),
    ),
    GoRoute(
      name: RouteNames.trainingOpenings,
      path: 'openings',
      builder: (context, state) => _guide(
        const _Guide(openings: true),
        config: _config(state),
        initialTab: CourseGuideTab.goals,
      ),
    ),
    GoRoute(
      name: RouteNames.trainingOpeningProgress,
      path: 'opening-progress',
      builder: (context, state) => _guide(
        const _Guide(openingProgress: true),
        config: _config(state),
        initialTab: CourseGuideTab.stats,
      ),
    ),
    GoRoute(
      name: RouteNames.trainingOpening,
      path: 'opening/:theme',
      pageBuilder: (context, state) => _destinationPage(
        context,
        state,
        CourseEntryGate(
          config: _config(state),
          child: _ExerciseDestination(
            config: _config(state),
            theme: state.pathParameters['theme']!,
            opening: true,
            partId: state.uri.queryParameters['part'],
            fromList:
                state.uri.queryParameters['part'] != null ||
                state.uri.queryParameters['list'] == '1' ||
                state.uri.queryParameters['home'] == '1',
            launch: state.extra is TrainingLaunch
                ? state.extra as TrainingLaunch
                : null,
          ),
        ),
      ),
    ),
    GoRoute(
      name: RouteNames.trainingExercise,
      path: 'exercise/:theme',
      pageBuilder: (context, state) => _destinationPage(
        context,
        state,
        CourseEntryGate(
          config: _config(state),
          chapterId: RegExp(r'^(pilares\.c\d+)\.')
              .firstMatch(state.pathParameters['theme']!)
              ?.group(1),
          child: _ExerciseDestination(
            config: _config(state),
            theme: state.pathParameters['theme']!,
            goalKey: state.uri.queryParameters['goal'],
            practiceExerciseId: state.uri.queryParameters['practice'],
            launch: state.extra is TrainingLaunch
                ? state.extra as TrainingLaunch
                : null,
          ),
        ),
      ),
    ),
    GoRoute(
      name: RouteNames.trainingPlan,
      path: 'plan',
      // H-ANI-03: o plano é um passo da Meta e desliza no eixo X.
      pageBuilder: (context, state) => PaginaEixoX<void>(
        context: context,
        key: state.pageKey,
        child: Builder(builder: (context) => _plan(context, state)),
      ),
    ),
    GoRoute(
      name: RouteNames.trainingChapter,
      path: 'chapter/:chapter',
      builder: (context, state) => _guide(
        Builder(
          builder: (context) => ReloadOnReturn(
            onReturn: () => context.read<CourseGuideCubit>().load(),
            child: CourseChapterScreen(
              chapter: state.pathParameters['chapter']!,
              onBack: () => _back(context),
              onLesson: (lesson) => _lesson(context, lesson),
            ),
          ),
        ),
        config: _config(state),
      ),
    ),
  ],
);

/// A tela do plano (tempo por dia e dias da semana), com o cubit dela.
Widget _plan(BuildContext context, GoRouterState state) {
  final flow = state.uri.queryParameters['flow'] == '1';
  final replanAfter = state.uri.queryParameters['replan'] == '1';
  final date = state.uri.queryParameters['date'];
  final now = context.read<Now>();
  final repository = context.read<course_training.TrainingRepository>();
  return BlocProvider(
    create: (_) => TrainingPlanCubit(
      repository: repository,
      config: _config(state),
      now: now,
      push: context.read<PushRepository>(),
      analytics: context.analytics,
      trainingAnalytics: context.trainingAnalytics,
      afterSave: (_) async {
        if (replanAfter) {
          final config = _config(state);
          final resources = await repository.resources(config.course);
          final today = trainingGoalToday(now());
          await repository.update(
            config.course,
            (s) => replan(s, resources, today),
          );
        }
        if (context.mounted) {
          await context.read<RemindersCubit>().refresh();
        }
      },
      beforeLoad: () =>
          context.read<TrainingHistorySource>().bootstrap(_config(state)),
    )..load(),
    child: TrainingPlanScreen(
      flow: flow,
      tournamentDate: date,
      today: date == null ? null : trainingGoalToday(now()),
      onBack: () => _back(context),
      onSaved: () => flow
          ? context.pushNamed(
              RouteNames.trainingDiagnostic,
              pathParameters: {'course': _config(state).course.name},
            )
          : _back(context),
    ),
  );
}

Widget _guide(
  Widget child, {
  required TrainingCourseConfig config,
  String origin = 'toque',
  CourseGuideTab? initialTab,
}) => CourseEntryGate(
  config: config,
  child: BlocProvider(
    create: (context) {
      final cubit = CourseGuideCubit(
        repository: context.read<course_training.TrainingRepository>(),
        characters: context.read<CharacterRepository>(),
        testLessons: trainingTestRepository(context, config.indexSource),
        testProgress: context.read<EndgameProgressRepository>(),
        placement: context.read<PlacementRepository>(),
        schoolProgress: context.read<SchoolProgressRepository>(),
        activity: context.read<ActivityRepository>(),
        beforeLoad: () async {
          final history = context.read<TrainingHistorySource>();
          final repository = context.read<course_training.TrainingRepository>();
          await history.bootstrap(config);
          if (initialTab != null) {
            await repository.update(
              config.course,
              (s) => s.copyWith(tab: initialTab),
            );
          }
        },
        config: config,
        now: context.read<Now>(),
        analytics: context.analytics,
        trainingAnalytics: context.trainingAnalytics,
        beforeOpeningProfileLoad: () =>
            context.read<CourseDownloadRepository>().prepare(config),
      );
      unawaited(cubit.load().then((_) => cubit.announceTab(origin: origin)));
      return cubit;
    },
    child: child,
  ),
);

void _back(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(
      Routes.training(GoRouterState.of(context).pathParameters['course']!),
    );
  }
}

Future<void> _closeOpenings(BuildContext context) async {
  final saved = await context.read<CourseGuideCubit>().selectTab(
    CourseGuideTab.goals,
    origin: 'voltar',
  );
  if (saved && context.mounted) _back(context);
}

void _lesson(
  BuildContext context,
  TrainingLesson lesson, {
  String origin = 'treino_guia',
  bool replace = false,
}) {
  if (LessonEntry.isLocked(context, lesson.groupId)) {
    unawaited(
      LessonEntry.openChapter(
        context,
        chapterId: lesson.groupId,
        chapterTitle: lesson.group,
      ),
    );
    return;
  }
  final guide = context.read<CourseGuideCubit>();
  if (needsOpeningProfile(
    guide.state.training!,
    guide.state.resources!,
    lesson,
  )) {
    context.push(
      Uri(
        path: '${Routes.training(guide.config.course.name)}/profile',
        queryParameters: {'part': lesson.partId},
      ).toString(),
    );
    return;
  }
  final lessons =
      guide.state.resources?.lessons.where((l) => l.visible).toList() ??
      const <TrainingLesson>[];
  final group = lessons.where((l) => l.groupId == lesson.groupId).toList();
  if (group.lastOrNull?.id == lesson.id) {
    final chapters = lessons.map((l) => l.groupId).toSet().toList();
    final index = chapters.indexOf(lesson.groupId);
    if (index >= 0 && index + 1 < chapters.length) {
      unawaited(
        context
            .read<CourseDownloadRepository>()
            .refresh(guide.config, chapterId: chapters[index + 1])
            .catchError((Object _) {}),
      );
    }
    context.read<CourseDownloadRepository>().prefetchNextVoice(lesson.groupId);
  }
  final destination = Uri(
    path:
        '${Routes.training(context.read<CourseGuideCubit>().config.course.name)}/content/${lesson.groupId.isEmpty ? 'entry' : lesson.groupId}',
    queryParameters: {
      'destination': trainingLessonDestination(lesson, origin: origin),
      'title': lesson.title,
    },
  ).toString();
  // Anúncio só na entrada da lição, nunca dentro dela (H-LIC-15).
  unawaited(
    LessonEntry.open(
      context,
      lessonId: lesson.id,
      lessonTitle: lesson.title,
      open: () {
        // H-ANI-04: na Escola a aula cresce do cartão tocado.
        final extra = guide.config.course == TrainingCourse.escola && !replace
            ? AbreDoCartao(id: AbreDoCartao.daAula(lesson.id), lesson: lesson)
            : lesson;
        if (replace) {
          context.pushReplacement(destination, extra: extra);
        } else {
          context.push(destination, extra: extra);
        }
      },
    ),
  );
}

class _Profile extends StatelessWidget {
  const _Profile({this.startPart});
  final String? startPart;

  @override
  Widget build(BuildContext context) => TrainingProfileScreen(
    startPart: startPart,
    onBack: () => _back(context),
    onWhyLondon: () => context.push(
      Uri(
        path:
            '${Routes.training(context.read<CourseGuideCubit>().config.course.name)}/profile/why-london',
        queryParameters: {'part': ?startPart},
      ).toString(),
    ),
    onWhyUnavailable: (name) => context.push(
      Uri(
        path:
            '${Routes.training(context.read<CourseGuideCubit>().config.course.name)}/profile/why',
        queryParameters: {'part': ?startPart, 'name': name},
      ).toString(),
    ),
    onChosen: () {
      final cubit = context.read<CourseGuideCubit>();
      final lessons = cubit.state.resources!.lessons.where(
        (lesson) =>
            lesson.kind == TrainingLessonKind.opening &&
            lesson.visible &&
            lesson.published &&
            (lesson.openingProfile == null ||
                lesson.openingProfile == cubit.state.training!.openingProfile),
      );
      final lesson =
          lessons.where((l) => l.partId == startPart).firstOrNull ??
          lessons.where((l) => l.inCourseOrder).firstOrNull;
      if (lesson != null) _lesson(context, lesson, replace: true);
    },
  );
}

/// The full destination is in the URI so the email flow and process recreation
/// can finish the same chapter request without retaining an in-memory callback.
class _DownloadedLesson extends StatefulWidget {
  const _DownloadedLesson({required this.destination, this.lesson});
  final String destination;
  final Object? lesson;
  @override
  State<_DownloadedLesson> createState() => _DownloadedLessonState();
}

class _DownloadedLessonState extends State<_DownloadedLesson> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.pushReplacement(widget.destination, extra: widget.lesson);
      }
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _Guide extends StatelessWidget {
  const _Guide({
    this.theme,
    this.tour = false,
    this.fromHelp = false,
    this.openings = false,
    this.openingProgress = false,
  });
  final String? theme;
  final bool tour, fromHelp, openings, openingProgress;
  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<CourseGuideCubit>();
    final state = cubit.state;
    if (theme != null && !state.loading && !state.failed) {
      final lesson = state.resources?.lessons
          .where((lesson) => lesson.id == theme)
          .firstOrNull;
      if (lesson == null || state.training?.cycles[theme] == null) {
        return trainingLoadError(
          context,
          lesson == null ? LoadFailure.notFound : LoadFailure.unavailable,
          cubit.load,
        );
      }
    }
    final course = cubit.config.course.name;
    void plan() => context.push(Routes.trainingPlan(course));
    Future<void> goal(TrainingGoal goal) async {
      final guide = context.read<CourseGuideCubit>();
      final saved = guide.state.training;
      if (saved == null) return;
      await context.trainingAnalytics?.startGoal(saved, goal);
      if (!context.mounted) return;
      final challenge = trainingChallengeDestination(goal, course: course);
      if (challenge != null) {
        await context.push(challenge);
        return;
      }
      if ([
        GoalKind.lesson,
        GoalKind.extraLesson,
        GoalKind.redo,
      ].contains(goal.kind)) {
        final lesson = context
            .read<CourseGuideCubit>()
            .state
            .resources
            ?.lessons
            .where((l) => l.id == goal.ref)
            .firstOrNull;
        if (lesson != null) _lesson(context, lesson, origin: 'treino_metas');
      }
      if (goal.kind == GoalKind.exercise || goal.kind == GoalKind.reinforce) {
        context.push(
          Uri.parse(Routes.trainingExercise(course, goal.ref))
              .replace(queryParameters: {'goal': goal.key})
              .toString(),
        );
      }
      if (goal.kind == GoalKind.openings) {
        context.push('${Routes.training(course)}/openings');
      }
    }

    final guide = ReloadOnReturn(
      onResume: true,
      onReturn: () async {
        final cubit = context.read<CourseGuideCubit>();
        await cubit.load();
        await cubit.announceTab(origin: 'voltar');
      },
      child: CourseGuideScreen(
        centerTitle: theme != null || openingProgress,
        showHeaderActions: theme == null && !openingProgress,
        onLevelTest: () => context.push(Routes.placement),
        onBack: openings
            ? () => _closeOpenings(context)
            : () => context.canPop()
                  ? context.pop()
                  : context.go(Routes.settings),
        onPlan: plan,
        onWelcomeContinue: plan,
        onHelp: () => context.push('${Routes.training(course)}/help'),
        onLesson: (lesson) => _lesson(context, lesson),
        onDiploma: () => context.push(D3Paths.schoolGraduation),
        onChapter: (chapter) {
          final title = context
              .read<CourseGuideCubit>()
              .state
              .resources
              ?.lessons
              .where((l) => l.groupId == chapter)
              .firstOrNull
              ?.group;
          if (LessonEntry.isLocked(context, chapter)) {
            unawaited(
              LessonEntry.openChapter(
                context,
                chapterId: chapter,
                chapterTitle: title ?? chapter,
              ),
            );
            return;
          }
          context.push(Routes.trainingChapter(course, chapter));
        },
        goalsBuilder: (tab) {
          // Demonstração do Pilares (H-VEN-12): cadeado no que não é lição
          // do Capítulo 1 e a chamada no fim.
          final demo = PilaresDemo.isActive(
            tab,
            tab.read<CourseGuideCubit>().config.course,
          );
          return KeyedSubtree(
            key: openings ? TrainingKeys.openingsScreen : null,
            child: TrainingGoalsTab(
              onGoal: demo
                  ? (g) {
                      tab.analytics.log(
                        AnalyticsEvents.demoInicio(capituloId: '1'),
                      );
                      goal(g);
                    }
                  : goal,
              onPlan: plan,
              onOpening: (id) => context.push(
                '${Routes.trainingOpening(course, id)}${openings ? '?list=1' : ''}',
              ),
              onLockedGoal: demo
                  ? (_) => unawaited(PilaresDemo.openLockedGoal(tab))
                  : null,
              lessonSummary: demo ? tab.l10n.venDemoGoalsLesson : null,
              footer: demo ? const PilaresDemoGoalsCallout() : null,
              // Capítulo 1 concluído na demo: o convite na seção Lição.
              chapterDoneInvite: demo
                  ? PilaresDemoCallout(
                      text: tab.l10n.venDemoGoalsNoLesson,
                      buttonKey: PurchaseKeys.demoGoalsNoLessonLearnMore,
                      origin: 'metas',
                      highlight: 'meta_capitulo_1',
                    )
                  : null,
              // T87: a parte que o Treinador de partidas mandou estudar.
              focus: switch (GoRouterState.of(context)
                  .uri
                  .queryParameters['destaque']) {
                final id? when id.isNotEmpty => CoachGoalsHighlight(
                  lessonId: id,
                  onOpen: (l) => _lesson(context, l, origin: 'treinador'),
                ),
                _ => null,
              },
            ),
          );
        },
        progressBuilder: (tab) => TrainingProgressTab(
          footer:
              PilaresDemo.isActive(
                tab,
                tab.read<CourseGuideCubit>().config.course,
              )
              ? const PilaresDemoStatsCallout()
              : null,
          testScores: context.read<CourseGuideCubit>().state.testScores,
          testProgress: context.read<CourseGuideCubit>().state.testProgress,
          onTest: (id) => context.push(Routes.endgameExercisesIntro(id)),
          onLevelTest: () => context.push(Routes.placement),
          onTheme: (id) => context.push(Routes.trainingTheme(course, id)),
          onOpenings: () =>
              context.push('${Routes.training(course)}/opening-progress'),
        ),
        bodyOverride: openingProgress
            ? TrainingOpeningProgressScreen(
                onLesson: (lesson) => _lesson(context, lesson),
                onTrain: (id, part) => context.push(
                  Uri.parse(Routes.trainingOpening(course, id))
                      .replace(queryParameters: {'part': part})
                      .toString(),
                ),
              )
            : theme == null
            ? null
            : TrainingThemeScreen(
                lessonId: theme!,
                onExercise: (exercise) => context.push(
                  Uri.parse(Routes.trainingExercise(course, theme!))
                      .replace(queryParameters: {'practice': exercise.id})
                      .toString(),
                ),
                onBack: () => _back(context),
                embedded: true,
              ),
        titleOverride: openingProgress
            ? context.l10n.trainingOpeningsTitle
            : theme == null
            ? null
            : context.l10n.trainingThemeTitle,
        onTabChanged: openings || openingProgress || theme != null
            ? (_) => _back(context)
            : null,
      ),
    );
    if (!tour) return guide;
    return TrainingTour(
      child: guide,
      onTab: (tab) => context.read<CourseGuideCubit>().selectTab(tab),
      onClose: () {
        final router = GoRouter.of(context);
        if (router.canPop()) {
          router.pop();
          if (fromHelp && router.canPop()) router.pop();
        } else {
          router.go(Routes.training(course));
        }
      },
    );
  }
}

class _ExerciseDestination extends StatefulWidget {
  const _ExerciseDestination({
    required this.config,
    required this.theme,
    this.goalKey,
    this.practiceExerciseId,
    this.opening = false,
    this.fromList = false,
    this.launch,
    this.partId,
  });
  final String theme;
  final TrainingCourseConfig config;
  final String? goalKey;
  final String? practiceExerciseId;
  final String? partId;
  final bool opening, fromList;
  final TrainingLaunch? launch;
  @override
  State<_ExerciseDestination> createState() => _ExerciseDestinationState();
}

class _ExerciseDestinationState extends State<_ExerciseDestination> {
  bool _finishing = false;
  late final Future<({TrainingGoal goal, String title, Character teacher})?>
  _data;
  ({TrainingGoal goal, String title, Character teacher})? _retryData;
  LoadFailure? _retryFailure;

  Future<void> _retry() async {
    try {
      final data = await _load();
      if (!mounted) return;
      setState(() {
        _retryData = data;
        _retryFailure = data == null ? LoadFailure.unavailable : null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _retryFailure = LoadFailure.of(error);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<({TrainingGoal goal, String title, Character teacher})?>
  _load() async {
    try {
      return await _loadData();
    } on Object catch (error, stack) {
      reportHandledError(error, stack);
      rethrow;
    }
  }

  Future<({TrainingGoal goal, String title, Character teacher})?>
  _loadData() async {
    final repository = context.read<course_training.TrainingRepository>();
    final characterRepository = context.read<CharacterRepository>();
    final config = widget.config;
    final state = await repository.load(config.course);
    final resources = await repository.resources(config.course);
    final characters = await characterRepository.characters();
    final goal = state.day?.goals
        .where(
          (g) => widget.opening
              ? g.kind == GoalKind.openings && g.items.containsKey(widget.theme)
              : (g.kind == GoalKind.exercise || g.kind == GoalKind.reinforce) &&
                    g.ref == widget.theme &&
                    (widget.goalKey == null
                        ? !g.done
                        : g.key == widget.goalKey),
        )
        .firstOrNull;
    final lesson = resources.lessons
        .where((l) => l.id == widget.theme)
        .firstOrNull;
    final teacher = characters
        .where((c) => c.id == Character.masterId)
        .firstOrNull;
    if (lesson == null || teacher == null) return null;
    if (widget.practiceExerciseId != null) {
      final id = widget.practiceExerciseId;
      if (!(state.cycles[widget.theme]?.days.any((d) => d.exerciseId == id) ??
              false) ||
          !(resources.banks[widget.theme]?.any((e) => e.id == id) ?? false)) {
        return null;
      }
      return (
        goal: TrainingGoal(
          kind: GoalKind.exercise,
          ref: widget.theme,
          itemId: id,
        ),
        title: lesson.title,
        teacher: teacher,
      );
    }
    if (goal == null && !(widget.opening && widget.partId != null)) return null;
    return (
      goal: goal ?? TrainingGoal(kind: GoalKind.openings, ref: widget.theme),
      title: lesson.title,
      teacher: teacher,
    );
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final router = GoRouter.of(context);
    if (widget.practiceExerciseId != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(
          Routes.trainingTheme(widget.config.course.name, widget.theme),
        );
      }
      return;
    }
    try {
      final saved = await context
          .read<course_training.TrainingRepository>()
          .update(
            widget.config.course,
            (s) => s.copyWith(tab: CourseGuideTab.goals),
          );
      final title = (await _data)?.title ?? '';
      if (!mounted) return;
      // Meta do dia e oferta da demo antes de voltar (H-LIC-50/51, frente D1).
      final next = await showLessonEndSteps(
        context,
        course: widget.config.course,
        saved: saved,
        lessonId: widget.theme,
        lessonTitle: title,
      );
      if (!mounted) return;
      if (router.canPop()) {
        router.pop();
        if (widget.fromList && router.canPop()) router.pop();
      } else {
        router.go(Routes.training(widget.config.course.name));
      }
      if (next != null) unawaited(router.push<void>(next));
    } catch (_) {
      if (mounted) {
        _finishing = false;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.trainingExerciseSaveError)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => CourseContentSession(
    child: FutureBuilder(
      future: _data,
      initialData: _previewData,
      builder: (context, snapshot) {
        final data = _retryData ?? snapshot.data;
        if (snapshot.connectionState != ConnectionState.done && data == null) {
          return const Scaffold(body: SafeArea(child: SkeletonList()));
        }
        if ((snapshot.hasError && _retryData == null) || data == null) {
          return trainingLoadError(
            context,
            _retryFailure ??
                (snapshot.error == null
                    ? LoadFailure.unavailable
                    : LoadFailure.of(snapshot.error!)),
            _retry,
          );
        }
        if (widget.opening) {
          return TrainingOpeningScreen(
            repository: context.read<course_training.TrainingRepository>(),
            config: widget.config,
            now: context.read<Now>(),
            lessonId: widget.theme,
            teacher: data.teacher,
            onNextGoal: _finish,
            preview: widget.launch?.openingPreview,
            partId: widget.partId,
            onProgress: () => context.push(
              '${Routes.training(widget.config.course.name)}/opening-progress',
            ),
          );
        }
        return TrainingExerciseScreen(
          repository: context.read<course_training.TrainingRepository>(),
          config: widget.config,
          now: context.read<Now>(),
          goalKey: data.goal.key,
          practiceTheme: widget.practiceExerciseId == null
              ? null
              : widget.theme,
          practiceExerciseId: widget.practiceExerciseId,
          title: data.title,
          teacher: data.teacher,
          onNextGoal: _finish,
          onRedoLesson: (id) => context.push(Routes.trainingLesson(id)),
          preview: widget.launch?.exercisePreview,
        );
      },
    ),
  );

  ({TrainingGoal goal, String title, Character teacher})? get _previewData {
    final launch = widget.launch;
    final goal = launch?.exercisePreview?.goal ?? launch?.openingPreview?.goal;
    return launch == null || goal == null
        ? null
        : (goal: goal, title: launch.title, teacher: launch.teacher);
  }
}

Page<void> _destinationPage(
  BuildContext context,
  GoRouterState state,
  Widget child,
) {
  final doCartao = paginaQueAbre(context, state, child);
  if (doCartao != null) return doCartao;
  if (state.extra is! TrainingLaunch) {
    return MaterialPage<void>(key: state.pageKey, child: child);
  }
  // H-ANI-02: o tabuleiro do cartão do Início voa até o da tela.
  return PaginaComTabuleiro<void>(
    context: context,
    key: state.pageKey,
    child: child,
  );
}
