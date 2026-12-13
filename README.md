# NT548 - Công nghệ DevOps và Ứng dụng

Kho lưu trữ mã nguồn và tài liệu các bài thực hành môn **Công nghệ DevOps và Ứng dụng (NT548)** — Trường Đại học Công nghệ Thông tin (UIT), Khoa Mạng máy tính và Truyền thông.

## Danh sách bài thực hành

| Bài / phần | Nội dung | Nhánh | Hướng dẫn |
| --- | --- | --- | --- |
| **Lab 1** | Hạ tầng AWS bằng Terraform Modules và CloudFormation Nested Stacks: VPC, subnet, route table, NAT Gateway, EC2, Security Groups | [`main`](https://github.com/minhtuanhth811/NT548_Lab/tree/main) | [Lab 1](https://github.com/minhtuanhth811/NT548_Lab/blob/main/Lab_1/README.md) |
| **Lab 2.1** | Kế thừa Terraform của Lab 1, bổ sung S3 backend, GitHub Actions và Checkov | [`lab2.1`](https://github.com/minhtuanhth811/NT548_Lab/tree/lab2.1) | [Hướng dẫn và tệp mẫu](https://github.com/minhtuanhth811/NT548_Lab/tree/lab2.1/Lab_2/2.1-examples) |
| **Lab 2.2** | CloudFormation và AWS CodePipeline theo đề bài | Chưa có nhánh riêng | Chưa có hướng dẫn riêng trong các nhánh hiện có |
| **Lab 2.3** | CI/CD cho ba microservices với Jenkins, SonarQube, Trivy, Docker và Kubernetes cục bộ (k3d) | [`lab2.3`](https://github.com/minhtuanhth811/NT548_Lab/tree/lab2.3) | [Lab 2.3](https://github.com/minhtuanhth811/NT548_Lab/blob/lab2.3/Lab_2/2.3/README.md) |

## Cách tổ chức nhánh

**Một số bài được xây dựng kế thừa nhau.** Trong quá trình thực hành, mã nguồn và cấu hình có thêm cải tiến, sửa lỗi hoặc điều chỉnh theo yêu cầu của bài tiếp theo. Vì vậy, các phần được **tách nhánh để giữ đúng nội dung và bối cảnh của từng bài**, thuận tiện khi xem lại, chạy thử và đối chiếu báo cáo.

- `main`: mã Lab 1 và trang điều hướng chung của repository.
- `lab2.1`: mở rộng hạ tầng Lab 1 bằng pipeline Terraform và kiểm tra Checkov; mã Terraform dùng lại vẫn nằm trong `Lab_1/terraform`.
- `lab2.3`: môi trường CI/CD microservices trong `Lab_2/2.3`, có các sửa đổi và bằng chứng kiểm thử riêng.

Các nhánh không nhất thiết chứa đầy đủ nội dung của nhau. Hãy đọc README và chạy lệnh trên đúng nhánh của phần đang thực hiện; bản `Lab_1` ở nhánh kế thừa có thể đã khác bản gốc trên `main`.

## Bắt đầu

```powershell
git clone https://github.com/minhtuanhth811/NT548_Lab.git
cd NT548_Lab
git fetch origin --prune
git branch -a

# Chọn một nhánh tương ứng với bài cần xem
git switch main
# git switch lab2.1
# git switch lab2.3
```

Xem [Lab 1 trong nhánh hiện tại](./Lab_1/README.md) hoặc [tổng quan Lab 2](./Lab_2/README.md) trước khi cấu hình môi trường. Yêu cầu công cụ, cách chạy, kiểm chứng và dọn tài nguyên nằm trong hướng dẫn của từng phần. Các kết quả kiểm thử được ghi nhận theo lần chạy/commit cụ thể, không mặc định áp dụng cho mọi bản sửa sau đó.
