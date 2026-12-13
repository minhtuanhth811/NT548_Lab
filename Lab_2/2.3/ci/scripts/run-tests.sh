#!/usr/bin/env bash
set -euo pipefail

PYTHON_BIN="${PYTHON_BIN:-/opt/test-venv/bin/python}"
PYTEST_BIN="${PYTEST_BIN:-/opt/test-venv/bin/pytest}"

mkdir -p reports

for svc in product order gateway; do
    svc_dir="services/${svc}-service"
    echo "=== Running pytest for ${svc}-service ==="
    (
        cd "${svc_dir}"
        PYTHONPATH=. "${PYTEST_BIN}" -v \
            --junitxml="../../reports/junit-${svc}.xml" \
            --cov=app \
            --cov-report=term-missing \
            --cov-report="xml:../../reports/coverage-${svc}.xml"
    )
    "${PYTHON_BIN}" - "reports/coverage-${svc}.xml" "services/${svc}-service/app/" <<'PY'
import pathlib, re, sys
cov_file = pathlib.Path(sys.argv[1])
prefix = sys.argv[2]
text = cov_file.read_text(encoding="utf-8")
text = re.sub(r"<source>.*?</source>", "<source>.</source>", text)
text = text.replace('filename="', f'filename="{prefix}')
cov_file.write_text(text, encoding="utf-8")
PY
done
