"""Tests for Caller Persona Endpoints."""

from __future__ import annotations

from fastapi.testclient import TestClient
from sqlalchemy.orm import Session

from app.models import Persona
from app.services.persona_service import PersonaService


def test_list_personas_starts_empty(client: TestClient) -> None:
    """Verify no caller personas are seeded by default."""
    response = client.get("/api/v1/personas")
    assert response.status_code == 200
    assert response.json() == []


def test_get_persona_by_id(client: TestClient) -> None:
    """Verify user-created persona lookup by ID."""
    created = client.post(
        "/api/v1/personas",
        json={"id": "doctor_smith", "name": "Dr. Smith", "number": "+1 (555) 765-4321"},
    )
    assert created.status_code == 201

    response = client.get("/api/v1/personas/doctor_smith")
    assert response.status_code == 200
    assert response.json()["name"] == "Dr. Smith"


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
    """Verify 409 Conflict when attempting to create a duplicate caller."""
    payload = {
        "id": "custom_duplicate",
        "name": "A caller",
        "number": "+1 (555) 000-0000",
    }
    assert client.post("/api/v1/personas", json=payload).status_code == 201
    response = client.post("/api/v1/personas", json=payload)
    assert response.status_code == 409


def test_update_persona(client: TestClient) -> None:
    """Verify updating a user-created persona."""
    client.post(
        "/api/v1/personas",
        json={"id": "custom_contact", "name": "Sam", "number": "+1 (555) 123-4567"},
    )
    update_payload = {"name": "Sam M.", "relationship": "Trusted Contact"}
    response = client.put("/api/v1/personas/custom_contact", json=update_payload)
    assert response.status_code == 200
    data = response.json()
    assert data["name"] == "Sam M."
    assert data["relationship"] == "Trusted Contact"


def test_legacy_default_personas_are_not_available(client: TestClient) -> None:
    """Verify old built-in contacts are not present in the API."""
    response = client.get("/api/v1/personas/riley_morgan")
    assert response.status_code == 404


def test_legacy_default_cleanup_preserves_custom_callers(db_session: Session) -> None:
    """Verify startup cleanup removes old defaults without deleting user data."""
    db_session.add_all(
        [
            Persona(
                id="riley_morgan",
                name="Riley Morgan",
                number="+1 (555) 234-5678",
                is_custom=False,
            ),
            Persona(
                id="custom_contact",
                name="My Contact",
                number="+1 (555) 123-4567",
                is_custom=True,
            ),
        ]
    )
    db_session.commit()

    PersonaService.remove_legacy_default_personas(db_session)

    assert PersonaService.get_by_id(db_session, "riley_morgan") is None
    assert PersonaService.get_by_id(db_session, "custom_contact") is not None
