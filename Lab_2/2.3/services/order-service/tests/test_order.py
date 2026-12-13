"""Unit tests for order-service."""

from unittest.mock import MagicMock, patch

import httpx
import pytest
from fastapi.testclient import TestClient

from app.main import app, product_url, reset_orders

client = TestClient(app)


def setup_function() -> None:
    reset_orders()


def test_health() -> None:
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok", "service": "order-service"}


def test_create_and_list_order_success() -> None:
    mock_resp = MagicMock(status_code=200)
    mock_resp.json.return_value = {
        "id": "p-101",
        "name": "DevOps Handbook",
        "price": 35.0,
        "stock": 20,
    }
    with patch("app.main.httpx.get", return_value=mock_resp):
        created = client.post(
            "/orders",
            json={"product_id": "p-101", "quantity": 2, "customer_name": "Huy Pham"},
        )
    assert created.status_code == 201
    body = created.json()
    assert body["order_id"] == "ord-0001"
    assert body["total_price"] == 70.0
    assert body["status"] == "CONFIRMED"

    listed = client.get("/orders")
    assert listed.status_code == 200
    assert len(listed.json()) == 1


def test_create_order_insufficient_stock() -> None:
    mock_resp = MagicMock(status_code=200)
    mock_resp.json.return_value = {
        "id": "p-103",
        "name": "Terraform Up and Running",
        "price": 39.0,
        "stock": 1,
    }
    with patch("app.main.httpx.get", return_value=mock_resp):
        response = client.post(
            "/orders",
            json={"product_id": "p-103", "quantity": 5, "customer_name": "Huy Pham"},
        )
    assert response.status_code == 400


def test_create_order_product_not_found() -> None:
    mock_resp = MagicMock(status_code=404)
    with patch("app.main.httpx.get", return_value=mock_resp):
        response = client.post(
            "/orders",
            json={"product_id": "missing", "quantity": 1, "customer_name": "Huy Pham"},
        )
    assert response.status_code == 404


def test_create_order_product_service_down() -> None:
    with patch("app.main.httpx.get", side_effect=httpx.ConnectError("connection refused")):
        response = client.post(
            "/orders",
            json={"product_id": "p-101", "quantity": 1, "customer_name": "Huy Pham"},
        )
    assert response.status_code == 503


def test_reject_http_override(monkeypatch):
    monkeypatch.setenv("PRODUCT_SERVICE_URL", "http://example.test")
    with pytest.raises(ValueError, match="HTTPS"):
        product_url()
