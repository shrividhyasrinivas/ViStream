import asyncio
from dataclasses import dataclass
from pathlib import Path
from typing import Optional


@dataclass(frozen=True)
class TranscriptionResult:
    text: str
    language: str


class WhisperService:
    def __init__(self) -> None:
        self._model: Optional[object] = None
        self._lock = asyncio.Lock()

    async def _load_model(self):
        async with self._lock:
            if self._model is not None:
                return self._model
            try:
                from faster_whisper import WhisperModel
            except ImportError as exc:
                raise RuntimeError("faster-whisper is not installed. Run pip install -r backend/requirements.txt.") from exc

            def load():
                return WhisperModel("large-v3", device="auto", compute_type="auto")

            self._model = await asyncio.to_thread(load)
            return self._model

    async def transcribe(self, audio_path: Path) -> TranscriptionResult:
        model = await self._load_model()

        def run() -> TranscriptionResult:
            segments, info = model.transcribe(
                str(audio_path),
                beam_size=5,
                vad_filter=True,
                condition_on_previous_text=True,
            )
            text = " ".join(segment.text.strip() for segment in segments if segment.text.strip())
            return TranscriptionResult(text=text, language=info.language or "en")

        return await asyncio.to_thread(run)
