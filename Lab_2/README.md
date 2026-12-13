# NT548 - Bài thực hành 02: Tự động hóa triển khai hạ tầng AWS và ứng dụng microservices

Bài thực hành tiếp nối [Lab 1](../Lab_1/README.md), bổ sung quy trình CI/CD và các bước kiểm tra mã nguồn trước khi triển khai. Đề bài sử dụng Terraform, CloudFormation, GitHub Actions, AWS CodePipeline và Jenkins.

[Đề bài thực hành gốc](./NT548-BaiTapThucHanh-02.pdf)

[Về trang chính](../README.md) · Nhánh hiện tại: [`lab2.1`](https://github.com/minhtuanhth811/NT548_Lab/tree/lab2.1) · [Sang phần 2.3 trên nhánh lab2.3](https://github.com/minhtuanhth811/NT548_Lab/blob/lab2.3/Lab_2/2.3/README.md)

Một số bài kế thừa mã của bài trước và có thêm cải tiến, sửa lỗi hoặc thay đổi cấu hình. Repository tách nhánh để giữ nội dung phù hợp với từng phần; không phải mọi phần Lab 2 đều có trong nhánh này. Đặc biệt, Terraform trong `Lab_1/terraform` ở `lab2.1` đã có điều chỉnh phục vụ Checkov và có thể khác bản Lab 1 trên `main`.

---

## Mục lục

1. [Yêu cầu bài lab](#1-yêu-cầu-bài-lab)
2. [Cấu trúc thư mục](#2-cấu-trúc-thư-mục)
3. [Chuẩn bị môi trường](#3-chuẩn-bị-môi-trường)
4. [Thứ tự thực hiện](#4-thứ-tự-thực-hiện)
5. [Kiểm chứng và yêu cầu nộp bài](#5-kiểm-chứng-và-yêu-cầu-nộp-bài)

---

## 1. Yêu cầu bài lab

### 2.1. Terraform + GitHub Actions + Checkov (3 điểm)

- Kế thừa Terraform Modules của Lab 1 để triển khai VPC, Route Tables, NAT Gateway, EC2 và Security Groups.
- Tự động hóa quy trình bằng GitHub Actions.
- Tích hợp Checkov để kiểm tra tuân thủ và bảo mật mã Terraform.

**Hướng dẫn chi tiết và tệp mẫu:** [2.1-examples](./2.1-examples/README.md).

### 2.2. CloudFormation + AWS CodePipeline (3 điểm)

- Kế thừa cấu hình CloudFormation của Lab 1.
- Sử dụng CodeBuild, cfn-lint và Taskcat để kiểm tra cấu hình.
- Dùng CodePipeline tự động hóa build/deploy từ mã nguồn trên CodeCommit.

Phần này chưa có hướng dẫn riêng trong các nhánh hiện có.

### 2.3. Jenkins và CI/CD cho microservices (4 điểm)

- Tự động hóa build, test và deploy ứng dụng trên Docker, Kubernetes bằng Jenkins hoặc dịch vụ tương tự.
- Tích hợp SonarQube để kiểm tra chất lượng mã nguồn.
- Có thể bổ sung Snyk hoặc Trivy để kiểm tra bảo mật theo yêu cầu tùy chọn của đề bài.

Mã nguồn, cấu hình và hướng dẫn nằm trên nhánh [`lab2.3`](https://github.com/minhtuanhth811/NT548_Lab/tree/lab2.3): xem [README phần 2.3](https://github.com/minhtuanhth811/NT548_Lab/blob/lab2.3/Lab_2/2.3/README.md). Phần này dùng môi trường Kubernetes cục bộ k3d, độc lập với luồng Terraform/GitHub Actions của phần 2.1.

## 2. Cấu trúc thư mục

```text
NT548_Lab/
├── .github/workflows/
│   └── terraform-lab2.yml                 # Workflow GitHub Actions phần 2.1
├── Lab_1/
│   ├── terraform/                        # Terraform Modules được kế thừa
│   ├── cloudformation/                   # CloudFormation được kế thừa
│   └── scripts/verify-infra.ps1           # Kiểm thử hạ tầng Lab 1
└── Lab_2/
    ├── README.md                         # Tổng quan và điều hướng bài lab
    ├── NT548-BaiTapThucHanh-02.pdf        # Đề bài gốc
    └── 2.1-examples/
        ├── README.md                     # Các bước thực hiện chi tiết phần 2.1
        ├── backend.tf.example            # Mẫu S3 backend
        └── terraform-lab2.yml.example    # Mẫu workflow Terraform + Checkov
```

Đây là cấu trúc trên nhánh `lab2.1`. Hướng dẫn trước đây ở `Lab_2/2.1` được gộp vào `Lab_2/2.1-examples` cùng các tệp mẫu. Giữ mã hạ tầng dùng lại trong `Lab_1`; workflow thực thi vẫn nằm ở `.github/workflows/` tại gốc repository. Để xem phần 2.3, chuyển sang nhánh `lab2.3`.

## 3. Chuẩn bị môi trường

- Git và quyền truy cập repository GitHub.
- AWS CLI và phiên AWS Academy hoặc tài khoản AWS phù hợp với bài lab.
- Mã hạ tầng Lab 1; xác định tài nguyên và Terraform state hiện có trước khi triển khai tiếp.
- Công cụ và credentials theo từng phần; xem hướng dẫn chi tiết trước khi cấu hình hoặc chạy pipeline.

Các lệnh trong hướng dẫn chi tiết được chạy từ **gốc repository `NT548_Lab`**. Credentials, private key và Terraform state không được đưa vào Git.

## 4. Thứ tự thực hiện

1. Đọc đề và đối chiếu hạ tầng Lab 1.
2. Làm theo [hướng dẫn phần 2.1](./2.1-examples/README.md): cấu hình S3 state, GitHub Secrets/Variables, kiểm tra Terraform và Checkov, chạy thử workflow trên `lab2.1`.
3. Xem kết quả kiểm tra và plan trước khi triển khai; kiểm chứng hạ tầng sau khi apply.
4. Với phần 2.3, chuyển sang nhánh `lab2.3` và làm theo README của phần đó. Phần 2.2 chưa có hướng dẫn riêng.
5. Lưu bằng chứng thực hành và dọn tài nguyên sau khi hoàn thành.

README này chỉ trình bày tổng quan. Cấu hình, câu lệnh, kết quả kiểm tra và cách xử lý lỗi của từng phần được ghi trong tài liệu chi tiết tương ứng. Trạng thái và các finding Checkov hiện tại nằm trong [phần 2.1](./2.1-examples/README.md).

## 5. Kiểm chứng và yêu cầu nộp bài

- Cập nhật mã nguồn lên GitHub, kèm README hướng dẫn cài đặt môi trường, chạy mã và kiểm tra kết quả.
- Chuẩn bị báo cáo Word theo mẫu trong đề bài.
- Lưu kết quả kiểm tra, log/URL pipeline và bằng chứng triển khai thực tế cho từng phần đã thực hiện.
- Chỉ ghi nhận các bước đã chạy thành công; phân biệt finding của công cụ với quyết định xử lý hoặc ngoại lệ của nhóm.
- Dọn các tài nguyên AWS của bài lab sau khi thu thập đủ bằng chứng.
