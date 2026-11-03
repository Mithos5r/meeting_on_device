/// The optional semantic-search embedder: EmbeddingGemma 2 (text, 270M).
///
/// Public single-file LiteRT-LM export — the same container format as the
/// reasoning LLM, so it rides the exact same download/health-check/fromFile
/// infrastructure. It is ADDITIVE: it coexists with the STT and the LLM
/// (it does not replace anything) and only runs while embedding.
class EmbedderModelConfig {
  const EmbedderModelConfig();

  String get url =>
      'https://huggingface.co/litert-community/embeddinggemma-2-text-270m-litert-lm/resolve/main/embeddinggemma-2-text-270m.litertlm';

  String get fileName => 'embeddinggemma-2-text-270m.litertlm';

  String get displayName => 'EmbeddingGemma 2';

  String get sizeLabel => '157 MB';
}

const EmbedderModelConfig kEmbedderModel = EmbedderModelConfig();
