"""Tests for Caller Persona Endpoints."""

from __future__ import annotations

from fastapi.testclient import TestClient


def test_list_personas_returns_defaults(client: TestClient) -> None:
    """Verify default seeded personas match Flutter's 3 canonical personas."""
    response = client.get("/api/v1/personas")
    assert response.status_code == 200
    personas = response.json()
    assert len(personas) == 3
    by_id = {p["id"]: p for p in personas}
    assert set(by_id) == {"riley_morgan", "landlord", "work_boss"}
    assert "mom" not in by_id
    assert by_id["riley_morgan"]["ringtone"] == "telephone"
    assert by_id["landlord"]["ringtone"] == "classic"
    assert by_id["work_boss"]["ringtone"] == "modern1"


def test_get_persona_by_id(client: TestClient) -> None:
    """Verify single persona lookup by ID."""
    response = client.get("/api/v1/personas/riley_morgan")
    assert response.status_code == 200
    data = response.json()
    assert data["name"] == "Riley Morgan"
    assert data["number"] == "+1 (555) 234-5678"
    assert data["relationship"] == "Emergency contact"
    assert data["ringtone"] == "telephone"


def test_get_persona_not_found(client: TestClient) -> None:
    """Verify 404 is returned for non-existent persona."""
    response = client.get("/api/v1/personas/non_existent_persona")
    assert response.status_code == 404


def test_create_custom_persona(client: TestClient) -> None:
    """Verify creating a custom caller persona."""
    payload = {
        "id": "doctor_smith",
        "name": "Dr. Smith (Clinic)",
        "number": "+1 (555) 765-4321",
        "relationship": "Physician",
        "voice_style": "CLINICAL",
        "ringtone": "classic",
    }
    response = client.post("/api/v1/personas", json=payload)
    assert response.status_code == 201
    data = response.json()
    assert data["id"] == "doctor_smith"
    assert data["name"] == "Dr. Smith (Clinic)"
    assert data["is_custom"] is True


def test_create_duplicate_persona_conflict(client: TestClient) -> None:
    """Verify 409 Conflict when attempting to create duplicate persona ID."""
    payload = {
        "id": "riley_morgan",
        "name": "Duplicate Riley",
        "number": "+1 (555) 000-0000",
    }
    response = client.post("/api/v1/personas", json=payload)
    assert response.status_code == 409


def test_update_persona(client: TestClient) -> None:
    """Verify updating persona fields."""
    update_payload = {"name": "Riley M.", "relationship": "Trusted Contact"}
    response = client.put("/api/v1/personas/riley_morgan", json=update_payload)
    assert response.status_code == 200
    data = response.json()
    assert data["name"] == "Riley M."
    assert data["relationship"] == "Trusted Contact"


def test_delete_default_persona_prohibited(client: TestClient) -> None:
    """Verify default built-in personas cannot be deleted."""
    response = client.delete("/api/v1/personas/riley_morgan")
    assert response.status_code == 400
    assert "built-in" in response.json()["detail"].lower()
