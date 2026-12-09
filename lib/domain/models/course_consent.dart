/// O aceite do andamento nos cursos (LGPD art. 7º I e 8º): a pessoa escolhe,
/// no início do curso, se o app envia o andamento dela para medir a qualidade
/// do curso. Guardado com a versão do texto e a data, como prova do aceite.
class CourseConsent {
  const CourseConsent({
    required this.accepted,
    required this.version,
    required this.at,
    this.origin,
  });

  /// A versão do texto do pedido. Mudou a finalidade ou os dados: sobe, e a
  /// pessoa é perguntada de novo.
  static const currentVersion = 1;

  final bool accepted;
  final int version;
  final DateTime at;

  /// Onde a pessoa escolheu: `curso` ou `configuracoes`.
  final String? origin;

  /// Vale só o aceite do texto atual; um aceite antigo pergunta de novo.
  bool get current => version == currentVersion;

  Map<String, Object> toJson() => {
    'aceito': accepted,
    'versao': version,
    'em': at.toUtc().toIso8601String(),
    if (origin != null) 'origem': origin!,
  };

  static CourseConsent? fromJson(Map<String, dynamic> json) {
    final accepted = json['aceito'];
    final version = json['versao'];
    final at = DateTime.tryParse(json['em'] as String? ?? '');
    if (accepted is! bool || version is! int || at == null) return null;
    return CourseConsent(
      accepted: accepted,
      version: version,
      at: at,
      origin: json['origem'] as String?,
    );
  }
}
