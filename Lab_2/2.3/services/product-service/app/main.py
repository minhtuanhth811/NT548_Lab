"""Product microservice: manages product catalog and stock."""

from typing import Dict, List

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field

app = FastAPI(title="Product Service", version="1.0.0")


class Product(BaseModel):
    id: str
    name: str
    price: float = Field(..., gt=0)
    stock: int = Field(..., ge=0)


class ProductCreate(BaseModel):
    id: str = Field(..., min_length=1, max_length=64)
    name: str = Field(..., min_length=1, max_length=120)
    price: float = Field(..., gt=0)
    stock: int = Field(..., ge=0)


INITIAL_PRODUCTS: Dict[str, Product] = {
    "p-101": Product(id="p-101", name="DevOps Handbook", price=35.0, stock=20),
    "p-102": Product(id="p-102", name="Kubernetes Up and Running", price=42.0, stock=15),
    "p-103": Product(id="p-103", name="Terraform Up and Running", price=39.0, stock=10),
}

_catalog: Dict[str, Product] = {
    pid: prod.model_copy() for pid, prod in INITIAL_PRODUCTS.items()
}


def reset_catalog() -> None:
    """Restore catalog to deterministic initial state (used in tests)."""
    _catalog.clear()
    for pid, prod in INITIAL_PRODUCTS.items():
        _catalog[pid] = prod.model_copy()


@app.get("/health")
def health() -> Dict[str, str]:
    return {"status": "ok", "service": "product-service"}


@app.get("/products", response_model=List[Product])
def list_products() -> List[Product]:
    return list(_catalog.values())


@app.get("/products/{product_id}", response_model=Product)
def get_product(product_id: str) -> Product:
    product = _catalog.get(product_id)
    if product is None:
        raise HTTPException(status_code=404, detail="Product not found")
    return product


@app.post("/products", response_model=Product, status_code=201)
def create_product(payload: ProductCreate) -> Product:
    if payload.id in _catalog:
        raise HTTPException(status_code=409, detail="Product already exists")
    product = Product(**payload.model_dump())
    _catalog[product.id] = product
    return product
