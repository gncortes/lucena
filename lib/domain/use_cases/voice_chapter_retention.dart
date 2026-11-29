/// Que capítulos perdem a voz baixada para poupar o disco, com a preferência
/// "apagar a voz dos concluídos" ligada (desligada, nada sai sozinho): os
/// concluídos e, quando se sabe o capítulo aberto, todos os conhecidos menos
/// ele e o seguinte. O capítulo aberto nunca sai; capítulo que nenhum curso
/// conhece fica como está.
class VoiceChapterRetention {
  const VoiceChapterRetention();

  /// [chapters]: os capítulos de cada curso, na ordem do curso, com as lições
  /// publicadas de cada um; [completed]: as lições concluídas.
  Set<String> toRemove({
    required Set<String> installed,
    required List<({String id, List<String> lessons})> chapters,
    required Set<String> completed,
    required bool removeCompleted,
    String? open,
  }) {
    if (!removeCompleted) return const {};
    final known = {for (final c in chapters) c.id: c};
    final keep = <String>{?open};
    if (open != null) {
      final at = chapters.indexWhere((c) => c.id == open);
      if (at >= 0 && at + 1 < chapters.length) keep.add(chapters[at + 1].id);
    }
    return {
      for (final id in installed)
        if (!keep.contains(id))
          if (known[id] case final chapter?)
            if (open != null || _done(chapter.lessons, completed)) id,
    };
  }

  static bool _done(List<String> lessons, Set<String> completed) =>
      lessons.isNotEmpty && lessons.every(completed.contains);
}
