/// Um capítulo de um curso, na ordem do curso: as lições publicadas e se o
/// aluno tem direito a ele (alguma lição publicada fora das trancadas).
typedef VoiceChapter = ({String id, List<String> lessons, bool entitled});

/// Que capítulos perdem a voz baixada para poupar o disco, com a preferência
/// "apagar a voz dos concluídos" ligada (desligada, nada sai sozinho): os
/// concluídos e, quando se sabe o capítulo aberto, todos os conhecidos menos
/// ele e o seguinte. O capítulo aberto nunca sai; capítulo que nenhum curso
/// conhece fica como está.
class VoiceChapterRetention {
  const VoiceChapterRetention();

  /// [courses]: os capítulos de cada curso, na ordem do curso; [completed]:
  /// as lições concluídas. Capítulo aberto que nenhum curso conhece (sem a
  /// lista de lições guardada): não se sabe o seguinte, e nada sai.
  Set<String> toRemove({
    required Set<String> installed,
    required List<List<VoiceChapter>> courses,
    required Set<String> completed,
    required bool removeCompleted,
    String? open,
  }) {
    if (!removeCompleted) return const {};
    final known = {
      for (final course in courses)
        for (final c in course) c.id: c,
    };
    if (open != null && !known.containsKey(open)) return const {};
    final keep = <String>{?open, ?next(courses, open)};
    return {
      for (final id in installed)
        if (!keep.contains(id))
          if (known[id] case final chapter?)
            if (open != null || _done(chapter.lessons, completed)) id,
    };
  }

  /// O capítulo seguinte a [open]: o próximo do curso ou, no último, o
  /// primeiro do curso seguinte; só com direito a ele (sem direito, não há
  /// seguinte). Nulo também com [open] desconhecido.
  String? next(List<List<VoiceChapter>> courses, String? open) {
    if (open == null) return null;
    for (var c = 0; c < courses.length; c++) {
      final at = courses[c].indexWhere((x) => x.id == open);
      if (at < 0) continue;
      final candidate = at + 1 < courses[c].length
          ? courses[c][at + 1]
          : c + 1 < courses.length
          ? courses[c + 1].firstOrNull
          : null;
      return candidate != null && candidate.entitled ? candidate.id : null;
    }
    return null;
  }

  static bool _done(List<String> lessons, Set<String> completed) =>
      lessons.isNotEmpty && lessons.every(completed.contains);
}
