import '../../domain/models/network_kind.dart';

export '../../domain/models/network_kind.dart';

/// O tipo de rede em uso agora (Wi-Fi, cabo, dado móvel, sem rede).
abstract interface class NetworkKindService {
  Future<NetworkKind> current();
}

/// Sem pacote de conectividade: o tipo de rede é sempre desconhecido, e a
/// pré-carga da voz do próximo capítulo não corre (decisão do po-produto de
/// 30/11, `docs/fluxos/voz-capitulo.md`).
///
/// A versão com o `connectivity_plus` é um arquivo só
/// (`ConnectivityPlusNetworkKindService`: `Connectivity().checkConnectivity()`
/// → wifi/ethernet/mobile/none) e espera o ok do Gabriel para o pacote novo
/// (permissão `ACCESS_NETWORK_STATE`, sem prompt). Trocar aqui e no
/// `config/dependencies/training.dart`.
class UnknownNetworkKindService implements NetworkKindService {
  const UnknownNetworkKindService();

  @override
  Future<NetworkKind> current() async => NetworkKind.unknown;
}
