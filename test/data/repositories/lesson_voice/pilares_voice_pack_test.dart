import 'dart:convert';
import 'dart:io';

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
import '../../../../testing/fakes/fake_voice_release.dart';
import '../../../../testing/fakes/fake_voice_audio_service.dart';
import '../../../../testing/script_fixture.dart';

/// O vetor fixo da chave do áudio, o mesmo do teste do empacotador
/// (`lucena-utils/spikes/voz/test_pacote_voz_pilares.py`): a fala com a
/// marcação de nome e a marca de botão.
const vectorText =
    'Como {{Kasparov|garry-kasparov}} faria: Cg5+ é garfo. '
    'Toque em {verResposta}.';
const vectorKey = '569593284e5f1bbf';

/// A voz do Pilares como o empacotador publica (formato 2, contrato voz-r2):
/// um manifesto por capítulo (`pilares.c1`, as partes `knightFork`,
/// `doubleAttack`... juntas, um pacote por lição) e a fala pela chave do
/// texto.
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
      'manifesto do capítulo e toca a fala pela chave', () async {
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

    // O capítulo publicado no formato 2: a parte knightFork é uma lição com
    // o seu pacote; a fala do vetor dentro dele.
    final server = FakeVoiceServer();
    final urls = server.publish('pilares.c1', {
      'pilares.c1.doubleAttack': {
        '0123456789abcdef': [1, 2],
      },
      'pilares.c1.knightFork': {vectorKey: utf8.encode('OggS-fake')},
    });
    final voice = DownloadedLessonVoiceRepository(
      VoicePackService(
        source: server,
        objects: server,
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
    // A parte aberta chega primeiro.
    expect(server.requests.skip(1).first, urls['pilares.c1.knightFork']);
    expect(cubit.state.voice, VideoVoice.ready);

    cubit.play();
    for (var i = 0; i < 20 && player.plays.isEmpty; i++) {
      now.advance(const Duration(milliseconds: 200));
      cubit.tick();
    }
    expect(
      player.plays.first.path,
      endsWith('/voz/fala/pt/viktor/$vectorKey.opus'),
    );
  });
}
