#!/usr/bin/env bash
# Bootstrap a private lab CA once. Only its public certificate goes to Kubernetes.
set -euo pipefail
ns=${K8S_NAMESPACE:?missing namespace}
k=(kubectl -n "$ns")
if [[ -n "$("${k[@]}" get configmap lab23-internal-ca --ignore-not-found -o name)" ]]; then
    for svc in product-service order-service; do
        "${k[@]}" get secret "$svc-tls" -o jsonpath='{.data.tls\.crt}' |
            base64 -d | openssl x509 -noout -checkend 86400 -checkhost "$svc"
    done
    exit 0
fi

umask 077
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 365 \
    -subj /CN=lab23-internal-ca -addext 'basicConstraints=critical,CA:TRUE' \
    -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout ca.key -out ca.crt
for svc in product-service order-service; do
    openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
        -subj "/CN=$svc" -keyout "$svc.key" -out "$svc.csr"
    printf 'subjectAltName=DNS:%s\nbasicConstraints=critical,CA:FALSE\nextendedKeyUsage=serverAuth\n' "$svc" > leaf.ext
    openssl x509 -req -in "$svc.csr" -CA ca.crt -CAkey ca.key -CAcreateserial \
        -days 365 -extfile leaf.ext -out "$svc.crt"
    openssl verify -CAfile ca.crt -verify_hostname "$svc" "$svc.crt"
    "${k[@]}" create secret tls "$svc-tls" --cert="$svc.crt" --key="$svc.key"
done
"${k[@]}" create configmap lab23-internal-ca --from-file=ca.crt
