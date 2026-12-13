#!/usr/bin/env bash
set -euo pipefail

BASE_URL="${1:-http://127.0.0.1:18081}"
BASE_URL="${BASE_URL%/}"

echo "==> Running end-to-end microservices smoke test against ${BASE_URL}"

echo "[1/4] Checking Gateway & downstream service health (waiting for 3 consecutive healthy probes)..."
CONSECUTIVE_OK=0
for attempt in $(seq 1 15); do
    HEALTH_JSON="$(curl -fsS "${BASE_URL}/health" 2>/dev/null || true)"
    echo "      [attempt ${attempt}] ${HEALTH_JSON}"
    if echo "${HEALTH_JSON}" | jq -e '.status == "ok" and .downstream["product-service"] == "up" and .downstream["order-service"] == "up"' >/dev/null 2>&1; then
        CONSECUTIVE_OK=$((CONSECUTIVE_OK + 1))
        if [ "${CONSECUTIVE_OK}" -ge 3 ]; then
            break
        fi
    else
        CONSECUTIVE_OK=0
    fi
    sleep 2
done
test "${CONSECUTIVE_OK}" -ge 3

echo "[2/4] Listing products through Gateway -> Product Service..."
PRODUCTS_JSON="$(curl -fsS "${BASE_URL}/api/products")"
COUNT="$(echo "${PRODUCTS_JSON}" | jq 'length')"
echo "      Found ${COUNT} products"
test "${COUNT}" -ge 3

echo "[3/4] Creating order through Gateway -> Order Service -> Product Service..."
ORDER_JSON="$(curl -fsS -X POST "${BASE_URL}/api/orders" \
  -H "Content-Type: application/json" \
  -d '{"product_id":"p-101","quantity":2,"customer_name":"NT548 Smoke Test"}')"
echo "      ${ORDER_JSON}"
echo "${ORDER_JSON}" | jq -e '.status == "CONFIRMED" and .total_price == 70' >/dev/null

echo "[4/4] Verifying order persistence via Gateway -> Order Service..."
ORDERS_JSON="$(curl -fsS "${BASE_URL}/api/orders")"
ORDER_COUNT="$(echo "${ORDERS_JSON}" | jq 'length')"
echo "      Total orders recorded: ${ORDER_COUNT}"
test "${ORDER_COUNT}" -ge 1

echo "==> Smoke test PASSED!"
