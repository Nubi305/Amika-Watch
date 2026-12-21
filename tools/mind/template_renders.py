"""The GGUFs' own chat templates rendered by Jinja, for MindChatTemplate's Swift renderers (docs/briefs/mind-next.md).

Each template in tools/mind/templates/ is the `tokenizer.chat_template` of a pinned candidate GGUF (F-phone-17):
gemma4.jinja from ggml-org gemma-4-E2B-it / E4B-it Q4_0 (both carry the same one), qwen35.jinja from unsloth
Qwen3.5-4B Q4_K_M, gemma4-unified.jinja from Google's gemma-4-12B-it QAT Q4_0 (ggml-org's gemma-4-12B-it Q4_0 carries
the same one), mistral3.jinja from mistralai Ministral-3-8B-Instruct-2512 Q4_K_M (the 3B's differs only in the
model name inside its default system prompt, which her prompts never reach). Jinja renders the eval's recorded turns (MindLlama's Fixtures/eval_turns.json: prefix + tail,
her reply opened) and a few hand-made edge cases, with bos_token empty (the tokenizer adds BOS), eos_token the GGUF's own and thinking off
(enable_thinking not set, as the phone runs). The Swift test renders the same messages and compares: each eval
turn by its render's SHA-256, each case by its text.

    pip install jinja2
    python3 tools/mind/template_renders.py --out AmikaCore/Tests/AmikaCoreTests/Fixtures/chat_templates.json

To extract a template from a GGUF: pip install gguf; then
    python3 -c "import gguf,sys; r=gguf.GGUFReader(sys.argv[1]); f=r.fields['tokenizer.chat_template']; \
print(bytes(f.parts[f.data[0]]).decode(), end='')" FILE.gguf > tools/mind/templates/NAME.jinja
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path

import jinja2
import jinja2.ext
from jinja2.sandbox import ImmutableSandboxedEnvironment

ROOT = Path(__file__).resolve().parents[2]
# The GGUF's EOS token text, for templates that write it after each reply of hers (only mistral3's does).
EOS = {"mistral3": "</s>"}
TEMPLATES = {"gemma4": "gemma4.jinja", "gemma4-unified": "gemma4-unified.jinja", "qwen35": "qwen35.jinja", "mistral3": "mistral3.jinja"}


def m(role: str, content: str) -> dict:
    return {"role": role, "content": content}


# Edge cases the eval's turns do not have: untrimmed text, her replies in a row, a reply of hers last, a thought
# left in a reply of hers, no system message.
CASES = [
    [m("system", "  Be kind.  "), m("user", " Hi there\n"), m("assistant", "Hello!"), m("user", "How was the walk?")],
    [m("system", "Be kind."), m("user", "Hi"), m("assistant", "One."), m("assistant", "Two."), m("user", "And?")],
    [m("user", "Hi"), m("assistant", "Hello!")],
    [m("system", "Be kind."), m("user", "Hi"), m("assistant", "<think>\nhmm\n</think>\n\nHello!"), m("user", "Ok")],
    [m("system", "Be kind."), m("user", "Hi"), m("assistant", "<|channel>thought\nhmm<channel|>Hello!"), m("user", "Ok")],
    [m("user", "Hi")],
]


def renderer(path: Path):
    env = ImmutableSandboxedEnvironment(trim_blocks=True, lstrip_blocks=True, extensions=[jinja2.ext.loopcontrols])

    def raise_exception(message):
        raise jinja2.exceptions.TemplateError(message)

    env.globals["raise_exception"] = raise_exception
    template = env.from_string(path.read_text())
    return lambda messages, add: template.render(messages=messages, add_generation_prompt=add, bos_token="",
                                                eos_token=EOS.get(path.stem, ""))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--turns", default=str(ROOT / "AmikaCore/MindLlama/Tests/MindLlamaTests/Fixtures/eval_turns.json"))
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    turns = json.loads(Path(args.turns).read_text())
    out = {"source": "tools/mind/template_renders.py", "templates": {}}
    for name, file in TEMPLATES.items():
        path = ROOT / "tools/mind/templates" / file
        render = renderer(path)
        rows = []
        for turn in turns["turns"]:
            text = render(turns["prefix"] + turn["tail"], True)
            rows.append({"call": turn["call"], "sha256": hashlib.sha256(text.encode()).hexdigest(), "bytes": len(text.encode())})
        cases = []
        for c in CASES:
            # mistral3: the Jinja refuses replies of hers in a row, and with no system message it writes Mistral's
            # own default prompt, which the Swift render leaves out on purpose (MindChatTemplate.mistral3).
            if name == "mistral3" and c[0]["role"] != "system":
                continue
            try:
                cases.append({"messages": c, "text": render(c, True)})
            except jinja2.exceptions.TemplateError:
                continue
        out["templates"][name] = {
            "template_sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "turns": rows,
            "cases": cases,
        }
    Path(args.out).write_text(json.dumps(out, indent=1, ensure_ascii=False) + "\n")
    print(f"{args.out}: {', '.join(f'{k} {len(v['turns'])} turns' for k, v in out['templates'].items())}")


if __name__ == "__main__":
    main()
