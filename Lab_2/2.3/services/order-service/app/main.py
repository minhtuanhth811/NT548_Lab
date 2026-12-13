"""Order microservice: creates orders after validating product details via product-service."""

import os
from typing import Any, Dict, List

import httpx
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

app = FastAPI(title="Order Service", version="1.0.0")


def product_url() -> str:
    url = httpx.URL(os.getenv("PRODUCT_SERVICE_URL", "https://product-service:8001"))
    if url.scheme != "https" or not url.host:
        raise ValueError("PRODUCT_SERVICE_URL must be an absolute HTTPS URL")
    return str(url).rstrip("/")


PRODUCT_SERVICE_URL = product_url()
REQUEST_TIMEOUT_SECONDS = float(os.getenv("REQUEST_TIMEOUT_SECONDS", "3.0"))


class OrderCreate(BaseModel):
    product_id: str = Field(..., min_length=1, max_length=64)
    quantity: int = Field(..., gt=0, le=100)
    customer_name: str = Field(..., min_length=1, max_length=120)


class Order(BaseModel):
    order_id: str
    product_id: str
    product_name: str
    quantity: int
    unit_price: float
    total_price: float
    customer_name: str
    status: str = "CONFIRMED"


_orders: List[Order] = []


def reset_orders() -> None:
    """Clear in-memory orders (used in unit tests)."""
    _orders.clear()


def fetch_product(product_id: str) -> Dict[str, Any]:
    """Query product-service over internal Kubernetes Service DNS."""
    url = f"{PRODUCT_SERVICE_URL}/products/{product_id}"
    try:
        response = httpx.get(url, timeout=REQUEST_TIMEOUT_SECONDS)
    except httpx.HTTPError as exc:
        raise HTTPException(
            status_code=503,
            detail=f"Product service unavailable: {exc}",
        ) from exc

    if response.status_code == 404:
        raise HTTPException(status_code=404, detail="Product not found")
    if response.status_code >= 400:
        raise HTTPException(status_code=502, detail="Unexpected error from product service")
    return response.json()


@app.get("/health")
def health() -> Dict[str, str]:
    return {"status": "ok", "service": "order-service"}


@app.get("/orders", response_model=List[Order])
def list_orders() -> List[Order]:
    return list(_orders)


@app.post("/orders", response_model=Order, status_code=201)
def create_order(payload: OrderCreate) -> Order:
    product = fetch_product(payload.product_id)
    available_stock = int(product.get("stock", 0))
    if payload.quantity > available_stock:
        raise HTTPException(status_code=400, detail="Insufficient product stock")

    unit_price = float(product["price"])
    order = Order(
        order_id=f"ord-{len(_orders) + 1:04d}",
        product_id=payload.product_id,
        product_name=str(product["name"]),
        quantity=payload.quantity,
        unit_price=unit_price,
        total_price=round(unit_price * payload.quantity, 2),
        customer_name=payload.customer_name,
    )
    _orders.append(order)
    return order
