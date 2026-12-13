# NT548 - Bài thực hành 02 - Phần 2.3: CI/CD Microservices với Jenkins, SonarQube, Trivy, Docker và Kubernetes

[Về tổng quan Lab 2](../README.md) · [Trang chính](../../README.md) · [Phần 2.1 trên nhánh lab2.1](https://github.com/minhtuanhth811/NT548_Lab/tree/lab2.1/Lab_2/2.1-examples)

Thực hành phần này trên nhánh `lab2.3`. Các bài có thể kế thừa nhau nhưng được tách nhánh để giữ nội dung và các cải tiến, sửa đổi của từng phần. Môi trường Jenkins/k3d bên dưới có cấu hình và bằng chứng kiểm thử riêng; kết quả ở một commit không mặc định xác nhận các thay đổi sau đó.

Tài liệu này hướng dẫn cài đặt môi trường, vận hành pipeline CI/CD và kiểm chứng kết quả triển khai cho **Câu 3 (4 điểm)** của Bài thực hành 02.

---

## 1. Kiến trúc hệ thống

Hệ thống gồm **3 microservices** viết bằng Python (FastAPI) chạy trên **Kubernetes (`k3d` / K3s v1.31.5)**, được tự động hóa hoàn toàn qua **Jenkins**, phân tích chất lượng mã nguồn bằng **SonarQube**, và quét bảo mật bằng **Trivy**:

```text
Git (nhánh lab2.3)
   │
   ▼
Jenkins Pipeline (Lab_2/2.3/Jenkinsfile)
   ├── 1. Verify Agent Toolchain (git, docker, kubectl, trivy, sonar-scanner, pytest)
   ├── 2. Unit Test & Coverage (15 pytest cases + JUnit + Cobertura XML)
   ├── 3. SonarQube Analysis & Quality Gate (http://localhost:19000)
   ├── 4. Docker Build & Push → Local Registry (k3d-lab23-registry.localhost:15000)
   ├── 5. Trivy Security Scan (K8s misconfig + FS vuln/secret + 3 Docker images)
   ├── 6. Deploy to Kubernetes (namespace: lab2-microservices, rolling update)
   └── 7. End-to-End Smoke Test (Gateway → Order Service → Product Service)
```

### Luồng giao tiếp giữa các microservices trong Kubernetes
- **`gateway-service`** (`ClusterIP :8000`, `2 replicas`, exposed qua Traefik Ingress tại `http://127.0.0.1:18081`): nhận request từ bên ngoài (`/health`, `/api/products`, `/api/orders`) và chuyển tiếp tới các service nội bộ.
- **`product-service`** (`ClusterIP :8001`, `2 replicas`): quản lý danh mục sản phẩm và tồn kho (`/products`, `/products/{id}`).
- **`order-service`** (`ClusterIP :8002`, `1 replica`): nhận yêu cầu tạo đơn hàng, **gọi HTTPS nội bộ sang `https://product-service:8001/products/{id}`** qua Kubernetes Service DNS để kiểm tra tồn kho và tính tổng tiền.

---

### HTTPS nội bộ sau Build #9

Gateway gọi Product và Order qua HTTPS. Order cũng xác minh chứng chỉ của Product.
Jenkins chạy `ci/scripts/ensure-tls.sh` để cấp chứng chỉ theo tên DNS của từng Service.
Khóa riêng của CA chỉ tồn tại trong thư mục tạm. Mỗi máy chủ nhận khóa riêng qua Secret của mình.
HTTPX dùng `SSL_CERT_FILE` trỏ tới chứng chỉ CA công khai trong ConfigMap `lab23-internal-ca`.
Cổng HTTP bên ngoài dành cho demo local vẫn giữ nguyên. Số liệu Build #9 là kết quả trước khi bật TLS.
Chứng chỉ có hạn 365 ngày. Với cụm lab tạm thời, hãy tạo lại môi trường trước khi hết hạn.

## 2. Cấu trúc thư mục

```text
Lab_2/2.3/
├── Jenkinsfile                           # Pipeline CI/CD 7 stages
├── sonar-project.properties              # Cấu hình SonarQube cho 3 microservices
├── README.md                             # Tài liệu hướng dẫn & bằng chứng kiểm thử
├── services/
│   ├── requirements-test.txt             # Thư viện chạy pytest + coverage
│   ├── product-service/                  # FastAPI + pytest + non-root Dockerfile
│   ├── order-service/                    # FastAPI (gọi product-service) + pytest + Dockerfile
│   └── gateway-service/                  # API Gateway + pytest + Dockerfile
├── k8s/
│   ├── namespace.yaml                    # Namespace lab2-microservices
│   ├── product-service.yaml              # Deployment (2 replicas, securityContext, probes) + Service
│   ├── order-service.yaml                # Deployment (1 replica, PRODUCT_SERVICE_URL) + Service
│   ├── gateway-service.yaml              # Deployment (2 replicas) + Service
│   └── ingress.yaml                      # Traefik Ingress expose gateway-service
├── ci/
│   ├── Dockerfile.jenkins                # Jenkins LTS + docker-cli + kubectl + trivy + sonar-scanner + pytest
│   ├── docker-compose.ci.yml             # Jenkins (:18080) + SonarQube (:19000) trên network k3d-lab23
│   ├── .env.example                      # Mẫu biến môi trường cục bộ (không commit .env)
│   ├── jenkins/
│   │   ├── plugins.txt                   # Danh sách plugin Jenkins tự động cài
│   │   └── casc.yaml                     # Jenkins Configuration as Code (tự tạo job & kết nối SonarQube)
│   └── scripts/
│       ├── setup-cluster.ps1             # Tạo k3d cluster + local registry + kubeconfig cho Jenkins
│       ├── run-tests.sh                  # Chạy pytest + chuẩn hóa Cobertura coverage XML
│       ├── smoke-test.sh                 # Kiểm thử đầu-cuối qua Gateway → Order → Product
│       └── teardown.ps1                  # Dọn toàn bộ cluster và container CI/CD
└── evidence/                             # Báo cáo lưu vết thực tế (Build #5 fail-gate & Build #9 pass)
```

---

## 3. Yêu cầu môi trường

- **Docker Desktop** (khuyến nghị trống ít nhất 3 GB RAM cho k3d + Jenkins + SonarQube).
- **`kubectl`** và **`k3d`** (đã kiểm thử với `k3d v5.8.3` / `K3s v1.31.5`).
- **Git** và PowerShell (Windows) hoặc Bash (Linux/macOS).

Các cổng mặc định sử dụng (được tách riêng để không xung đột cổng phổ biến):
- `127.0.0.1:18080` — Jenkins Web UI
- `127.0.0.1:19000` — SonarQube Web UI
- `127.0.0.1:18081` — Microservices API Gateway (Traefik Ingress)
- `127.0.0.1:15000` — Local Docker Registry (`k3d-lab23-registry.localhost:15000`)

---

## 4. Hướng dẫn cài đặt và khởi chạy

Mọi lệnh dưới đây chạy từ **gốc repository `NT548_Lab`**.

### Bước 1: Tạo cụm Kubernetes cục bộ và local Docker Registry
```powershell
powershell -ExecutionPolicy Bypass -File .\Lab_2\2.3\ci\scripts\setup-cluster.ps1
```
Kiểm tra node Kubernetes sẵn sàng:
```powershell
kubectl get nodes -o wide
```

### Bước 2: Khởi động SonarQube và Jenkins
```powershell
Copy-Item .\Lab_2\2.3\ci\.env.example .\Lab_2\2.3\ci\.env
docker compose -f .\Lab_2\2.3\ci\docker-compose.ci.yml --env-file .\Lab_2\2.3\ci\.env up -d --build
```
Đợi SonarQube chuyển sang trạng thái `UP` (`http://127.0.0.1:19000/api/system/status`).

### Bước 3: Tạo project & token trên SonarQube, nạp vào Jenkins
1. Truy cập **SonarQube** tại `http://127.0.0.1:19000` (tài khoản mặc định `admin` / `admin`).
2. Tạo project thủ công với key: `nt548-lab2-microservices`.
3. Vào **My Account → Security → Generate Tokens** tạo một `User Token` (ví dụ `jenkins-lab23`).
4. Cập nhật `SONAR_TOKEN=<token_vừa_tạo>` vào file cục bộ `Lab_2/2.3/ci/.env` (file này đã nằm trong `.gitignore`, **không commit lên Git**).
5. Khởi động lại Jenkins để Jenkins Configuration as Code (`casc.yaml`) nạp credential `sonar-token`:
```powershell
docker compose -f .\Lab_2\2.3\ci\docker-compose.ci.yml --env-file .\Lab_2\2.3\ci\.env up -d --force-recreate jenkins
```

### Bước 4: Chạy Pipeline trên Jenkins
1. Mở **Jenkins** tại `http://127.0.0.1:18080` (đăng nhập `admin` / giá trị `JENKINS_ADMIN_PASSWORD` trong `ci/.env`).
2. Chọn job **`NT548 Lab 2.3 - Microservices CI/CD`** (`lab2-microservices-cicd`) đã được tạo sẵn tự động bởi JCasC.
3. Nhấn **Build Now** để chạy toàn bộ 7 stage.

---

## 5. Kết quả kiểm thử thực tế (Đối chứng Fail-Gate và Pass-Gate)

### 5.1. Lần chạy đối chứng bị chặn bởi Trivy Security Gate (Build #5 — commit `73e83de`)
- **Trạng thái ban đầu:** 3 microservices dùng `fastapi==0.115.12` (kéo theo transitive dependency `starlette 0.46.2`).
- **Kết quả:**
  - `Unit Test & Coverage`: PASS (15/15 tests).
  - `SonarQube Analysis & Quality Gate`: PASS (`OK`).
  - `Docker Build & Push`: PASS.
  - **`Trivy Security Scan`: FAIL (exit code 1)** — phát hiện **3 lỗ hổng mức `HIGH`** trong `starlette 0.46.2`:
    - `CVE-2025-62727` (fixed in `0.49.1`) — Starlette DoS via Range header merging
    - `CVE-2026-48818` (fixed in `1.1.0`) — Starlette SSRF/NTLM via UNC paths
    - `CVE-2026-54283` (fixed in `1.3.1`) — Starlette `request.form()` DoS
  - Stage `Deploy to Kubernetes` và `End-to-End Smoke Test` bị **chặn tự động**, chứng minh security gate ngăn image có lỗ hổng đi vào cụm K8s.
- **Lưu vết:** [`evidence/build5-trivy-fail-gate.txt`](./evidence/build5-trivy-fail-gate.txt).

### 5.2. Lần chạy sau khi khắc phục lỗ hổng & chuẩn hóa coverage (Build #9 — commit `2ac380f`)
- **Khắc phục:** Nâng cấp `fastapi==0.168.0` (sử dụng `starlette 1.10.0`) và `uvicorn==0.56.0` trên cả 3 microservices; chuẩn hóa `<source>.</source>` trong Cobertura XML để SonarQube đọc đúng độ phủ test.
- **Kết quả Build #9 (`SUCCESS`, 53.3 giây):**
  1. **Unit Test (`pytest`):** **15/15 PASSED** (`product-service`: 5, `order-service`: 5, `gateway-service`: 5).
  2. **SonarQube (`nt548-lab2-microservices`):**
     - Quality Gate: **`OK` (Passed)**
     - Coverage: **`99.2%`**
     - Bugs: **`0`**, Vulnerabilities: **`0`**, Code Smells: **`0`**, Duplicated Lines: **`0.0%`**
     - Security Hotspots: `3` (do 3 URL HTTP nội bộ `http://product-service:8001` và `http://order-service:8002` giao tiếp trong nội bộ Kubernetes ClusterIP network, không phơi bày ra Internet).
  3. **Trivy `v0.77.0`:**
     - `trivy config k8s/`: **0 HIGH/CRITICAL** (tất cả Deployment chạy `runAsNonRoot: true`, `readOnlyRootFilesystem: true`, `allowPrivilegeEscalation: false`, `drop: [ALL]`, `automountServiceAccountToken: false`).
     - `trivy fs services/`: **0 vulnerabilities, 0 secrets**.
     - `trivy image` (cả 3 images `build-9`): **0 HIGH/CRITICAL** trên cả OS Debian 13.8 lẫn thư viện Python.
  4. **Kubernetes (`namespace: lab2-microservices`):**
     - `deployment/product-service`: `2/2 Ready`
     - `deployment/order-service`: `1/1 Ready`
     - `deployment/gateway-service`: `2/2 Ready`
     - `ingress/gateway-ingress`: Traefik sẵn sàng trên cổng `18081`.
  5. **End-to-End Smoke Test (`smoke-test.sh`):** PASS toàn bộ 4 bước (`GET /health`, `GET /api/products`, `POST /api/orders` gọi liên service `gateway → order → product`, `GET /api/orders`).
- **Lưu vết:** xem thư mục [`evidence/`](./evidence/).

---

## 6. Kiểm tra triển khai thủ công từ máy chủ (Host)

```powershell
# Kiểm tra tài nguyên Kubernetes
kubectl -n lab2-microservices get deployments,pods,svc,ingress -o wide

# Kiểm tra API Gateway và trạng thái downstream microservices
curl.exe -s http://127.0.0.1:18081/health

# Lấy danh sách sản phẩm (Gateway -> Product Service)
curl.exe -s http://127.0.0.1:18081/api/products

# Tạo đơn hàng (Gateway -> Order Service -> Product Service)
curl.exe -s -X POST http://127.0.0.1:18081/api/orders `
  -H "Content-Type: application/json" `
  -d '{\"product_id\":\"p-102\",\"quantity\":1,\"customer_name\":\"Huy Pham\"}'

# Tra cứu lại danh sách đơn hàng
curl.exe -s http://127.0.0.1:18081/api/orders
```

---

## 7. Dọn dẹp môi trường

Sau khi hoàn tất kiểm thử và thu thập ảnh chụp báo cáo, chạy lệnh sau để xóa cụm `k3d`, local registry và dừng Jenkins + SonarQube:

```powershell
powershell -ExecutionPolicy Bypass -File .\Lab_2\2.3\ci\scripts\teardown.ps1
```
