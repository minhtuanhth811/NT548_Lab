"""Unit tests for product-service."""

from fastapi.testclient import TestClient

from app.main import app, reset_catalog

client = TestClient(app)


def setup_function() -> None:
    reset_catalog()


def test_health() -> None:
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok", "service": "product-service"}


def test_list_products() -> None:
    response = client.get("/products")
    assert response.status_code == 200
    items = response.json()
    assert len(items) == 3
    assert any(item["id"] == "p-101" for item in items)


def test_get_product_found() -> None:
    response = client.get("/products/p-101")
    assert response.status_code == 200
    assert response.json()["name"] == "DevOps Handbook"


def test_get_product_not_found() -> None:
    response = client.get("/products/does-not-exist")
    assert response.status_code == 404


def test_create_product_success_and_duplicate() -> None:
    payload = {"id": "p-200", "name": "Docker Deep Dive", "price": 29.5, "stock": 12}
    created = client.post("/products", json=payload)
    assert created.status_code == 201
    assert created.json()["id"] == "p-200"

    duplicate = client.post("/products", json=payload)
    assert duplicate.status_code == 409
