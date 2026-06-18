import asyncio
import hashlib
import os
from pathlib import Path
from typing import Dict, Optional
from uuid import uuid4

from fastapi import BackgroundTasks, FastAPI, File, Form, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse
from pydantic import BaseModel

from services.ffmpeg_service import FFmpegService
from services.translator_service import TranslatorService
from services.tts_service import TTSService
from services.whisper_service import WhisperService


BASE_DIR = Path(__file__).resolve().parent
UPLOAD_DIR = BASE_DIR / "uploads"
GENERATED_DIR = BASE_DIR / "generated"
SUPPORTED_LANGUAGES = {"ta": "Tamil", "hi": "Hindi", "en": "English"}

UPLOAD_DIR.mkdir(exist_ok=True)
GENERATED_DIR.mkdir(exist_ok=True)

app = FastAPI(title="ViStream AI Audio Track Generator", version="1.0.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

ffmpeg = FFmpegService()
whisper = WhisperService()
translator = TranslatorService()
tts = TTSService()

jobs: Dict[str, dict] = {}


class GenerateRequest(BaseModel):
    video_path: str
    language: str


def _safe_language(language: str) -> str:
    code = language.lower().strip()
    if code not in SUPPORTED_LANGUAGES:
        raise HTTPException(status_code=400, detail="Choose Tamil, Hindi, or English.")
    return code


def _video_key(video_path: str) -> str:
    path = Path(video_path)
    try:
        stat = path.stat()
        raw = f"{path.resolve()}:{stat.st_mtime_ns}:{stat.st_size}"
    except OSError:
        raw = video_path
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()[:24]


def _generated_path(video_path: str, language: str) -> Path:
    return GENERATED_DIR / f"{_video_key(video_path)}_{language}.mp3"


def _track_payload(video_path: str, language: str, path: Path) -> dict:
    return {
        "language": language,
        "label": f"{SUPPORTED_LANGUAGES[language]} AI Audio",
        "file_path": str(path.resolve()),
        "exists": path.exists(),
        "video_key": _video_key(video_path),
    }


def _set_job(job_id: str, status: str, stage: str, progress: int, error: Optional[str] = None, result: Optional[dict] = None) -> None:
    jobs[job_id] = {
        **jobs.get(job_id, {}),
        "job_id": job_id,
        "status": status,
        "stage": stage,
        "progress": progress,
        "error": error,
        "result": result,
    }


async def _process_job(job_id: str, video_path: str, language: str) -> None:
    audio_wav: Optional[Path] = None
    try:
        output = _generated_path(video_path, language)
        if output.exists():
            _set_job(job_id, "completed", "Complete", 100, result=_track_payload(video_path, language, output))
            return

        source = Path(video_path)
        if not source.exists() or not source.is_file():
            raise RuntimeError("The selected video file could not be found.")

        _set_job(job_id, "running", "Extracting audio...", 10)
        audio_wav = await ffmpeg.extract_audio(source, UPLOAD_DIR / f"{job_id}.wav")

        _set_job(job_id, "running", "Transcribing...", 35)
        transcript = await whisper.transcribe(audio_wav)
        if not transcript.text.strip():
            raise RuntimeError("No speech was detected in the source video.")

        _set_job(job_id, "running", "Translating...", 65)
        translated = await translator.translate(transcript.text, language, transcript.language)

        _set_job(job_id, "running", "Generating Voice...", 85)
        await tts.generate_speech(translated, language, output)

        _set_job(job_id, "completed", "Complete", 100, result=_track_payload(video_path, language, output))
    except Exception as exc:
        _set_job(job_id, "failed", "Failed", 100, error=str(exc))
    finally:
        if audio_wav and audio_wav.exists():
            try:
                audio_wav.unlink()
            except OSError:
                pass


@app.get("/health")
async def health() -> dict:
    ffmpeg_available = await ffmpeg.is_available()
    return {
        "status": "ok" if ffmpeg_available else "degraded",
        "ffmpeg": ffmpeg_available,
        "generated_dir": str(GENERATED_DIR.resolve()),
    }


@app.get("/audio-tracks")
async def list_audio_tracks(video_path: str) -> dict:
    tracks = [
        _track_payload(video_path, language, _generated_path(video_path, language))
        for language in SUPPORTED_LANGUAGES
        if _generated_path(video_path, language).exists()
    ]
    return {"tracks": tracks}


@app.post("/audio-tracks/generate")
async def generate_audio_track(request: GenerateRequest, background_tasks: BackgroundTasks) -> dict:
    language = _safe_language(request.language)
    output = _generated_path(request.video_path, language)
    if output.exists():
        return {
            "job_id": None,
            "status": "completed",
            "stage": "Complete",
            "progress": 100,
            "result": _track_payload(request.video_path, language, output),
        }

    if not await ffmpeg.is_available():
        raise HTTPException(status_code=503, detail="FFmpeg was not found. Install FFmpeg and ensure it is available on PATH.")

    job_id = uuid4().hex
    _set_job(job_id, "queued", "Generating audio...", 0)
    background_tasks.add_task(_process_job, job_id, request.video_path, language)
    return jobs[job_id]


@app.post("/audio-tracks/upload")
async def upload_and_generate(
    background_tasks: BackgroundTasks,
    language: str = Form(...),
    file: UploadFile = File(...),
) -> dict:
    code = _safe_language(language)
    suffix = Path(file.filename or "video").suffix or ".mp4"
    upload_path = UPLOAD_DIR / f"{uuid4().hex}{suffix}"
    with upload_path.open("wb") as handle:
        while chunk := await file.read(1024 * 1024):
            handle.write(chunk)
    return await generate_audio_track(GenerateRequest(video_path=str(upload_path), language=code), background_tasks)


@app.get("/jobs/{job_id}")
async def job_status(job_id: str) -> dict:
    job = jobs.get(job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Job was not found.")
    return job


@app.get("/generated/{file_name}")
async def generated_file(file_name: str) -> FileResponse:
    path = (GENERATED_DIR / os.path.basename(file_name)).resolve()
    if GENERATED_DIR.resolve() not in path.parents or not path.exists():
        raise HTTPException(status_code=404, detail="Generated audio was not found.")
    return FileResponse(path, media_type="audio/mpeg", filename=path.name)
