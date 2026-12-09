// Dart puro: o flavor vem do mesmo define que o `appFlavor` do Flutter lê
// (services/flavor.dart). O domínio recebe o site por `AppLinks.configure`.
import '../domain/models/app_links.dart';

const String _flavor = String.fromEnvironment('FLUTTER_APP_FLAVOR');

/// O ambiente do build, pelo flavor do Android (`--flavor dev|prod`).
///
/// - `prod`: o app da Play (`com.gncortes.lucena`, projeto lucena-2f4de);
/// - `dev`: local, Patrol e QA (`com.gncortes.lucena.dev`, lucena-dev-gnc).
///
/// Sem flavor (testes, F-Droid), conta como `dev`: nada de produção liga
/// por engano.
enum Ambiente {
  dev,
  prod;

  /// O ambiente deste build. [flavor] existe para o teste.
  static Ambiente atual({String? flavor = _flavor}) =>
      flavor == 'prod' ? prod : dev;

  bool get isProd => this == prod;

  /// O site do ambiente (sem `https://`): os links que o app gera, os App
  /// Links e as páginas do site (Sobre, privacidade, termos). A troca é aqui
  /// e no `appLinkHost` do `android/app/build.gradle.kts`.
  String get siteHost => switch (this) {
    dev => AppLinks.devHost,
    prod => AppLinks.prodHost,
  };
}

/// A região das Cloud Functions do lucena-backend (`REGIAO` em
/// `src/comum/config.ts`). Sem ela o `cloud_functions` chama `us-central1`.
abstract final class FunctionsRegiao {
  static const regiao = 'southamerica-east1';
}

/// O bloco intersticial do AdMob (E1.22). O id de verdade vem do CI
/// (`--dart-define=ADMOB_INTERSTITIAL_ID`, `vars.ADMOB_INTERSTITIAL_ID` no
/// release.yml); o App ID vai no manifest pelo `build.gradle.kts`.
///
/// - `dev`: sempre o bloco de teste do Google (QA e Patrol nunca pedem
///   anúncio de verdade);
/// - `prod`: o id do CI; sem ele, nulo, e o build fica sem anúncio (nunca o
///   de teste em produção).
abstract final class AdMob {
  /// Os ids de teste oficiais do Google (developers.google.com/admob).
  static const testAppId = 'ca-app-pub-3940256099942544~3347511713';
  static const testInterstitialId = 'ca-app-pub-3940256099942544/1033173712';

  static const _define = String.fromEnvironment('ADMOB_INTERSTITIAL_ID');

  /// O bloco que o build usa, ou nulo (sem anúncio). [define] e [ambiente]
  /// existem para o teste.
  static String? interstitialId({String define = _define, Ambiente? ambiente}) {
    if (!(ambiente ?? Ambiente.atual()).isProd) return testInterstitialId;
    final id = define.trim();
    return id.isEmpty || id == testInterstitialId ? null : id;
  }
}

/// O Firebase Emulator Suite para o QA (`--dart-define=FIREBASE_EMULADOR=true`),
/// desligado por padrão e nunca no `prod`. O emulador Android enxerga o
/// computador em [host]. As portas são as do `firebase.json`. O app usa o
/// Auth, o Firestore e as Functions chamáveis do Treinador e a `liberarVoz`
/// ([functionsPort], ver [VozLocal]); as outras Functions do emulador reagem
/// ao Firestore dele.
abstract final class FirebaseEmulador {
  static const host = '10.0.2.2';
  // Outra porta só quando duas frentes sobem o Emulator Suite ao mesmo tempo
  // (`--dart-define=FIREBASE_EMULADOR_AUTH=9199`, e assim por diante).
  static const authPort = int.fromEnvironment(
    'FIREBASE_EMULADOR_AUTH',
    defaultValue: 9099,
  );
  static const firestorePort = int.fromEnvironment(
    'FIREBASE_EMULADOR_FIRESTORE',
    defaultValue: 8085,
  );
  static const functionsPort = int.fromEnvironment(
    'FIREBASE_EMULADOR_FUNCTIONS',
    defaultValue: 5001,
  );

  /// Se o build aponta para o emulador. [define] e [ambiente] existem para o
  /// teste.
  static bool ligado({
    bool define = const bool.fromEnvironment('FIREBASE_EMULADOR'),
    Ambiente? ambiente,
  }) => define && !(ambiente ?? Ambiente.atual()).isProd;
}

/// A voz das aulas pelo emulador (`--dart-define=VOZ_LOCAL=true`): a
/// `liberarVoz` vai para as Functions do [FirebaseEmulador] (que devolvem as
/// URLs do servidor local do `publicar_voz.py --local`, sem Cloudflare).
/// Também liga com o emulador inteiro. Nunca no `prod`. [define],
/// [emulador] e [ambiente] existem para o teste.
abstract final class VozLocal {
  static bool ligada({
    bool define = const bool.fromEnvironment('VOZ_LOCAL'),
    bool? emulador,
    Ambiente? ambiente,
  }) =>
      (define || (emulador ?? FirebaseEmulador.ligado(ambiente: ambiente))) &&
      !(ambiente ?? Ambiente.atual()).isProd;
}
