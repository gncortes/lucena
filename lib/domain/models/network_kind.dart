/// O tipo de rede em uso agora: decide se a voz do próximo capítulo baixa
/// sozinha (só em [wifi] ou [ethernet]; contrato voz-r2, "App").
enum NetworkKind {
  wifi,
  ethernet,
  mobile,
  none,

  /// Não se sabe (sem o pacote de conectividade): conta como dado móvel.
  unknown;

  /// Rede sem custo por MB: a pré-carga pode correr.
  bool get unmetered => this == wifi || this == ethernet;
}
