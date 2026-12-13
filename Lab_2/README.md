# NT548 - Bài thực hành 02

Lab 2 tiếp nối [Lab 1](https://github.com/minhtuanhth811/NT548_Lab/blob/main/Lab_1/README.md), bổ sung tự động hóa triển khai và CI/CD. Mã nguồn và hướng dẫn được tổ chức theo từng nhánh để giữ nội dung phù hợp với mỗi phần.

[Về trang chính](../README.md)

## Các phần và nhánh tương ứng

| Phần | Nội dung | Mã nguồn và hướng dẫn |
| --- | --- | --- |
| **2.1** | Terraform Modules kế thừa Lab 1, S3 backend, GitHub Actions và Checkov | Nhánh [`lab2.1`](https://github.com/minhtuanhth811/NT548_Lab/tree/lab2.1), thư mục [`Lab_2/2.1-examples`](https://github.com/minhtuanhth811/NT548_Lab/tree/lab2.1/Lab_2/2.1-examples) chứa cả README và tệp mẫu |
| **2.2** | CloudFormation và AWS CodePipeline theo đề bài | Chưa có nhánh hoặc hướng dẫn riêng trong các nhánh hiện có |
| **2.3** | Ba microservices FastAPI, Jenkins, SonarQube, Trivy, Docker và Kubernetes cục bộ (k3d) | Nhánh [`lab2.3`](https://github.com/minhtuanhth811/NT548_Lab/tree/lab2.3), hướng dẫn [`Lab_2/2.3/README.md`](https://github.com/minhtuanhth811/NT548_Lab/blob/lab2.3/Lab_2/2.3/README.md) |

## Lưu ý khi thực hành

Một số phần được xây dựng kế thừa nhau và có thêm cải tiến, sửa lỗi hoặc thay đổi cấu hình. Vì vậy, repository tách nhánh để bảo toàn nội dung và bối cảnh của từng bài. Chẳng hạn, mã Terraform trong `Lab_1` trên `lab2.1` có các điều chỉnh phục vụ Checkov; khi làm Lab 1 gốc, dùng nhánh `main`.

Chuyển sang nhánh tương ứng trước khi làm theo hướng dẫn. Phần 2.1 dùng hạ tầng AWS và GitHub Actions; phần 2.3 có môi trường CI/CD cục bộ riêng. Không cần gộp các nhánh để chạy từng phần. Yêu cầu công cụ, cấu hình, bằng chứng kiểm thử và cách dọn môi trường được ghi trong README chi tiết.

Bạn đang ở nhánh `lab2.3`: bắt đầu với [hướng dẫn phần 2.3](./2.3/README.md). Thư mục `2.3` gồm mã ba service, Jenkinsfile, cấu hình CI, manifest Kubernetes và bằng chứng các lần kiểm thử. Hướng dẫn phần 2.1 nằm trên nhánh `lab2.1`.
