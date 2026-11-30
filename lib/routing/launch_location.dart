import '../domain/models/challenge_link.dart';
import '../domain/models/endgame_lesson.dart';
import '../domain/models/lesson.dart';
import '../domain/models/star_challenge.dart';
import 'routes.dart';

/// Onde o app abre: no desafio do link que o abriu, na partida ou na aula que estava na tela quando ele foi
/// fechado, no aceite dos Termos que ficou pela metade, ou no início. Aula escondida não reabre: a da Escola sem
/// [showSchool], a de final fora de [visibleEndgameLessons] (nulo: todas).
String launchLocation({
  int? conclusion,
  bool resumeGame = false,
  bool resumeBlind = false,
  SchoolProgress school = const SchoolProgress(),
  EndgameProgress endgames = const EndgameProgress(),
  OpenStarChallenge? stars,
  bool showSchool = true,
  Set<String>? visibleEndgameLessons,
  ChallengeLink? link,
  Uri? uri,
  bool boardControlsOpen = false,
  bool consentPending = false,
  bool videoLessons = false,
}) {
  final lesson = showSchool ? school.ongoing : null;
  final endgameLesson = endgames.ongoing;
  final exercise = endgames.openExercise;
  bool visible(String id) => visibleEndgameLessons?.contains(id) ?? true;
  if (uri != null) {
    final route = Routes.appLink(uri, videoLessons: videoLessons);
    if (route != null) return route;
  }
  if (link != null) return Routes.challenge(link);
  // O app fechou antes do aceite dos Termos da conta nova (H-CON-08).
  if (consentPending) return Routes.accountConsentFrom('home');
  if (conclusion != null) return Routes.conclusion(conclusion);
  if (resumeGame) return Routes.freeBoard;
  if (resumeBlind) return Routes.blind;
  if (boardControlsOpen) return Routes.boardControls;
  if (lesson != null && lesson.open) {
    return Routes.lessonScript(lesson.lessonId, origin: 'continuar');
  }
  if (endgameLesson != null &&
      endgameLesson.open &&
      visible(endgameLesson.lessonId)) {
    // Com a parte: a parte com roteiro vai direto para a tela de roteiro (o
    // redirect da rota), que grava o checkpoint com ela, na etapa em que o
    // aluno saiu.
    final part = endgameLesson.part;
    return Routes.endgameLessonScript(
      endgameLesson.lessonId,
      part: part,
      stage: part == null ? 0 : endgameLesson.step,
      origin: 'continuar',
    );
  }
  if (exercise != null && visible(exercise.$1)) {
    return Routes.endgameExercise(exercise.$1, exercise.$2.exerciseId);
  }
  if (stars != null) {
    return Routes.starChallenge(stars.piece.name, stars.level.name);
  }
  return Routes.home;
}
