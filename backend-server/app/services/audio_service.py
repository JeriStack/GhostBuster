"""Audio Synthesis and Asset Service."""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path
from typing import Dict, Any, List, Optional
from app.config import settings
from app.schemas import AudioSynthesizeRequest, AudioSynthesizeResponse


class InvalidAudioFilenameError(ValueError):
    """Raised when a requested audio output filename is invalid or unsafe."""


class ConsentRequiredError(ValueError):
    """Raised when audio synthesis is requested without speaker authorization consent."""


class AudioBackendService:
    """Service interfacing with backend-tools voice synthesis scripts."""

    BACKEND_DIR = Path(__file__).resolve().parent.parent.parent
    ROOT_DIR = BACKEND_DIR.parent
    TTS_SCRIPT = ROOT_DIR / "backend-tools" / "scripts" / "text_to_speech.py"
    _VALID_BASENAME_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]*$")
    _ALLOWED_EXTENSIONS = {"", ".wav", ".mp3"}

    @classmethod
    def _resolve_output_dir(cls) -> Path:
        configured = Path(settings.audio_output_dir)
        if configured.is_absolute():
            return configured
        return (cls.BACKEND_DIR / configured).resolve()

    @classmethod
    def _normalize_output_filename(cls, raw_filename: Optional[str], text: str) -> str:
        """Validate a caller-supplied filename and normalize it to a safe .wav basename."""
        if raw_filename is None or raw_filename == "":
            return f"dialogue_{abs(hash(text)) % 100000}.wav"

        if "/" in raw_filename or "\\" in raw_filename or ".." in raw_filename:
            raise InvalidAudioFilenameError(
                "Invalid output_filename: path separators and '..' are not allowed."
            )

        if raw_filename.endswith(".") or not cls._VALID_BASENAME_RE.fullmatch(raw_filename):
            raise InvalidAudioFilenameError(
                "Invalid output_filename: only letters, digits, '_', '-', and '.' are allowed."
            )

        path_obj = Path(raw_filename)
        ext = path_obj.suffix.lower()
        if ext not in cls._ALLOWED_EXTENSIONS:
            raise InvalidAudioFilenameError(
                f"Unsupported audio extension '{ext}'. Allowed extensions: .wav, .mp3."
            )

        if ext == "":
            return f"{raw_filename}.wav"
        return f"{path_obj.stem}.wav"

    @classmethod
    def synthesize_speech(cls, request: AudioSynthesizeRequest) -> AudioSynthesizeResponse:
        """Trigger text-to-speech generation with consent enforcement."""
        if not request.authorized_voice:
            raise ConsentRequiredError(
                "Speaker authorization consent is strictly required for audio synthesis."
            )

        filename = cls._normalize_output_filename(request.output_filename, request.text)
        output_file = cls._resolve_output_dir() / filename

        # Invoke the backend-tools TTS script
        cmd = [
            sys.executable,
            str(cls.TTS_SCRIPT),
            "--text",
            request.text,
            "--voice-model",
            request.voice_model,
            "--output-file",
            str(output_file),
            "--authorized-voice",
            "--dry-run",
        ]

        result = subprocess.run(cmd, capture_output=True, text=True)

        if result.returncode != 0:
            raise RuntimeError(f"TTS Script failed: {result.stderr.strip()}")

        # Approximate speech duration: ~150 words per minute (2.5 words/sec)
        word_count = len(request.text.split())
        estimated_duration = max(3.0, round(word_count / 2.5, 1))

        return AudioSynthesizeResponse(
            status="success",
            message="Dialogue audio synthesized successfully (dry-run validated).",
            voice_model=request.voice_model,
            audio_url=f"/api/v1/audio/tracks/{filename}",
            duration_seconds=estimated_duration,
        )

    @classmethod
    def list_available_tracks(cls) -> List[Dict[str, Any]]:
        """List pre-packaged and generated audio tracks."""
        frontend_audio = cls.ROOT_DIR / "frontend-client" / "assets" / "audio"
        tracks = []

        if frontend_audio.exists():
            for f in sorted(frontend_audio.glob("*.mp3")):
                tracks.append({
                    "filename": f.name,
                    "type": "ringtone" if "ringtone" in f.name else "dialogue",
                    "path": f"assets/audio/{f.name}",
                })

        # Add default virtual assets even if binary files are not checked in
        defaults = [
            {
                "filename": "ringtone_telephone.mp3",
                "type": "ringtone",
                "path": "assets/audio/ringtone_telephone.mp3",
            },
            {
                "filename": "ringtone_ringing.mp3",
                "type": "ringtone",
                "path": "assets/audio/ringtone_ringing.mp3",
            },
            {
                "filename": "ringtone_classic.mp3",
                "type": "ringtone",
                "path": "assets/audio/ringtone_classic.mp3",
            },
            {
                "filename": "ringtone_modern1.mp3",
                "type": "ringtone",
                "path": "assets/audio/ringtone_modern1.mp3",
            },
            {
                "filename": "ringtone_modern2.mp3",
                "type": "ringtone",
                "path": "assets/audio/ringtone_modern2.mp3",
            },
            {"filename": "peer_mom.mp3", "type": "dialogue", "path": "assets/audio/peer_mom.mp3"},
            {
                "filename": "peer_landlord.mp3",
                "type": "dialogue",
                "path": "assets/audio/peer_landlord.mp3",
            },
        ]
        existing_filenames = {t["filename"] for t in tracks}
        for d in defaults:
            if d["filename"] not in existing_filenames:
                tracks.append(d)

        return tracks
