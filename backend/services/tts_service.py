from pathlib import Path
import asyncio
import tempfile


EDGE_VOICES = {
    "ta": "ta-IN-PallaviNeural",
    "hi": "hi-IN-SwaraNeural",
    "en": "en-US-JennyNeural",
}


class TTSService:
    async def generate_speech(self, text: str, language: str, output_path: Path) -> Path:
        if language not in EDGE_VOICES:
            raise RuntimeError("Unsupported voice language.")
        try:
            import edge_tts
        except ImportError as exc:
            raise RuntimeError("edge-tts is not installed. Run pip install -r backend/requirements.txt.") from exc

        output_path.parent.mkdir(parents=True, exist_ok=True)
        chunks = list(self._split_text(text))
        if len(chunks) == 1:
            communicate = edge_tts.Communicate(chunks[0], EDGE_VOICES[language])
            await communicate.save(str(output_path))
        else:
            with tempfile.TemporaryDirectory() as temp_dir:
                temp_path = Path(temp_dir)
                part_paths = []
                for index, chunk in enumerate(chunks):
                    part = temp_path / f"part_{index:04d}.mp3"
                    communicate = edge_tts.Communicate(chunk, EDGE_VOICES[language])
                    await communicate.save(str(part))
                    part_paths.append(part)

                concat_file = temp_path / "concat.txt"
                concat_file.write_text(
                    "\n".join(f"file '{part.as_posix()}'" for part in part_paths),
                    encoding="utf-8",
                )
                process = await asyncio.create_subprocess_exec(
                    "ffmpeg",
                    "-y",
                    "-f",
                    "concat",
                    "-safe",
                    "0",
                    "-i",
                    str(concat_file),
                    "-c",
                    "copy",
                    str(output_path),
                    stdout=asyncio.subprocess.PIPE,
                    stderr=asyncio.subprocess.PIPE,
                )
                _, stderr = await process.communicate()
                if process.returncode != 0:
                    detail = stderr.decode("utf-8", errors="ignore").strip()
                    raise RuntimeError(f"Generated audio concatenation failed: {detail or 'unknown error'}")
        if not output_path.exists() or output_path.stat().st_size == 0:
            raise RuntimeError("Voice generation completed without producing audio.")
        return output_path

    def _split_text(self, text: str, max_chars: int = 2800):
        sentences = text.replace("\n", " ").split(". ")
        chunk = ""
        for sentence in sentences:
            candidate = f"{chunk}. {sentence}" if chunk else sentence
            if len(candidate) > max_chars and chunk:
                yield chunk.strip()
                chunk = sentence
            else:
                chunk = candidate
        if chunk.strip():
            yield chunk.strip()
