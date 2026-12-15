"""Tests for Audio Synthesis and Track Listing."""

from __future__ import annotations

from fastapi.testclient import TestClient


def test_audio_synthesize_rejects_without_authorization(client: TestClient) -> None:
    """Verify synthesis is rejected with 403 when consent confirmation is false."""
    payload = {
        "text": "Emergency escape dialogue",
        "voice_model": "default_escort",
        "authorized_voice": False,
    }
    response = client.post("/api/v1/audio/synthesize", json=payload)
    assert response.status_code == 403
    assert "authorization consent" in response.json()["detail"].lower()


def test_audio_synthesize_dry_run_success(client: TestClient) -> None:
    """Verify synthesis normalizes .mp3 output filename to .wav and succeeds."""
    payload = {
        "text": "Hey, there is an urgent water leak in the apartment! Please call back immediately.",
        "voice_model": "",
        "authorized_voice": True,
        "output_filename": "test_peer_landlord.mp3",
    }
    response = client.post("/api/v1/audio/synthesize", json=payload)
    assert response.status_code == 200
    data = response.json()
    assert data["status"] == "success"
    assert data["audio_url"] == "/api/v1/audio/tracks/test_peer_landlord.wav"
    assert data["duration_seconds"] > 0


def test_audio_synthesize_rejects_invalid_filename(client: TestClient) -> None:
    """Verify path traversal or disallowed filename extensions return HTTP 400."""
    for bad_name in ("../escape.exe", "nested/file.wav", "script.exe", ".wav"):
        payload = {
            "text": "Emergency escape dialogue",
            "voice_model": "",
            "authorized_voice": True,
            "output_filename": bad_name,
        }
        response = client.post("/api/v1/audio/synthesize", json=payload)
        assert response.status_code == 400


def test_list_audio_tracks(client: TestClient) -> None:
    """Verify audio tracks endpoint returns the 5 bundled ringtones."""
    response = client.get("/api/v1/audio/tracks")
    assert response.status_code == 200
    tracks = response.json()
    assert len(tracks) >= 5
    filenames = {t["filename"] for t in tracks}
    expected = {
        "ringtone_telephone.mp3",
        "ringtone_ringing.mp3",
        "ringtone_classic.mp3",
        "ringtone_modern1.mp3",
        "ringtone_modern2.mp3",
    }
    assert expected.issubset(filenames)
    assert "ringtone_ios.mp3" not in filenames
    assert "ringtone_android.mp3" not in filenames
