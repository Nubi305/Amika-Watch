"""Every model file the studio downloads, pinned by Hugging Face revision, size and SHA-256 (docs/REUSE.md "Fix first" 1).

Read from huggingface.co on 2026-12-02 (the API's LFS sha256 for weights; small files downloaded once and hashed).
A new revision needs a new table here, reviewed like code.
"""
from __future__ import annotations

from .download import PinnedFile, PinnedRepo

# Wan 2.2 TI2V-5B, Diffusers layout (text encoder umT5-XXL, transformer, Wan2.2-VAE). Apache-2.0 (model card tag and
# the Wan2.2 README "License Agreement"). 34.2 GB.
WAN22_TI2V_5B = PinnedRepo(
    repo="Wan-AI/Wan2.2-TI2V-5B-Diffusers",
    revision="b8fff7315c768468a5333511427288870b2e9635",
    license="Apache-2.0",
    files=(
        PinnedFile("model_index.json", 499, "6a72faeb564b0e894aea8fc4ef27241106eb739e8584e869b61589a65473add7"),
        PinnedFile("scheduler/scheduler_config.json", 820, "571a3eed68bcd943a61b9fea8efa9e141472216ada59f928c8b5128ce24b32e0"),
        PinnedFile("text_encoder/config.json", 855, "a2bcb24699f6c009a2427432bdd483ef8b2b42a712abc9503759cdc77d171f07"),
        PinnedFile("text_encoder/model-00001-of-00003.safetensors", 4935812536, "a8e861969c7433e707cc5a74065d795d36cca07ec96eb6763eb4083df7248f58"),
        PinnedFile("text_encoder/model-00002-of-00003.safetensors", 4983103192, "d57d948ece4837d850b7a859a4415121d57cacf8b9ee1d4db200c67f592902d7"),
        PinnedFile("text_encoder/model-00003-of-00003.safetensors", 1442935480, "0da9ee284e21d1406df708788db1d502d95d75f69faa25cd26151bf8829b7c5f"),
        PinnedFile("text_encoder/model.safetensors.index.json", 22476, "31c4c7bcce679eaa0dd4667462394ddb013dc2f748e0bffc893dc9146a320dab"),
        PinnedFile("tokenizer/special_tokens_map.json", 7079, "456b58fd240a06c743a7c2cf8008bec501240d68ebd1fc4018ea569505fea270"),
        PinnedFile("tokenizer/spiece.model", 4548313, "e3909a67b780650b35cf529ac782ad2b6b26e6d1f849d3fbb6a872905f452458"),
        PinnedFile("tokenizer/tokenizer.json", 16837459, "20a46ac256746594ed7e1e3ef733b83fbc5a6f0922aa7480eda961743de080ef"),
        PinnedFile("tokenizer/tokenizer_config.json", 61758, "1d8d2a216bf8e70ac15b7ddcea566c4dd0433c024b39a58ca5e4c66bd78defbd"),
        PinnedFile("transformer/config.json", 495, "dc00d9866e72cf77db6b531aaa33be4dc7148fef9338442bd0ae9181f7075e9b"),
        PinnedFile("transformer/diffusion_pytorch_model-00001-of-00005.safetensors", 4978254344, "511bec832a201caa410d09c5ce7dbbf8ad2708c345d82038f684fc74cce982be"),
        PinnedFile("transformer/diffusion_pytorch_model-00002-of-00005.safetensors", 4846784976, "7c42724912b1911429125dc50c0e9a49ccbada5a601b657d4ed2e15e7597c193"),
        PinnedFile("transformer/diffusion_pytorch_model-00003-of-00005.safetensors", 4972658392, "e9c3d0c76de786566382f8258101fea973ae37681c6e9fe0e5fe1fb93b806424"),
        PinnedFile("transformer/diffusion_pytorch_model-00004-of-00005.safetensors", 4846785080, "a331121771790939678db6f585553fd5184609f7d02593c699a4d241b0d834c5"),
        PinnedFile("transformer/diffusion_pytorch_model-00005-of-00005.safetensors", 354751840, "78b655685c47efdb2349f36826bb101264e9f212a16325d584aeb5f53c88e719"),
        PinnedFile("transformer/diffusion_pytorch_model.safetensors.index.json", 73297, "d6c1f72d86fbddef8fb5ef1c03f5b56b2bfdb6ae58032db98c6019fd1dae9021"),
        PinnedFile("vae/config.json", 1701, "d996c340fe9a7df5d7371f76a7d8d6956f6c98256080074d8434fa5eeac11360"),
        PinnedFile("vae/diffusion_pytorch_model.safetensors", 2818777808, "62cd18f19438e35b32ac63020e2852f566e9b02f46b6cdbd87972a356e3c6f4b"),
    ),
)

# Genie-TTS's resource pack (G2P dictionaries, chinese-hubert-base and the speaker encoder as ONNX). The repository's
# license tag is MIT; the provenance of each file inside it was not checked separately (docs/STUDIO.md). 410.5 MB.
GENIE_DATA = PinnedRepo(
    repo="High-Logic/Genie",
    revision="52b17272e0b7032415e85ad37b551db2386b1810",
    license="MIT (repository tag)",
    files=(
        PinnedFile("GenieData/G2P/ChineseG2P/opencpop-strict.txt", 4084, "d66bbb1380a8ebf17d7ace5bf4b459f3728a469eea2aaeae2aeb3969b88223ff"),
        PinnedFile("GenieData/G2P/ChineseG2P/polyphonic.pickle", 1322387, "f425246160a32c578557cd3151cd0bb97f5f44c3aaf65e718dd2c3213c04fb4b"),
        PinnedFile("GenieData/G2P/EnglishG2P/checkpoint20.npz", 3342298, "b8af35e4596d8dd5836dfd3fe9b2ba4f97b9c311efe8879544cbcfcbd566d8c6"),
        PinnedFile("GenieData/G2P/EnglishG2P/cmudict-fast.rep", 3613898, "53bfef0f27d7dd74d1ba74563d1e076d3e0672ce3596cb2d6c0d52ac9ad01f6d"),
        PinnedFile("GenieData/G2P/EnglishG2P/cmudict.rep", 3731285, "0e601d017d6e6f958443d41cd8922b4cd7598b3ba2056253a33f3e5a35f38494"),
        PinnedFile("GenieData/G2P/EnglishG2P/engdict-hot.rep", 75, "1c80418fe6fe5d537302ae67afd3612478997b35f2cf37cff52f959ed4334a71"),
        PinnedFile("GenieData/G2P/EnglishG2P/engdict_cache.pickle", 5965909, "9bff9393f4b192d873a11335efc8f124771087b6dc847d34fd240c2846889d2b"),
        PinnedFile("GenieData/G2P/EnglishG2P/namedict_cache.pickle", 760663, "559552094c4a6e995213e3fa586330e078ef8cb3a7a95a3109e945111cd2bfc1"),
        PinnedFile("GenieData/G2P/EnglishG2P/taggers/averaged_perceptron_tagger_eng/averaged_perceptron_tagger_eng.classes.json", 285, "d152ffa69d45b8357276341a3d592c6c025911d52ec0d9068d4f382560dd48b6"),
        PinnedFile("GenieData/G2P/EnglishG2P/taggers/averaged_perceptron_tagger_eng/averaged_perceptron_tagger_eng.tagdict.json", 25788, "4c713731cb06727736962bc8cd94ad919217a040e76691059af99bc0c2c9c246"),
        PinnedFile("GenieData/G2P/EnglishG2P/taggers/averaged_perceptron_tagger_eng/averaged_perceptron_tagger_eng.weights.json", 5677744, "789e8e35f6fac656d9b7eccea29ba4e8a137cbb5b525dd31f39e4291a9e80832"),
        PinnedFile("GenieData/G2P/EnglishG2P/wordsegment/bigrams.txt", 5566017, "3bd156ba9477842930c5609fc7113864e3c093a97880736fba522c7edb4ba799"),
        PinnedFile("GenieData/G2P/EnglishG2P/wordsegment/unigrams.txt", 4952042, "fd27e15b83ee7a55d8e17731a397eb4d389cbe2afd1c26afcba8ee2634c0a6d5"),
        PinnedFile("GenieData/G2P/EnglishG2P/wordsegment/words.txt", 1763461, "0e5079e9a76bf19f303b8fa070a37372d8e9bf5af7f36225d95da1c8df357e00"),
        PinnedFile("GenieData/chinese-hubert-base/chinese-hubert-base.onnx", 237741, "f517f4270ed864fd84594662838c581b63ff4178f73572882e3737c4dacd68ac"),
        PinnedFile("GenieData/chinese-hubert-base/chinese-hubert-base_weights_fp16.bin", 188741632, "83abf6483f49d51fa4da5634c7131a2670f01da96b94263cafdb564d24e92cea"),
        PinnedFile("GenieData/speaker_encoder.onnx", 184812166, "31ed0858f7059785dfd58731efb0effdbe39d5b9175b2b36f5a3341adbc0bb67"),
    ),
)

# The stand-in voice for measurements only (studio/measure_voice.py): GPT-SoVITS's own v2ProPlus base model, MIT
# (lj1995/GPT-SoVITS model card). Never shipped, never her voice (D-009). 355.4 MB.
STANDIN_VOICE = PinnedRepo(
    repo="lj1995/GPT-SoVITS",
    revision="8f8857563c040d542de108a2c18b0425abd6c9c5",
    license="MIT",
    files=(
        PinnedFile("s1v3.ckpt", 155284856, "87133414860ea14ff6620c483a3db5ed07b44be42e2c3fcdad65523a729a745a"),
        PinnedFile("v2Pro/s2Gv2ProPlus.pth", 200125741, "d42a22bbbf65fb2bbdd45ad6a66841156977db45c7aabe0a6992ff378d9c7d3b"),
    ),
)

# Her voice as OpenAmika installs it (scripts/MekaHime_Amika.manifest.json at OpenAmika eaf2a641, MekaHime/MekaHime_Amika
# revision a3934e5a). Not downloaded by the studio: these hashes are checked on the user's copy before Genie unpickles
# the .pth (its converter loads it with torch weights_only=False). Personal use only, never redistributed (D-32).
HER_VOICE_FILES = {
    "MekaHime_Amika.ckpt": (155312594, "65534ce89de5c1d37e5731806ef0eccecb91aef0c7f5b05d8ee975700973edac"),
    "MekaHime_Amika.pth": (172764966, "651759b6c5f37004ad93159018edc658d1161b639de9c24463a8cdc8f491fe50"),
}

GENIE_TTS_VERSION = "2.0.2"  # PyPI, MIT (High-Logic/Genie-TTS LICENSE); pinned by version in requirements-voice.txt
GENIE_TTS_WHEEL_SHA256 = "36f4ece00281a89450aa0c0d00325852056baeff0dded42ab3465190b79ec30c"  # genie_tts-2.0.2-py3-none-any.whl
