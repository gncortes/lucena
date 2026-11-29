import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucena/data/repositories/lesson_voice/lesson_voice_repository_downloaded.dart';
import 'package:lucena/data/services/preferences_service.dart';
import 'package:lucena/data/services/voice_pack_service.dart';
import 'package:lucena/domain/models/lesson_script.dart';
import 'package:lucena/domain/use_cases/lesson_video_converter.dart';
import 'package:lucena/domain/use_cases/wiki_markup.dart';
import 'package:lucena/ui/lesson_video/view_models/lesson_video_cubit.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../../../testing/fakes/fake_lesson_script_repository.dart';
import '../../../../testing/fakes/fake_lesson_video_repository.dart';
import '../../../../testing/fakes/fake_now.dart';
import '../../../../testing/fakes/fake_video_interruptions_repository.dart';
import '../../../../testing/fakes/fake_voice_audio_service.dart';
import '../../../../testing/script_fixture.dart';

/// O vetor fixo da chave do áudio, o mesmo do teste do empacotador
/// (`lucena-utils/spikes/voz/test_pacote_voz_pilares.py`): a fala com a
/// marcação de nome e a marca de botão.
const vectorText =
    'Como {{Kasparov|garry-kasparov}} faria: Cg5+ é garfo. '
    'Toque em {verResposta}.';
const vectorKey = '569593284e5f1bbf';

/// A voz do Pilares como o empacotador publica: um índice por capítulo
/// (`voice/pt/viktor/pilares.c1.json`, as partes `knightFork`,
/// `doubleAttack`... juntas) e o áudio pela chave do texto.
void main() {
  test('a chave do áudio bate com o vetor do empacotador', () {
    expect(
      LessonVideoConverter.audioKey(
        'pt',
        LessonVideoConverter.defaultVoice,
        WikiMarkup.parse(vectorText).text,
      ),
      vectorKey,
    );
  });

  test('aula do Pilares (pilares.c1, parte knightFork) baixa a voz pelo '
      'índice do capítulo e toca a fala pela chave', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final dir = await Directory.systemTemp.createTemp('voz-pilares-');
    addTearDown(() => dir.delete(recursive: true));

    // A primeira fala da Teoria passa a ser o texto do vetor.
    final texts = scriptTexts();
    final first = LessonVideoConverter.convert(
      scriptFixture(),
      ScriptTexts(texts),
      language: 'pt',
    ).stage('ideia').lines.first.textKey;
    texts[first] = vectorText;

    // O índice no formato do empacotador, com os tempos da fala.
    final audio = Uint8List.fromList(utf8.encode('OggS-fake'));
    const path = 'audio/pt/viktor/$vectorKey.opus';
    const release = 'content/releases/r1';
    final objects = <String, Uint8List>{
      '$release/$path': audio,
      '$release/voice/pt/viktor/pilares.c1.json': Uint8List.fromList(
        utf8.encode(
          jsonEncode({
            'formato': 1,
            'arquivos': {
              path: {
                'bytes': audio.length,
                'sha256': sha256.convert(audio).toString(),
                'ms': 2140,
                'palavras': [
                  {'texto': 'Como', 'ini': 0, 'fim': 300},
                ],
              },
            },
          }),
        ),
      ),
    };
    final requests = <String>[];
    final voice = DownloadedLessonVoiceRepository(
      VoicePackService(
        release: 'r1',
        download: (object) async {
          requests.add(object);
          return objects[object];
        },
        directory: () async => dir,
      ),
      PreferencesService(),
      language: () async => 'pt',
    );

    final now = FakeNow(DateTime(2026, 11, 29, 10));
    final player = FakeVoiceAudioService();
    final cubit = LessonVideoCubit(
      scripts: FakeLessonScriptRepository(scriptFixture(), texts),
      videos: FakeLessonVideoRepository(),
      interruptions: FakeVideoInterruptionsRepository(),
      now: now,
      // Como a rota abre: /endgames/pilares.c1/video?part=knightFork.
      lessonId: 'pilares.c1',
      partId: 'knightFork',
      scriptPath: 'assets/lessons/roteiros/pilares.c1/knightFork.json',
      autoplay: false,
      ticker: (_, _) => null,
      voice: voice,
      audio: () async => player,
    );
    addTearDown(cubit.close);
    await cubit.start();
    expect(cubit.state.voice, VideoVoice.missing);

    await cubit.downloadVoice();
    expect(requests.first, '$release/voice/pt/viktor/pilares.c1.json');
    expect(cubit.state.voice, VideoVoice.ready);

    cubit.play();
    for (var i = 0; i < 20 && player.plays.isEmpty; i++) {
      now.advance(const Duration(milliseconds: 200));
      cubit.tick();
    }
    expect(player.plays.first.path, endsWith('/voice/r1/$path'));
  });
}
