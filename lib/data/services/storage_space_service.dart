import 'package:flutter/services.dart';

/// O espaço livre no disco de uma pasta, em bytes; nulo quando não se sabe
/// (fora do Android, canal sem resposta): quem pergunta segue sem a checagem.
class StorageSpaceService {
  const StorageSpaceService();

  static const _channel = MethodChannel('lucena/storage');

  Future<int?> freeBytes(String path) async {
    try {
      final free = await _channel.invokeMethod<int>('freeBytes', {
        'path': path,
      });
      return free;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
