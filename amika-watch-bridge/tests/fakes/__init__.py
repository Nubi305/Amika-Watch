"""In-process fakes of OpenAmika's services, built from its source at eaf2a641 (docs/OPENAMIKA_API.md):

- `FakeBrain`: the brain's Socket.IO protocol (brain/PROTOCOL.md, brain/webui.py, brain/f_bridge.py).
- `FakeGateway`: the speech gateway's `/health`, `/api/v1/asr` and `/api/voice_map` (speech/api.py).
- `FakeVoice`: the voice server's Socket.IO `tts_request_gateway` (docs/TTS.md, vendor/tts-engine/main.py).

Each runs on 127.0.0.1 on its own event loop in a background thread (`ServerHost`), so the Bridge under test
talks to them over real sockets, as it would on the PC.
"""
from .host import ServerHost  # noqa: F401
from .brain import FakeBrain  # noqa: F401
from .gateway import FakeGateway  # noqa: F401
from .voice import FakeVoice, tone_wav  # noqa: F401
