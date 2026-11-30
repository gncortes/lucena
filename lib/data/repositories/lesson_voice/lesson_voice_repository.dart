import '../../../domain/models/lesson_video.dart';
import '../../../domain/models/lesson_voice.dart';

export '../../../domain/models/lesson_voice.dart';

/// A voz gravada do Viktor na aula em vídeo: o pacote de áudio de cada
/// capítulo (baixado junto com ele, ou depois por "Baixar a voz") e a
/// preferência de voz ligada/desligada.
abstract interface class LessonVoiceRepository {
  /// O estado da voz do capítulo agora.
  Future<VoicePackState> state(String chapterId);

  /// O estado atual e cada mudança (baixando, pronto, falhou).
  Stream<VoicePackState> watch(String chapterId);

  /// Baixa o que falta ("Baixar a voz" e "Tentar de novo"), [firstLesson]
  /// primeiro; com o capítulo pronto, só confere se o manifesto mudou e
  /// baixa as lições alteradas. Não lança: a falha volta como
  /// [VoicePackFailed], e o que já foi conferido fica. [silent] (pré-carga
  /// do próximo capítulo): a falha volta, mas não fica guardada nem vira
  /// aviso; o estado segue o que está no disco.
  Future<VoicePackState> download(
    String chapterId, {
    String? firstLesson,
    bool silent = false,
  });

  /// As falas da lição [lessonId] (`<capítulo>.<parte>`) já estão no
  /// aparelho, mesmo com o resto do capítulo baixando: a aula dela pode
  /// tocar com a voz.
  Future<bool> lessonReady(String chapterId, String lessonId);

  /// Os capítulos com a voz no aparelho.
  Future<Set<String>> installedChapters();

  /// Tira a voz do capítulo (o texto fica).
  Future<void> remove(String chapterId);

  /// Tira a voz de todos os capítulos.
  Future<void> removeAll();

  /// Apaga do cache o que nenhum capítulo instalado usa (falas, pacotes,
  /// sobras de download interrompido e o formato antigo).
  Future<void> collect();

  /// O arquivo no aparelho do áudio [audioPath] de uma fala do capítulo
  /// (já cortada, mesmo com o capítulo ainda baixando); nulo sem o arquivo.
  /// O arquivo devolvido fica seguro contra a coleta até [releaseAudio].
  Future<String?> audioFile(String chapterId, String audioPath);

  /// Solta os arquivos que [audioFile] segurou (o tocador fechou ou trocou
  /// de arquivos); a próxima coleta leva os que nenhum capítulo cita.
  Future<void> releaseAudio(Iterable<String> audioPaths);

  /// Os tempos de cada fala do capítulo, pela chave do áudio: todas com o
  /// capítulo pronto; no meio do download, só as já no aparelho.
  Future<Map<String, VoiceClip>> clips(String chapterId);

  /// A voz do Viktor ligada na aula em vídeo (padrão: ligada). Desligada, a
  /// aula toca em modo leitura, sem o aviso "Sem áudio".
  Future<bool> voiceOn();

  Future<void> setVoiceOn({required bool on});

  /// Apagar a voz dos capítulos concluídos (padrão: ligado).
  Future<bool> removeCompletedOn();

  Future<void> setRemoveCompleted({required bool on});
}
