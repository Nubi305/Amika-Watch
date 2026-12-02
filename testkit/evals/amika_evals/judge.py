"""DeepEval's judge: a local model behind testkit's judge service (`python -m openamika_standin judge`).
Structured answers: DeepEval's schema goes to the judge, which constrains its output to it (llama.cpp grammar); an
answer that still does not validate is asked again with a new seed."""
from __future__ import annotations

import asyncio
from typing import Optional

import httpx
from deepeval.models import DeepEvalBaseLLM

from .rubric import parse_json


class LocalJudge(DeepEvalBaseLLM):
    def __init__(self, url: str, seed: int = 0, temperature: float = 0.7, attempts: int = 3, name: str = "local judge"):
        self.url, self.seed, self.temperature, self.attempts = url.rstrip("/"), seed, temperature, attempts
        self.calls = self.failures = 0
        self._name = name
        super().__init__(name)

    def load_model(self):
        return self

    def get_model_name(self, *args, **kwargs) -> str:
        return self._name

    def _ask(self, prompt: str, attempt: int, schema: Optional[type] = None) -> str:
        self.calls += 1
        body = {"prompt": prompt, "max_new_tokens": 512, "temperature": self.temperature, "seed": self.seed * 100 + attempt}
        if schema is not None:
            body["schema"] = schema.model_json_schema()  # the judge's answer is constrained to it
        r = httpx.post(f"{self.url}/generate", json=body, timeout=600)
        r.raise_for_status()
        return str(r.json()["text"])

    def generate(self, prompt: str, schema: Optional[type] = None, *args, **kwargs):
        if schema is None:
            return self._ask(prompt, 0)
        error: Exception = ValueError("no attempt")
        for attempt in range(self.attempts):
            text = self._ask(prompt, attempt, schema)
            try:
                return schema.model_validate(parse_json(text))
            except Exception as exc:  # not JSON, or not this schema: ask again
                error = exc
        self.failures += 1
        raise ValueError(f"the judge gave no valid JSON for {schema.__name__}: {error}")

    async def a_generate(self, prompt: str, schema: Optional[type] = None, *args, **kwargs):
        return await asyncio.to_thread(self.generate, prompt, schema)
