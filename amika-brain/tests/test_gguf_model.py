"""tools/gguf_model.py: a pinned GGUF file made an Ollama model. Made-up bytes and a fake registry; no network."""
from __future__ import annotations

import hashlib
import io
import json
import struct
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import gguf_model  # noqa: E402

URL = "https://huggingface.co/ggml-org/gemma-3-4b-it-GGUF/resolve/d0976223747697cb51e056d85c532013931fe52e/gemma-3-4b-it-Q4_K_M.gguf"
SHA = "882e8d2db44dc554fb0ea5077cb7e4bc49e7342a1f0da57901c0802ea21a0863"


def test_a_plain_tag_stays_a_tag_and_a_pinned_file_carries_its_url_hash_and_template_source():
    assert gguf_model.parse_spec(" gemma3:4b ") == {"model": "gemma3:4b", "url": "", "sha256": "", "like": ""}
    assert gguf_model.parse_spec(f"phone-g3={URL}@{SHA}@gemma3:4b") == {"model": "phone-g3", "url": URL, "sha256": SHA,
                                                                        "like": "gemma3:4b"}
    assert gguf_model.parse_spec(f"phone-g3={URL}@{SHA}")["like"] == ""


@pytest.mark.parametrize("bad", [f"g={URL}", f"g={URL}@{SHA.upper()}", f"g:1b={URL}@{SHA}", "https://x/y.gguf",
                                 f"g={URL.replace('huggingface.co', 'evil.example')}@{SHA}", f"g={URL}@{SHA}@a b",
                                 f"g={URL.replace('resolve/', 'resolve/../x/')}@{SHA}", f"g={URL}@{SHA};id", ""])
def test_anything_else_is_refused(bad):
    with pytest.raises(gguf_model.SpecError):
        gguf_model.parse_spec(bad)


class FakeResponse(io.BytesIO):
    def __init__(self, data: bytes, status: int):
        super().__init__(data)
        self.status = status

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


def test_a_dropped_download_resumes_where_it_stopped_and_the_hash_is_checked(tmp_path):
    data = b"GGUF" + bytes(range(256)) * 40
    calls = []

    def opener(request, timeout):
        start = int(request.headers.get("Range", "bytes=0-")[6:-1])
        calls.append(start)
        if len(calls) == 1:  # the first try sends half, then the connection drops
            (tmp_path / "f.gguf.part").write_bytes(data[: len(data) // 2])
            raise OSError("connection reset")
        return FakeResponse(data[start:], 206 if start else 200)

    url = URL.rsplit("/", 1)[0] + "/f.gguf"
    path = gguf_model.fetch(url, hashlib.sha256(data).hexdigest(), tmp_path, opener=opener, tries=2)
    assert path.read_bytes() == data and calls == [0, len(data) // 2]


def test_a_file_that_is_not_the_pinned_one_stops_everything_and_is_not_kept(tmp_path):
    url = URL.rsplit("/", 1)[0] + "/f.gguf"
    with pytest.raises(SystemExit, match="SHA-256 mismatch"):
        gguf_model.fetch(url, "0" * 64, tmp_path, opener=lambda request, timeout: FakeResponse(b"other", 200))
    assert not (tmp_path / "f.gguf").exists()


def _gguf(path: Path, template: str) -> None:
    def string(text: str) -> bytes:
        raw = text.encode()
        return struct.pack("<Q", len(raw)) + raw

    keys = [(string("general.architecture"), 8, string("gemma3")), (string("general.file_type"), 4, struct.pack("<I", 15)),
            (string("gemma3.context_length"), 4, struct.pack("<I", 131072)),
            (string("tokenizer.ggml.scores"), 9, struct.pack("<IQ", 6, 3) + struct.pack("<3f", 0, 1, 2)),
            (string("tokenizer.ggml.tokens"), 9, struct.pack("<IQ", 8, 2) + string("<bos>") + string("hi")),
            (string("tokenizer.chat_template"), 8, string(template))]
    body = b"GGUF" + struct.pack("<IQQ", 3, 3, len(keys))
    for key, kind, value in keys:
        body += key + struct.pack("<I", kind) + value
    for name in ("token_embd.weight", "blk.0.attn_q.weight", "v.patch_embd.weight"):
        body += string(name) + struct.pack("<I", 2) + struct.pack("<QQ", 4, 4) + struct.pack("<I", 12) + struct.pack("<Q", 0)
    path.write_bytes(body)


def test_the_header_names_the_architecture_quant_tensors_and_the_chat_template(tmp_path):
    _gguf(tmp_path / "m.gguf", "{{ bos_token }}<start_of_turn>")
    info = gguf_model.gguf_info(tmp_path / "m.gguf")
    assert info["architecture"] == "gemma3" and info["file_type"] == "Q4_K_M" and info["context_length"] == 131072
    assert info["tensors"] == 3 and info["tensor_prefixes"] == {"token_embd": 1, "blk": 1, "v": 1}  # v.*: a vision tower
    assert info["chat_template"] == "{{ bos_token }}<start_of_turn>"
    assert info["chat_template_sha256"] == hashlib.sha256(b"{{ bos_token }}<start_of_turn>").hexdigest()


def test_the_template_and_parameters_come_from_the_library_model_named_like_and_only_its_small_layers(tmp_path):
    fetched = []
    blobs = {"sha256:t": b"{{ .Prompt }}", "sha256:p": json.dumps({"stop": ["<end_of_turn>"], "top_k": 64}).encode(),
             "sha256:c": json.dumps({"renderer": "", "parser": "gemma4"}).encode()}

    def get(path, accept=""):
        fetched.append(path)
        if "/manifests/" in path:
            return json.dumps({"config": {"digest": "sha256:c"}, "layers": [
                {"mediaType": "application/vnd.ollama.image.model", "digest": "sha256:weights"},
                {"mediaType": "application/vnd.ollama.image.template", "digest": "sha256:t"},
                {"mediaType": "application/vnd.ollama.image.params", "digest": "sha256:p"}]}).encode()
        return blobs[path.rsplit("/", 1)[1]]

    parts = gguf_model.like_parts("gemma3:4b", get=get)
    assert fetched[0] == "/v2/library/gemma3/manifests/4b" and not any("weights" in p for p in fetched)
    text = gguf_model.modelfile(tmp_path / "m.gguf", parts)
    assert text == (f"FROM {tmp_path / 'm.gguf'}\nTEMPLATE \"\"\"{{{{ .Prompt }}}}\"\"\"\n"
                    "PARAMETER stop <end_of_turn>\nPARAMETER top_k 64\nPARSER gemma4\n")
    assert gguf_model.modelfile(tmp_path / "m.gguf") == f"FROM {tmp_path / 'm.gguf'}\n"  # the file's own template
