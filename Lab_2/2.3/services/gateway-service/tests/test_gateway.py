"""Unit tests for gateway-service."""

from unittest.mock import MagicMock, patch

import httpx
import pytest
from fastapi.testclient import TestClient

from app.main import app, downstream_url

client = TestClient(app)


def test_health_all_up() -> None:
    mock_resp = MagicMock(status_code=200)
    with patch("app.main.httpx.get", return_value=mock_resp):
        response = client.get("/health")
    assert response.status_code == 200
    body = response.json()
    assert body["service"] == "gateway-service"
    assert body["downstream"]["product-service"] == "up"
    assert body["downstream"]["order-service"] == "up"


def test_health_downstream_down() -> None:
    with patch("app.main.httpx.get", side_effect=httpx.ConnectError("unreachable")):
        response = client.get("/health")
    assert response.status_code == 200
    assert response.json()["downstream"]["product-service"] == "down"


def test_gateway_list_and_get_products() -> None:
    list_resp = MagicMock(status_code=200)
    list_resp.json.return_value = [{"id": "p-101", "name": "DevOps Handbook"}]
    with patch("app.main.httpx.request", return_value=list_resp):
        resp = client.get("/api/products")
    assert resp.status_code == 200
    assert resp.json()[0]["id"] == "p-101"

    item_resp = MagicMock(status_code=200)
    item_resp.json.return_value = {"id": "p-101", "name": "DevOps Handbook"}
    with patch("app.main.httpx.request", return_value=item_resp):
        resp = client.get("/api/products/p-101")
    assert resp.status_code == 200


def test_gateway_create_product_and_order() -> None:
    prod_resp = MagicMock(status_code=201)
    prod_resp.json.return_value = {"id": "p-999", "name": "Helm Guide", "price": 25.0, "stock": 5}
    with patch("app.main.httpx.request", return_value=prod_resp):
        resp = client.post(
            "/api/products",
            json={"id": "p-999", "name": "Helm Guide", "price": 25.0, "stock": 5},
        )
    assert resp.status_code == 201

    order_resp = MagicMock(status_code=201)
    order_resp.json.return_value = {"order_id": "ord-0001", "status": "CONFIRMED"}
    with patch("app.main.httpx.request", return_value=order_resp):
        resp = client.post(
            "/api/orders",
            json={"product_id": "p-999", "quantity": 1, "customer_name": "Huy"},
        )
    assert resp.status_code == 201


def test_gateway_list_orders_and_downstream_error() -> None:
    orders_resp = MagicMock(status_code=200)
    orders_resp.json.return_value = []
    with patch("app.main.httpx.request", return_value=orders_resp):
        resp = client.get("/api/orders")
    assert resp.status_code == 200

    with patch("app.main.httpx.request", side_effect=httpx.ConnectError("refused")):
        err = client.get("/api/orders")
    assert err.status_code == 503


@pytest.mark.parametrize("variable", ["PRODUCT_SERVICE_URL", "ORDER_SERVICE_URL"])
def test_reject_http_override(monkeypatch, variable):
    monkeypatch.setenv(variable, "http://example.test")
    with pytest.raises(ValueError, match="HTTPS"):
        downstream_url(variable, "https://example.test")
