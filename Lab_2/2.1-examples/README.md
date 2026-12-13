# NT548 - Phần 2.1: Terraform + GitHub Actions + Checkov

[Về tổng quan Lab 2](../README.md) · [Tệp mẫu S3 backend](./backend.tf.example) · [Tệp mẫu workflow](./terraform-lab2.yml.example)

Hướng dẫn và tệp mẫu phần 2.1 được gom trong thư mục này trên nhánh `lab2.1`. Phần này kế thừa và điều chỉnh Terraform của Lab 1; xem [trang chính](../../README.md) để chọn đúng nhánh hoặc chuyển sang phần 2.3.

## Mục lục

1. [Yêu cầu phần 2.1](#1-đề-bài-yêu-cầu-gì)
2. [Luồng thực hiện](#2-luồng-thực-hiện)
3. [Chuẩn bị và xác định state Lab 1](#3-chuẩn-bị-và-xác-định-state-lab-1)
4. [Chuẩn bị S3 bucket lưu state](#4-chuẩn-bị-s3-bucket-lưu-state)
5. [Kết nối Terraform với S3](#5-kết-nối-terraform-với-s3)
6. [Kiểm tra Terraform và Checkov](#6-kiểm-tra-terraform-và-checkov-trước)
7. [Cấu hình GitHub Secrets và Variables](#7-cấu-hình-github-secrets-và-variables)
8. [Đưa workflow vào GitHub](#8-đưa-workflow-vào-vị-trí-github-nhận-diện)
9. [Chạy thử và triển khai](#9-chạy-thử-và-triển-khai)
10. [Kiểm chứng và bằng chứng báo cáo](#10-kiểm-chứng-kết-quả-và-bằng-chứng-báo-cáo)
11. [Dọn tài nguyên và xử lý lỗi](#11-dọn-tài-nguyên-và-xử-lý-lỗi-thường-gặp)
12. [Tài liệu tham khảo](#12-tài-liệu-tham-khảo)

## 1. Đề bài yêu cầu gì?

Theo mục A.1, trang 2 của [đề bài gốc](../NT548-BaiTapThucHanh-02.pdf), phần này có **3 điểm**, gồm:

1. Dùng Terraform triển khai VPC, Route Tables, NAT Gateway, EC2 và Security Groups đã làm ở bài 1.
2. Tự động hóa quá trình triển khai bằng GitHub Actions.
3. Tích hợp Checkov để kiểm tra tuân thủ và bảo mật mã Terraform.

Bạn tiếp tục dùng mã ở [`Lab_1/terraform`](../../Lab_1/terraform), gồm 5 module đã có. Phần mới là pipeline và cách chia sẻ Terraform state giữa máy cá nhân với GitHub runner. Chưa cần làm CloudFormation/CodePipeline hoặc Jenkins ở mục này.

**Trạng thái của thư mục này:** workflow đã được push lên `lab2.1`; log GitHub Actions do người thực hành cung cấp xác nhận Checkov 3.2.495 báo 45 pass, 13 fail và chặn job Terraform. Người thực hành đã xác nhận migrate state lên S3. Chưa xác minh plan/apply trên GitHub hoặc triển khai AWS cho Lab 2. Cách xử lý finding được ghi ở mục 6.

Rà soát trước push ngày 10/12/2026: `actionlint 1.7.7`, `terraform fmt -check -recursive` và `terraform validate` với Terraform **1.17.3** đều qua. Init/validate chạy trong thư mục riêng với `-backend=false`, không đọc hay thay đổi remote state. Provider **AWS 5.100.0** được giữ nguyên và lock file được bổ sung checksum chính thức cho Windows/Linux. Lần quét ban đầu có 13 finding; xem lịch sử và cách xử lý ở mục 6.

## 2. Luồng thực hiện

```text
Push / Pull request
  -> terraform fmt -check
  -> terraform init -backend=false
  -> terraform validate
  -> Checkov (phát hiện lỗi thì chặn triển khai)

Push lên lab2.1, sau khi checks thành công
  -> đăng nhập AWS, init cùng S3 backend
  -> terraform plan (không apply/destroy)

Run workflow trên main: chọn plan hoặc apply
  -> chạy lại các bước kiểm tra
  -> đăng nhập AWS bằng GitHub Secrets
  -> terraform init (state trên S3, có khóa)
  -> terraform plan
  -> terraform apply (nếu đã chọn apply)

Run workflow trên main: chọn destroy
  -> đọc cùng state trên S3
  -> lập kế hoạch xóa và thực hiện xóa tài nguyên do state này quản lý
```

`validate` kiểm tra cấu trúc Terraform; Checkov kiểm tra cấu hình bảo mật; `plan` so sánh cấu hình với state và AWS; `apply` thực hiện kế hoạch. Checkov không thay thế kiểm thử tài nguyên sau triển khai.

Push lên `lab2.1` tự chạy kiểm tra và lập plan để thử workflow trước khi merge. Push lên `main` và PR vào `main` chỉ chạy kiểm tra mã. Mẫu dùng `workflow_dispatch` trên `main` cho plan/apply/destroy thủ công khi phiên AWS Academy còn hạn.

## 3. Chuẩn bị và xác định state Lab 1

Các lệnh PowerShell bên dưới bắt đầu từ thư mục gốc **`NT548_Lab`**, không phải thư mục cha `NT548`:

```powershell
Set-Location D:\uselessTool\DevOps\NT548\NT548_Lab
git status --short
terraform version
aws --version
aws sts get-caller-identity
```

Cần Terraform **từ 1.10 trở lên** để dùng khóa state S3 trong mẫu; workflow ghim Terraform `1.17.3` để khớp với phiên bản đã ghi state Lab 1 hiện tại. Dùng cùng phiên bản này trên máy cá nhân và trong hai bước `setup-terraform` của workflow. Không hạ phiên bản một cách tùy ý.

Nếu dùng AWS Academy: Start Lab, cập nhật credentials tạm thời trên máy, bao gồm session token. Không đưa credentials vào repository. Xác minh region, key pair và loại EC2 mà tài khoản lớp cho phép; `us-east-1`, `vockey`, `t3.micro` là mặc định trong mã Lab 1, cần đối chiếu với tài khoản thực tế.

Kiểm tra Lab 1 trên máy và AWS Console:

```powershell
Get-ChildItem .\Lab_1\terraform -Filter '*tfstate*'
terraform -chdir=Lab_1/terraform state list
```

- **Còn tài nguyên và còn state:** dùng đúng cấu hình biến của Lab 1; ở bước 5 phải migrate state lên S3.
- **Đã destroy hết:** có thể khởi tạo state trống trên S3 rồi để Actions tạo hạ tầng.
- **Còn tài nguyên nhưng mất state:** dừng bước triển khai, khôi phục state hoặc import tài nguyên trước. Không chạy apply bằng state trống vì Terraform có thể tạo một bộ hạ tầng khác hoặc gặp trùng tên.

Đảm bảo làm việc với đúng AWS account/region đã dùng ở Lab 1. Hướng dẫn này quản lý tiếp cùng hạ tầng Lab 1; không tạo thêm bản sao riêng trong Lab 2.

## 4. Chuẩn bị S3 bucket lưu state

GitHub runner được tạo lại sau mỗi job. State lưu cục bộ trên runner không đủ để quản lý tài nguyên ở lần chạy tiếp theo. Dùng S3 backend để máy cá nhân và Actions đọc cùng một state; bật versioning để có lịch sử khôi phục và `use_lockfile` để tránh ghi đồng thời.

**Đây là bước bạn thực hiện trên AWS khi bắt đầu lab.** Bucket phải được tạo trước khi Terraform có thể dùng nó làm backend. Đoạn lệnh sau tạo bucket trong `us-east-1`; thay region theo tài khoản của bạn. Tên bucket được tính từ account, region và hậu tố do bạn chọn, không phải tên tài nguyên đã tồn tại.

```powershell
$Region = 'us-east-1'
$AccountId = (aws sts get-caller-identity --query Account --output text).Trim()
if ($LASTEXITCODE -ne 0) { throw 'AWS session khong hop le' }
$Suffix = '<hau-to-duy-nhat-cua-ban>' # Thay bằng chữ thường/số, ví dụ tên nhóm
$BucketName = "nt548-tfstate-$AccountId-$Region-$Suffix"

if ($Region -eq 'us-east-1') {
    aws s3api create-bucket --bucket $BucketName --region $Region
} else {
    aws s3api create-bucket --bucket $BucketName --region $Region `
      --create-bucket-configuration "LocationConstraint=$Region"
}
if ($LASTEXITCODE -ne 0) { throw 'Khong tao duoc bucket; kiem tra ten va quyen' }

aws s3api put-public-access-block --bucket $BucketName --region $Region `
  --public-access-block-configuration 'BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true'
aws s3api put-bucket-versioning --bucket $BucketName --region $Region `
  --versioning-configuration Status=Enabled
```

Kiểm tra từng lệnh thành công; trên S3 Console xác nhận **Block all public access** bật và **Versioning** enabled. Mẫu backend bật `encrypt = true` để ghi state bằng mã hóa phía S3. Không công khai bucket/state.

Credentials chạy Terraform cần quyền quản lý các tài nguyên Lab 1, quyền liệt kê bucket, đọc/ghi object state và đọc/ghi/xóa object khóa `*.tflock`. Nếu tài khoản Academy bị giới hạn quyền, ghi nhận lỗi cụ thể và trao đổi với giảng viên; không tự giả định được phép tạo IAM role hay policy mới.

## 5. Kết nối Terraform với S3

Chép mẫu backend, chưa cần sửa các module:

```powershell
Copy-Item .\Lab_2\2.1-examples\backend.tf.example .\Lab_1\terraform\backend.tf
$StateKey = 'share/terraform.tfstate' # Key hiện dùng sau khi migrate; giữ nguyên ở mọi nơi
```

**Nếu còn state của tài nguyên Lab 1**, sao lưu state vào nơi riêng ngoài repository, rồi chuyển state bằng:

```powershell
terraform -chdir=Lab_1/terraform init -migrate-state `
  -backend-config="bucket=$BucketName" `
  -backend-config="key=$StateKey" `
  -backend-config="region=$Region"
```

Đọc câu hỏi của Terraform, xác nhận sao chép state khi nguồn/đích đúng. Không dùng `-reconfigure` để thay thế thao tác migrate lần đầu. Sau đó kiểm tra `terraform state list` vẫn có các địa chỉ tài nguyên cũ và S3 có object `$StateKey`.

**Nếu đã xác minh không còn tài nguyên cần quản lý và bắt đầu mới**, dùng:

```powershell
terraform -chdir=Lab_1/terraform init `
  -backend-config="bucket=$BucketName" `
  -backend-config="key=$StateKey" `
  -backend-config="region=$Region"
```

Không đưa AWS access key vào `backend.tf` hoặc tham số `-backend-config`. Xác thực qua credentials trên máy/GitHub Secrets.

Repo đã cấu hình ngoại lệ trong `.gitignore` để lưu `Lab_1/terraform/.terraform.lock.hcl` vào Git. Lock file giữ phiên bản provider đã chọn; workflow dùng `-lockfile=readonly` để không tự cập nhật nó trong CI. Các quy tắc cần giữ gồm:

```gitignore
# Track the provider dependency lock for the shared Lab 1 / Lab 2 root
!Lab_1/terraform/.terraform.lock.hcl
*.tfplan
tfplan
checkov-report.txt
```

Sau khi init, tạo checksum cho Windows và Linux rồi commit lock file cùng cấu hình:

```powershell
terraform -chdir=Lab_1/terraform providers lock -platform=windows_amd64 -platform=linux_amd64
```

Không commit `terraform.tfstate`, bản sao state, plan hoặc `terraform.tfvars`. Nếu trong tfvars cũ có giá trị khác mặc định (CIDR, AZ, tên dự án...), cần truyền đúng những giá trị đó vào workflow để tránh thay đổi hoặc thay thế tài nguyên ngoài ý định.

## 6. Kiểm tra Terraform và Checkov trước

Có thể chạy các kiểm tra trên runner sau khi chép workflow ở bước 8. Nếu muốn chạy Checkov tại máy, dùng Python 3.12 và môi trường ảo riêng; mẫu ghim Checkov `3.2.495`:

```powershell
terraform -chdir=Lab_1/terraform fmt -check -recursive
terraform -chdir=Lab_1/terraform validate

# Nếu Python 3.12 đã được cài và có Python launcher
py -3.12 -m venv .venv-checkov
.\.venv-checkov\Scripts\python.exe -m pip install checkov==3.2.495
.\.venv-checkov\Scripts\checkov.exe -d .\Lab_1\terraform --framework terraform --compact
```

Nếu tạo virtualenv trong repo, thêm `.venv-checkov/` vào `.gitignore`. Nếu `fmt -check` báo khác định dạng, chạy `terraform -chdir=Lab_1/terraform fmt -recursive`, xem diff rồi kiểm tra lại.

**Không mặc định mã Lab 1 sẽ qua mọi policy Checkov.** Khi có `FAILED`, đọc mã check, resource, dòng cấu hình và hướng dẫn khắc phục. Phân biệt lỗi cấu hình có thể sửa với yêu cầu ngoài phạm vi lab/quyền AWS Academy.

Kiểm tra cục bộ ban đầu ngày 10/12/2026 với package **Checkov 3.2.495**, quét bản sao mã Terraform không chứa state/tfvars/credentials: **45 passed, 13 failed, 0 skipped**. Khi đó chưa có ngoại lệ và các finding sau đã chặn job plan trên `lab2.1`:

- `CKV_AWS_88`, `CKV_AWS_130`: public IP của bastion và tự cấp public IP cho public subnet, cần đối chiếu yêu cầu Lab 1 trước khi quyết định ngoại lệ.
- `CKV_AWS_126`, `CKV_AWS_135`: detailed monitoring và EBS optimization cho hai EC2.
- `CKV2_AWS_11`, `CKV2_AWS_41`: VPC Flow Logs và IAM instance profile.
- `CKV_AWS_24`, `CKV_AWS_277`, `CKV2_AWS_5`: scanner cảnh báo rule/liên kết Security Group. Mã đang tham chiếu source SG và truyền SG qua module vào EC2; cần đánh giá khả năng phân tích của scanner trước khi coi đây là cấu hình mở Internet hoặc SG không được sử dụng.

Log GitHub Actions sau đó xác nhận cùng kết quả ban đầu: 45 pass, 13 fail, 0 skipped. Đây là bằng chứng gate đã chặn job Terraform; chưa phải bằng chứng triển khai AWS thành công.

### Xử lý finding trong phạm vi lab

- Hai EC2 khai báo `ebs_optimized` theo `instance_type`: bật cho `t3.micro`/`t3.small`, tắt với `t2.micro` vì loại này không hỗ trợ. Đây là thay đổi cấu hình, không phải ngoại lệ cho `CKV_AWS_135`.
- Ngoại lệ theo thiết kế Lab 1: `CKV_AWS_88` chỉ tại bastion và `CKV_AWS_130` chỉ tại public subnet. Private EC2/subnet vẫn được kiểm tra.
- Ngoại lệ lab: `CKV_AWS_126` trên hai EC2 giữ basic monitoring; `CKV2_AWS_11` trên VPC hoãn Flow Logs; `CKV2_AWS_41` trên hai EC2 không gắn instance profile vì các host chỉ phục vụ bài thực hành SSH, chưa cần gọi AWS API. Đây là các mục chấp nhận hoặc hoãn triển khai, không phải đã bổ sung monitoring/logging/IAM. Phải đánh giá lại trước khi dùng cho môi trường production hoặc thêm ứng dụng cần AWS API.
- Ngoại lệ do giới hạn scanner `3.2.495`: `CKV_AWS_24` tại rule private SSH và `CKV_AWS_277` tại rule private ICMP. Đã đối chiếu mã rule của scanner: khi không thấy CIDR, nó kiểm tra `security_groups` và `source_security_group_id` nhưng bỏ sót `referenced_security_group_id`. Hai rule Terraform hiện dùng source public SG, không mở CIDR Internet.
- `CKV2_AWS_5` chỉ được ngoại lệ tại hai SG đã kiểm tra chuỗi tham chiếu: outputs của module `security_groups` → inputs của module `ec2` → `aws_instance.*.vpc_security_group_ids`. Đánh giá lại nếu thay đổi chuỗi tham chiếu hoặc nâng phiên bản scanner.

Các ngoại lệ đặt bằng comment ngay trong resource tương ứng, có ID và lý do. Khi thay đổi public IP, rule nguồn, liên kết SG, monitoring hoặc nhu cầu gọi AWS API, phải xem lại comment ngoại lệ. Không thêm `--soft-fail`, `continue-on-error` hay danh sách bỏ qua policy cho toàn bộ lần quét.

Lưu ý với `t2.micro`: cấu hình EBS optimization phải là `false`; không diễn giải kết quả quét với giá trị mặc định `t3.micro` thành việc mọi loại instance đều đáp ứng policy `CKV_AWS_135`. Nếu chuyển loại máy hoặc cách truyền biến, cần đánh giá lại policy theo cấu hình thực tế.

Kiểm chứng bản sửa cục bộ ngày **11/12/2026**, cùng Checkov **3.2.495**: **47 passed, 0 failed, 11 skipped, 0 parsing errors**. Hai check `CKV_AWS_135` đều pass; 11 skipped là các ngoại lệ theo resource ở trên, không phải 11 lỗi đã được khắc phục. Quét bản sao tạm cố ý đổi public SSH thành `0.0.0.0/0` cho kết quả **46 passed, 1 failed, 11 skipped** và exit code 1 tại `CKV_AWS_24` của rule `public_ssh`, xác nhận gate vẫn chặn thay đổi đó. Bản sao không an toàn không được lưu vào repository.

Terraform **1.17.3** đã qua `fmt -check -recursive` và `validate`. Terraform console cũng đã kiểm tra biểu thức EBS: `t3.micro`/`t3.small` → `true`, `t2.micro` → `false`. Các phép thử này không chạy plan/apply hoặc truy cập AWS. Cần push bản sửa rồi xem run GitHub Actions mới để xác minh các bước AWS tiếp theo.

- Ưu tiên sửa lỗi phù hợp với kiến trúc và kiểm tra lại.
- Nếu cần ngoại lệ, ghi đúng ID policy và lý do cụ thể tại resource liên quan bằng cú pháp `#checkov:skip=<CHECK_ID>:<lý do>`, chỉ sau khi đã xem finding thật và thống nhất cách xử lý.
- Mẫu không bật `--soft-fail` hoặc `continue-on-error`. Checkov thất bại sẽ chặn `plan/apply`. Nếu cần ngoại lệ cho lab, mô tả rõ trong báo cáo, không ghi là đã sửa finding đó.

Kết quả Checkov là đánh giá mã cấu hình; chưa đủ để kết luận một lỗ hổng có thể bị khai thác. Job `destroy` được phép chạy riêng để vẫn dọn tài nguyên nếu kiểm tra mã đang thất bại.

## 7. Cấu hình GitHub Secrets và Variables

Trên repository **NT548_Lab của bạn**, vào **Settings → Secrets and variables → Actions**.

Trong **Secrets**, tạo ba repository secrets từ phiên AWS Academy hiện tại:

- `AWS_ACCESS_KEY_ID`
- `AWS_SECRET_ACCESS_KEY`
- `AWS_SESSION_TOKEN`

Mỗi phiên mới có thể cần cập nhật cả ba. Không tải file `.pem` lên GitHub; pipeline tạo EC2 không cần giữ private key để SSH.

Trong **Variables**, tạo:

- `AWS_REGION`: region thực tế, cùng `$Region` ở bước 4.
- `TF_STATE_BUCKET`: tên bucket đã tạo, cùng `$BucketName`.
- `TF_STATE_KEY`: `share/terraform.tfstate`, cùng `$StateKey` và backend đã migrate.
- `ALLOWED_SSH_CIDR`: IPv4 public **của máy bạn** kèm `/32`. Lấy bằng `(Invoke-RestMethod https://checkip.amazonaws.com).Trim()`, rồi thêm `/32`. Không dùng IP của GitHub runner.
- `EC2_KEY_NAME`: tên key pair thực tế trong region đó; mẫu mặc định `vockey`.
- `EC2_INSTANCE_TYPE`: loại instance được phép; mẫu mặc định `t3.micro`.
- `TF_PROJECT_NAME`: giữ nguyên tên đã dùng nếu tiếp quản hạ tầng Lab 1; mẫu mặc định `nt548-lab01-tf`.

Các CIDR/AZ khác hiện dùng mặc định trong `Lab_1/terraform/variables.tf`. Nếu trước đây bạn tùy chỉnh chúng trong tfvars, bổ sung các biến `TF_VAR_vpc_cidr`, `TF_VAR_public_subnet_cidr`, `TF_VAR_private_subnet_cidr`, `TF_VAR_availability_zone` tương ứng vào `env` của job `terraform` và tạo GitHub Variables cấp giá trị cho chúng.

Mẫu dùng credentials tạm thời để phù hợp với luồng Academy đã có. Với tài khoản AWS riêng, có thể chuyển sang OIDC sau khi được phép cấu hình IAM; đây không phải điều kiện bắt buộc của hướng dẫn này.

## 8. Đưa workflow vào vị trí GitHub nhận diện

File thật đã được tạo trong `.github/workflows/`; chỉ cần chép lại nếu bạn muốn đồng bộ từ mẫu. Từ gốc repo:

```powershell
New-Item -ItemType Directory -Force .\.github\workflows | Out-Null
Copy-Item .\Lab_2\2.1-examples\terraform-lab2.yml.example .\.github\workflows\terraform-lab2.yml
git diff
git status --short
```

Workflow phải nằm ở **`NT548_Lab/.github/workflows/`**, không nằm dưới `Lab_2/.github/`. Mẫu nhận push từ `main` và `lab2.1`; chỉ push trên `lab2.1` mới tự lập plan. Nếu đổi tên nhánh, sửa cả bộ lọc `branches` và điều kiện `refs/heads/...` tương ứng.

Sau khi kiểm tra không có secrets/state/plan trong các tệp sẽ commit:

```powershell
git add README.md Lab_2 .github/workflows/terraform-lab2.yml Lab_1/terraform .gitignore
git diff --cached --stat
git diff --cached
git commit -m "Add Lab 2 Terraform automation with Checkov"
git push -u origin lab2.1
```

Lần push này tự chạy workflow trên `lab2.1`, chưa cần merge hoặc nút Run workflow. Cần cấu hình AWS Secrets/Variables trước để job plan hoạt động. Sau khi kiểm tra xong, tạo PR vào `main` và merge theo cách làm của nhóm. Để dùng nút **Run workflow**, file cần có trên nhánh mặc định. Kiểm tra chính sách GitHub Actions của repo nếu action bị chặn.

## 9. Chạy thử và triển khai

1. Mở **Actions → Lab 2 - Terraform and Checkov**. Xem run từ push lên `lab2.1`: `checks` phải qua `fmt`, `validate`, Checkov, sau đó job `terraform` tự đăng nhập AWS, init đúng bucket/key và lập kế hoạch. Nếu checks thất bại, job plan bị bỏ qua.
2. Đọc log `Plan deployment`. Push lên `lab2.1` không chạy apply/destroy. Sau khi merge vào `main`, cũng có thể chọn **Run workflow → main → operation: plan** để lập kế hoạch thủ công.
3. Đọc plan. Nếu tiếp quản hạ tầng có sẵn, không được thấy toàn bộ tài nguyên bị tạo mới một cách bất ngờ; kiểm tra state/account/region/biến trước khi tiếp tục. Nếu bắt đầu mới, đối chiếu tài nguyên dự kiến với 5 module.
4. Khi plan phù hợp, chọn **Run workflow → main → operation: apply**. Run này tạo kế hoạch mới và áp dụng chính file plan đó trong cùng job. Đây không phải việc áp dụng lại file plan của run trước; cần giữ cấu hình và biến ổn định giữa hai lần.
5. Xem `Apply complete` và outputs, sau đó kiểm tra AWS Console và chạy kiểm thử ở bước 10. Lưu URL run/commit làm bằng chứng.

Job AWS được chạy để plan khi push lên `lab2.1`, hoặc chạy thủ công trên `main`. Apply/destroy chỉ chạy thủ công trên `main`; kiểm tra PR không nhận AWS credentials. Các run dùng chung một concurrency group và S3 lock. Không chạy Terraform bằng máy cá nhân đồng thời với Actions.

Nếu muốn thêm phê duyệt theo nhóm, có thể dùng GitHub Environment với required reviewers khi gói/tùy chọn repository hỗ trợ; đây là cấu hình mở rộng, không được giả định đã bật.

## 10. Kiểm chứng kết quả và bằng chứng báo cáo

Máy cá nhân phải init cùng S3 bucket/key ở bước 5 và có credentials AWS còn hạn. Chạy lại script đã có từ Lab 1:

```powershell
.\Lab_1\scripts\verify-infra.ps1 -Mode terraform -Region $Region `
  -KeyPath "$env:USERPROFILE\Downloads\labsuser.pem"
```

Thay đường dẫn private key bằng tệp thực tế trên máy. Nếu không truyền `-KeyPath`, kiểm tra trong script những bài kiểm thử SSH bị bỏ qua và không báo chúng là đã pass. Script Lab 1 dùng outputs từ chính root `Lab_1/terraform`, vì vậy vẫn dùng được khi backend đã chuyển sang S3.

Cần xác minh:

- VPC/subnet/IGW, route table public và private đúng thiết kế Lab 1.
- NAT Gateway hoạt động; private EC2 không có public IP.
- Public EC2 chỉ nhận SSH từ CIDR của bạn; private EC2 nhận SSH từ public EC2 SG.
- SSH vào public EC2 và qua bastion vào private EC2 thành công; private EC2 truy cập Internet qua NAT.
- Chạy `plan` lần nữa để kiểm tra tính ổn định; điều tra mọi thay đổi ngoài dự kiến. AMI trong Lab 1 được tra theo `most_recent`, nên có thể có plan thay EC2 khi AWS phát hành AMI mới, không tự động kết luận đây là lỗi state.

Để chứng minh Checkov hoạt động, tạo nhánh thử và một thay đổi cấu hình không an toàn có kiểm soát (ví dụ đổi rule public SSH trong module sang `0.0.0.0/0`), mở PR để CI quét. Không merge hoặc triển khai thay đổi này. Ghi finding thực tế, sau đó hoàn tác và xác minh kiểm tra tương ứng qua lại; các finding khác vẫn cần được xử lý riêng.

Lưu bằng chứng cho báo cáo Word:

1. Cấu trúc module kế thừa Lab 1 và file workflow.
2. Run kiểm tra, phiên bản công cụ và artifact `checkov-report`.
3. Một finding Checkov, cách sửa/ngoại lệ có lý do và kết quả sau xử lý.
4. Plan, apply và outputs; ảnh AWS Console cho tài nguyên đã triển khai.
5. Kết quả kiểm thử từng dịch vụ, URL GitHub Actions run và commit.
6. Run destroy và xác nhận đã dọn tài nguyên.

Chỉ ghi nhận kết quả đã thực sự chạy. Che credentials, session token và private key trong ảnh/log/báo cáo. Mẫu không upload Terraform plan hoặc state làm artifact.

## 11. Dọn tài nguyên và xử lý lỗi thường gặp

Sau khi kiểm thử, chọn **Run workflow → main → operation: destroy**. Job sẽ lập destroy plan rồi xóa tài nguyên của cùng state. Kiểm tra lại EC2, NAT Gateway, Elastic IP và VPC trên AWS Console. Thao tác này xóa cả hạ tầng Lab 1 nếu bạn đã migrate state của nó theo hướng dẫn.

S3 backend được tạo riêng ở bước 4 nên không bị Terraform destroy. Giữ nó đến khi xác nhận dọn xong; nếu muốn xóa bucket versioned, phải xử lý cả object versions/delete markers sau khi chắc chắn không còn cần state. Không xóa state khi tài nguyên vẫn còn.

- **`ExpiredToken` / `InvalidClientTokenId`:** cập nhật đủ ba AWS Secrets từ phiên Academy mới rồi chạy lại; không sửa mã để bỏ xác thực.
- **`AccessDenied` khi init:** kiểm tra account, region, bucket/key và quyền với cả state lẫn `.tflock`.
- **`Error acquiring the state lock`:** kiểm tra có run nào đang chạy; chờ run đó kết thúc. Chỉ xem xét force-unlock khi đã xác minh khóa mồ côi.
- **Checkov fail:** tải artifact, xem đúng resource/check và sửa hoặc ghi ngoại lệ cụ thể; không tắt toàn bộ gate để làm xanh CI.
- **SSH timeout:** kiểm tra IP hiện tại, `ALLOWED_SSH_CIDR`, key pair, tuyến mạng và AWS session; không mở SSH toàn Internet.
- **Plan tạo lại mọi tài nguyên:** kiểm tra có dùng nhầm state key/account/region hoặc chưa migrate state không.
- **Không có nút Run workflow:** kiểm tra file đã ở `.github/workflows/` trên nhánh mặc định và có `workflow_dispatch`.

## 12. Tài liệu tham khảo

- [HashiCorp: S3 backend, versioning, state locking và quyền truy cập](https://developer.hashicorp.com/terraform/language/backend/s3).
- [HashiCorp: setup-terraform cho GitHub Actions](https://github.com/hashicorp/setup-terraform).
- [Checkov: tích hợp GitHub Actions](https://www.checkov.io/4.Integrations/GitHub%20Actions.html) và [tham số CLI](https://www.checkov.io/2.Basics/CLI%20Command%20Reference.html).
- [Checkov: ngoại lệ theo từng resource và lý do](https://www.checkov.io/2.Basics/Suppressing%20and%20Skipping%20Policies.html).
- [AWS: các loại instance hỗ trợ EBS optimization](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ebs-optimized.html).
- [AWS: configure-aws-credentials action](https://github.com/aws-actions/configure-aws-credentials).
- [GitHub: cú pháp workflow](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax).

Đối chiếu tài liệu ngày 10/12/2026. Các phiên bản trong mẫu được ghim để thực hành nhất quán; không phải tuyên bố đó là phiên bản mới nhất. Có thể ghim action theo commit SHA khi chuẩn hóa pipeline của nhóm.
