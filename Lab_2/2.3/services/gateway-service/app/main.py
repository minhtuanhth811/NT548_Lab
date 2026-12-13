"""API Gateway microservice: single entry point routing requests to product and order services."""

import os
from typing import Any, Dict

import httpx
from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import JSONResponse

app = FastAPI(title="API Gateway Service", version="1.0.0")


def downstream_url(variable: str, default: str) -> str:
    url = httpx.URL(os.getenv(variable, default))
    if url.scheme != "https" or not url.host:
        raise ValueError(f"{variable} must be an absolute HTTPS URL")
    return str(url).rstrip("/")


PRODUCT_SERVICE_URL = downstream_url("PRODUCT_SERVICE_URL", "https://product-service:8001")
ORDER_SERVICE_URL = downstream_url("ORDER_SERVICE_URL", "https://order-service:8002")
GATEWAY_TIMEOUT_SECONDS = float(os.getenv("GATEWAY_TIMEOUT_SECONDS", "3.0"))


def _probe_downstream(base_url: str) -> str:
    try:
        resp = httpx.get(f"{base_url}/health", timeout=GATEWAY_TIMEOUT_SECONDS)
        return "up" if resp.status_code == 200 else f"http_{resp.status_code}"
    except httpx.HTTPError:
        return "down"


def _forward_json(method: str, target_url: str, payload: Any = None) -> JSONResponse:
    try:
        response = httpx.request(
            method=method,
            url=target_url,
            json=payload,
            timeout=GATEWAY_TIMEOUT_SECONDS,
        )
    except httpx.HTTPError as exc:
        raise HTTPException(
            status_code=503,
            detail=f"Downstream service unavailable: {exc}",
        ) from exc

    return JSONResponse(status_code=response.status_code, content=response.json())


@app.get("/health")
def health() -> Dict[str, Any]:
    return {
        "status": "ok",
        "service": "gateway-service",
        "downstream": {
            "product-service": _probe_downstream(PRODUCT_SERVICE_URL),
            "order-service": _probe_downstream(ORDER_SERVICE_URL),
        },
    }


@app.get("/api/products")
def gateway_list_products() -> JSONResponse:
    return _forward_json("GET", f"{PRODUCT_SERVICE_URL}/products")


@app.get("/api/products/{product_id}")
def gateway_get_product(product_id: str) -> JSONResponse:
    return _forward_json("GET", f"{PRODUCT_SERVICE_URL}/products/{product_id}")


@app.post("/api/products")
async def gateway_create_product(request: Request) -> JSONResponse:
    body = await request.json()
    return _forward_json("POST", f"{PRODUCT_SERVICE_URL}/products", payload=body)


@app.get("/api/orders")
def gateway_list_orders() -> JSONResponse:
    return _forward_json("GET", f"{ORDER_SERVICE_URL}/orders")


@app.post("/api/orders")
async def gateway_create_order(request: Request) -> JSONResponse:
    body = await request.json()
    return _forward_json("POST", f"{ORDER_SERVICE_URL}/orders", payload=body)
