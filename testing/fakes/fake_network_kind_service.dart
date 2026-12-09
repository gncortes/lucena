import 'package:lucena/data/services/network_kind_service.dart';

/// O tipo de rede que o teste escolhe.
class FakeNetworkKindService implements NetworkKindService {
  FakeNetworkKindService([this.kind = NetworkKind.wifi]);

  NetworkKind kind;
  var calls = 0;

  @override
  Future<NetworkKind> current() async {
    calls++;
    return kind;
  }
}
