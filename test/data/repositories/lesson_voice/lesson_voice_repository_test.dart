import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lucena/data/repositories/lesson_voice/lesson_voice_repository.dart';
import 'package:lucena/data/repositories/lesson_voice/lesson_voice_repository_downloaded.dart';
import 'package:lucena/data/services/preferences_service.dart';
import 'package:lucena/data/services/voice_pack_service.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../../../testing/fakes/fake_voice_release.dart';

const _a = '0123456789abcdef';
const _b = 'fedcba9876543210';
const _c = '00000000000000c0';
const _shared = '5555555555555555';

String _audio(String key) => 'audio/pt/viktor/$key.opus';

/// O capítulo `c1` com duas lições: `c1.a` (falas a e b no mesmo pacote) e
/// `c1.b` (fala c).
Map<String, Map<String, List<int>>> _c1({List<int> c = const [7, 8]}) => {
  'c1.a': {
    _a: [1, 2, 3],
    _b: [4, 5, 6],
  },
  'c1.b': {_c: c},
};

void main() {
  late Directory dir;
  late FakeVoiceServer server;
  late Map<String, String> packUrl;

  VoicePackService service({Future<int?> Function(String path)? freeBytes}) =>
      VoicePackService(
        source: server,
        objects: server,
        directory: () async => dir,
        freeBytes: freeBytes,
      );

  DownloadedLessonVoiceRepository repository({
    bool configured = true,
    Future<int?> Function(String path)? freeBytes,
  }) => DownloadedLessonVoiceRepository(
    configured ? service(freeBytes: freeBytes) : null,
    PreferencesService(),
    language: () async => 'pt',
  );

  File line(String key) => File('${dir.path}/voz/fala/pt/viktor/$key.opus');
  File marker(String chapter) =>
      File('${dir.path}/voz/capitulos/pt.viktor.$chapter.json');

  setUp(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    dir = await Directory.systemTemp.createTemp('voz-');
    server = FakeVoiceServer();
    packUrl = server.publish('c1', _c1());
  });

  tearDown(() => dir.delete(recursive: true));

  test('Vídeo 10: capítulo sem a voz baixada fica "Sem áudio"', () async {
    final repo = repository();
    expect(await repo.state('c1'), const VoicePackMissing());
    expect(await repo.audioFile('c1', _audio(_a)), isNull);
  });

  test('baixar a voz corta o pacote de cada lição em falas conferidas, '
      'apaga o pacote e grava a marca', () async {
    final repo = repository();
    final states = <VoicePackState>[];
    final sub = repo.watch('c1').listen(states.add);
    await pumpEventQueue();
    expect(await repo.download('c1'), const VoicePackReady());
    await pumpEventQueue();
    await sub.cancel();
    expect(states, [
      const VoicePackMissing(),
      const VoicePackDownloading(0, 2),
      const VoicePackDownloading(1, 2),
      const VoicePackDownloading(2, 2),
      const VoicePackReady(),
    ]);
    expect(
      await File((await repo.audioFile('c1', _audio(_a)))!).readAsBytes(),
      [1, 2, 3],
    );
    expect(await line(_b).readAsBytes(), [4, 5, 6]);
    expect(await line(_c).readAsBytes(), [7, 8]);
    expect(marker('c1').existsSync(), isTrue);
    expect(File('${marker('c1').path}.pendente').existsSync(), isFalse);
    expect(Directory('${dir.path}/voz/pacotes').listSync(), isEmpty);
    // Reabrir o app: a voz continua lá, sem rede.
    server.releaseFailure = 'network';
    expect(await repository().state('c1'), const VoicePackReady());
  });

  test('os tempos da fala vêm de `palavras` como [ini, fim, texto]', () async {
    final repo = repository();
    await repo.download('c1');
    final clip = (await repo.clips('c1'))[_a]!;
    expect(clip.length, const Duration(milliseconds: 1003));
    expect(clip.words.map((w) => w.text), ['Fala', _a]);
    expect(clip.words.last.from, const Duration(milliseconds: 300));
    expect(clip.words.last.to, const Duration(milliseconds: 700));
  });

  test('fala sem a chave no manifesto fica sem áudio, sem falhar o '
      'capítulo', () async {
    final repo = repository();
    await repo.download('c1');
    expect(await repo.audioFile('c1', _audio('abababababababab')), isNull);
    expect(await repo.state('c1'), const VoicePackReady());
  });

  test(
    'pacote com hash errado não grava nada e falha como corrompido',
    () async {
      server.objects[packUrl['c1.a']!]![0] = 9;
      final repo = repository();
      expect(
        await repo.download('c1'),
        const VoicePackFailed(VoicePackFailure.corrupt),
      );
      expect(line(_a).existsSync(), isFalse);
      expect(await repo.state('c1'), isNot(const VoicePackReady()));
    },
  );

  test('fala com hash errado não é gravada', () async {
    server.publish('c1', _c1(), lineSha: {_b: 'f' * 64});
    expect(
      await repository().download('c1'),
      const VoicePackFailed(VoicePackFailure.corrupt),
    );
    expect(line(_b).existsSync(), isFalse);
    expect(marker('c1').existsSync(), isFalse);
  });

  test('manifesto de outro capítulo é recusado', () async {
    server.publish('c2', _c1());
    final other = await server.release(
      chapter: 'c2',
      language: 'pt',
      voice: 'viktor',
    );
    server.objects[(await server.release(
          chapter: 'c1',
          language: 'pt',
          voice: 'viktor',
        )).manifest.url] =
        server.objects[other.manifest.url]!;
    expect(
      await repository().download('c1'),
      const VoicePackFailed(VoicePackFailure.corrupt),
    );
  });

  test('Vídeo 11: sem internet falha com nova tentativa possível', () async {
    server.releaseFailure = 'network';
    final repo = repository();
    expect(
      await repo.download('c1'),
      const VoicePackFailed(VoicePackFailure.network),
    );
    expect(
      await repo.state('c1'),
      const VoicePackFailed(VoicePackFailure.network),
    );
    server.releaseFailure = null;
    expect(await repo.download('c1'), const VoicePackReady());
  });

  test('retomada: interrompido na segunda lição, a nova tentativa (mesmo '
      'depois de reabrir o app) baixa só o pacote que faltou', () async {
    server.failing.add(packUrl['c1.b']!);
    expect(
      await repository().download('c1'),
      const VoicePackFailed(VoicePackFailure.network),
    );
    expect(line(_a).existsSync(), isTrue);
    // Reabrir o app: a coleta do início não apaga as falas já cortadas.
    await service().collect();
    expect(line(_a).existsSync(), isTrue);
    server
      ..failing.clear()
      ..requests.clear();
    expect(await repository().download('c1'), const VoicePackReady());
    expect(server.requests, [
      isNot(anyOf(packUrl['c1.a'], packUrl['c1.b'])),
      packUrl['c1.b'],
    ]);
  });

  test('a lição aberta é baixada primeiro', () async {
    await repository().download('c1', firstLesson: 'c1.b');
    expect(server.requests.skip(1), [packUrl['c1.b'], packUrl['c1.a']]);
  });

  test('atualização: manifesto novo baixa só a lição que mudou e a fala '
      'antiga sai', () async {
    final repo = repository();
    await repo.download('c1');
    const changed = '00000000000000c1';
    final urls = server.publish('c1', {
      ..._c1(),
      'c1.b': {
        changed: [9, 9],
      },
    });
    server.requests.clear();
    expect(await repo.download('c1'), const VoicePackReady());
    expect(server.requests.skip(1), [urls['c1.b']]);
    expect(await line(changed).readAsBytes(), [9, 9]);
    expect(line(_c).existsSync(), isFalse);
    expect(line(_a).existsSync(), isTrue);
  });

  test('mesmo manifesto e tudo no lugar: não baixa nada', () async {
    final repo = repository();
    await repo.download('c1');
    server.requests.clear();
    expect(await repo.download('c1'), const VoicePackReady());
    expect(server.requests, isEmpty);
  });

  test('pronto e a atualização falha: a voz instalada continua', () async {
    final repo = repository();
    await repo.download('c1');
    server.publish('c1', _c1(c: [1]));
    server.failing.addAll(
      (await server.release(
        chapter: 'c1',
        language: 'pt',
        voice: 'viktor',
      )).packs.values,
    );
    expect(await repo.download('c1'), const VoicePackReady());
  });

  test('conta sem direito ao capítulo falha como sem direito', () async {
    server.releaseFailure = 'denied';
    expect(
      await repository().download('c1'),
      const VoicePackFailed(VoicePackFailure.denied),
    );
  });

  test('capítulo sem voz publicada falha como indisponível', () async {
    expect(
      await repository().download('c9'),
      const VoicePackFailed(VoicePackFailure.unavailable),
    );
  });

  test('sem fonte configurada: "Sem áudio" e baixar falha', () async {
    final repo = repository(configured: false);
    expect(await repo.state('c1'), const VoicePackMissing());
    expect(
      await repo.download('c1'),
      const VoicePackFailed(VoicePackFailure.unavailable),
    );
  });

  test('dois toques em "Baixar a voz" fazem um download só', () async {
    final repo = repository();
    final both = await Future.wait([repo.download('c1'), repo.download('c1')]);
    expect(both, [const VoicePackReady(), const VoicePackReady()]);
    expect(server.releases, 1);
  });

  test('fala apagada do disco volta a "Sem áudio"', () async {
    final repo = repository();
    await repo.download('c1');
    await line(_b).delete();
    expect(await repo.state('c1'), const VoicePackMissing());
  });

  group('gaps do po-produto (30/11)', () {
    test(
      'V1: a lição pedida fica pronta e toca antes das outras chegarem',
      () async {
        final repo = repository();
        final hold = server.holds[packUrl['c1.a']!] = Completer<void>();
        final states = <VoicePackState>[];
        final sub = repo.watch('c1').listen(states.add);
        final done = repo.download('c1', firstLesson: 'c1.b');
        while (!states.contains(const VoicePackDownloading(1, 2))) {
          await pumpEventQueue();
        }
        expect(await repo.lessonReady('c1', 'c1.b'), isTrue);
        expect(await repo.lessonReady('c1', 'c1.a'), isFalse);
        expect(await repo.audioFile('c1', _audio(_c)), isNotNull);
        expect(await repo.audioFile('c1', _audio(_a)), isNull);
        final clips = await repo.clips('c1');
        expect(clips.keys, contains(_c));
        expect(clips.keys, isNot(contains(_a)));
        hold.complete();
        expect(await done, const VoicePackReady());
        await sub.cancel();
      },
    );

    test('V2: fala em uso que a atualização tira fica até a aula soltar; '
        'a coleta seguinte a leva', () async {
      final repo = repository();
      await repo.download('c1');
      final playing = (await repo.audioFile('c1', _audio(_c)))!;
      const changed = '00000000000000c1';
      server.publish('c1', {
        ..._c1(),
        'c1.b': {
          changed: [9, 9],
        },
      });
      expect(await repo.download('c1'), const VoicePackReady());
      expect(File(playing).existsSync(), isTrue);
      await repo.releaseAudio([_audio(_c)]);
      await repo.collect();
      expect(File(playing).existsSync(), isFalse);
    });

    test(
      'V3: erro fora do contrato vira rede (não espaço); sem direito, '
      'indisponível e formato novo não se resolvem tentando de novo',
      () async {
        server.releaseError = StateError('fora do contrato');
        expect(
          await repository().download('c1'),
          const VoicePackFailed(VoicePackFailure.network),
        );
        expect(VoicePackFailure.network.retryable, isTrue);
        expect(VoicePackFailure.storage.retryable, isTrue);
        expect(VoicePackFailure.corrupt.retryable, isTrue);
        expect(VoicePackFailure.denied.retryable, isFalse);
        expect(VoicePackFailure.unavailable.retryable, isFalse);
        expect(VoicePackFailure.unsupported.retryable, isFalse);
      },
    );

    test(
      'V4: URL vencida no 2º pacote renova a liberação uma vez e termina',
      () async {
        server.expireOnce.add(packUrl['c1.b']!);
        expect(await repository().download('c1'), const VoicePackReady());
        expect(server.releases, 2);
      },
    );

    test(
      'V4: URL que vence de novo depois de renovada falha como rede',
      () async {
        server.expired.add(packUrl['c1.b']!);
        expect(
          await repository().download('c1'),
          const VoicePackFailed(VoicePackFailure.network),
        );
      },
    );

    test('V4: 403 do R2 é URL vencida; 404, indisponível', () async {
      final download = HttpVoiceObjectDownload(
        client: MockClient(
          (request) async => http.Response(
            '',
            request.url.path.endsWith('vencida') ? 403 : 404,
          ),
        ),
      );
      await expectLater(
        download.get('https://r2.teste/vencida', limit: 10),
        throwsA(
          isA<VoicePackException>().having((e) => e.kind, 'kind', 'expired'),
        ),
      );
      await expectLater(
        download.get('https://r2.teste/sumiu', limit: 10),
        throwsA(
          isA<VoicePackException>().having(
            (e) => e.kind,
            'kind',
            'unavailable',
          ),
        ),
      );
    });

    test('V5: capítulo só com o .pendente conta como instalado (a arrumação '
        'pode tirá-lo)', () async {
      server.failing.add(packUrl['c1.b']!);
      final repo = repository();
      await repo.download('c1');
      expect(marker('c1').existsSync(), isFalse);
      expect(await repo.installedChapters(), {'c1'});
      await repo.remove('c1');
      expect(await repo.installedChapters(), isEmpty);
      expect(line(_a).existsSync(), isFalse);
    });

    test('V6: sem espaço para o capítulo falha como espaço antes de baixar, '
        'sem gravar nada', () async {
      final repo = repository(freeBytes: (_) async => 1);
      expect(
        await repo.download('c1'),
        const VoicePackFailed(VoicePackFailure.storage),
      );
      expect(server.requests, isEmpty);
      expect(Directory('${dir.path}/voz/fala').existsSync(), isFalse);
      expect(
        await repository(freeBytes: (_) async => 1 << 30).download('c1'),
        const VoicePackReady(),
      );
    });

    test('V7: manifesto de formato novo falha como não suportado, sem nova '
        'tentativa', () async {
      server.publish('c1', _c1(), format: 3);
      final result = await repository().download('c1');
      expect(result, const VoicePackFailed(VoicePackFailure.unsupported));
      expect((result as VoicePackFailed).reason.retryable, isFalse);
    });

    test('V8: fala do mesmo tamanho e bytes diferentes é baixada de novo '
        '(mesmo manifesto)', () async {
      final repo = repository();
      await repo.download('c1');
      await line(_a).writeAsBytes([9, 9, 9]);
      expect(await repo.download('c1'), const VoicePackReady());
      expect(await line(_a).readAsBytes(), [1, 2, 3]);
    });

    test(
      'V8: manifesto novo com a fala do mesmo tamanho regrava a fala',
      () async {
        final repo = repository();
        await repo.download('c1');
        server.publish('c1', {
          'c1.a': {
            _a: [3, 2, 1],
            _b: [4, 5, 6],
          },
          'c1.b': {
            _c: [7, 8],
          },
        });
        expect(await repo.download('c1'), const VoicePackReady());
        expect(await line(_a).readAsBytes(), [3, 2, 1]);
      },
    );

    for (final kbps in <Object?>[12, 24, null]) {
      test('V14: manifesto com kbps $kbps instala igual', () async {
        server.publish('c1', _c1(), kbps: kbps);
        expect(await repository().download('c1'), const VoicePackReady());
      });
    }

    test('pré-carga calada que falha não deixa o capítulo em falha', () async {
      server.releaseFailure = 'network';
      final repo = repository();
      expect(
        await repo.download('c1', silent: true),
        const VoicePackFailed(VoicePackFailure.network),
      );
      expect(await repo.state('c1'), const VoicePackMissing());
    });
  });

  group('limpeza', () {
    test('fala de dois capítulos fica uma vez e sai só com o último', () async {
      server
        ..publish('c1', {
          'c1.a': {
            _a: [1],
            _shared: [5, 5],
          },
        })
        ..publish('c2', {
          'c2.a': {
            _shared: [5, 5],
            _b: [2],
          },
        });
      final repo = repository();
      await repo.download('c1');
      await repo.download('c2');
      expect(await repo.installedChapters(), {'c1', 'c2'});

      await repo.remove('c1');
      expect(await repo.state('c1'), const VoicePackMissing());
      expect(line(_a).existsSync(), isFalse);
      expect(line(_shared).existsSync(), isTrue);
      expect(await repo.state('c2'), const VoicePackReady());

      await repo.removeAll();
      expect(line(_shared).existsSync(), isFalse);
      expect(await repo.installedChapters(), isEmpty);
    });

    test('a coleta apaga fala órfã, pacote e .part órfãos, marca ilegível e '
        'a pasta do formato 1', () async {
      final repo = repository();
      await repo.download('c1');
      Future<File> put(String path) async {
        final f = File('${dir.path}/$path');
        await f.parent.create(recursive: true);
        return f..writeAsBytesSync([0]);
      }

      final orphan = await put('voz/fala/pt/viktor/abababababababab.opus');
      final linePart = await put('voz/fala/pt/viktor/$_a.opus.part');
      final pack = await put('voz/pacotes/${'a' * 64}.ogg');
      final packPart = await put('voz/pacotes/${'b' * 64}.ogg.part');
      final broken = await put('voz/capitulos/pt.viktor.c7.json');
      final legacy = await put('voice/r1/audio/pt/viktor/$_a.opus');

      await repo.collect();
      for (final f in [orphan, linePart, pack, packPart, broken, legacy]) {
        expect(f.existsSync(), isFalse, reason: f.path);
      }
      expect(Directory('${dir.path}/voice').existsSync(), isFalse);
      expect(await repo.state('c1'), const VoicePackReady());
    });
  });

  group('preferências', () {
    test('Vídeo 9: a voz começa ligada', () async {
      expect(await repository().voiceOn(), isTrue);
    });

    test('voz desligada continua desligada ao reabrir', () async {
      await repository().setVoiceOn(on: false);
      expect(await repository().voiceOn(), isFalse);
      await repository().setVoiceOn(on: true);
      expect(await repository().voiceOn(), isTrue);
    });

    test('apagar a voz dos concluídos começa ligado e persiste', () async {
      expect(await repository().removeCompletedOn(), isTrue);
      await repository().setRemoveCompleted(on: false);
      expect(await repository().removeCompletedOn(), isFalse);
    });
  });
}
