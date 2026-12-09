import 'package:cloud_functions/cloud_functions.dart';

import '../voice_release_service.dart';

/// A `onCall` `liberarVoz({capitulo, idioma, voz})` do lucena-backend
/// (contrato voz-r2): confere a conta e o direito ao curso e devolve as URLs
/// pré-assinadas do manifesto e dos pacotes. [functions] é lido na primeira
/// chamada (o emulador já ligado, ver `VozLocal`).
class FirebaseVoiceReleaseSource implements VoiceReleaseSource {
  FirebaseVoiceReleaseSource(this._functions);

  final FirebaseFunctions Function() _functions;
  late final _call = _functions().httpsCallable(
    'liberarVoz',
    options: HttpsCallableOptions(timeout: const Duration(seconds: 30)),
  );

  @override
  Future<VoiceRelease> release({
    required String chapter,
    required String language,
    required String voice,
  }) async {
    final Object? data;
    try {
      data = (await _call.call<Object?>({
        'capitulo': chapter,
        'idioma': language,
        'voz': voice,
      })).data;
    } on FirebaseFunctionsException catch (error) {
      throw VoicePackException(switch (error.code) {
        'permission-denied' || 'unauthenticated' => 'denied',
        'not-found' || 'invalid-argument' => 'unavailable',
        _ => 'network',
      });
    } on Object {
      throw const VoicePackException('network');
    }
    return parseVoiceRelease(data);
  }
}
