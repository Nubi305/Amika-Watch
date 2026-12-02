"""Conversation-quality evals for Amika (docs/TALK_LOOP.md, "Quality evals"), with DeepEval (Apache-2.0) and a local
judge. DeepEval's telemetry is switched off before it is imported; nothing here logs in to or calls its cloud."""
import os

os.environ["DEEPEVAL_TELEMETRY_OPT_OUT"] = "YES"
os.environ["DEEPEVAL_TELEMETRY_ENABLED"] = "NO"
os.environ.pop("DEEPEVAL_UPDATE_WARNING_OPT_IN", None)
os.environ.pop("CONFIDENT_API_KEY", None)
