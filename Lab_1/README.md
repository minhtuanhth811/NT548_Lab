# NT548 - Bài Tập Thực Hành 01: Dùng Terraform và CloudFormation để Quản lý và Triển khai Hạ tầng AWS

> **Chọn đúng phiên bản bài lab:** bản Lab 1 gốc nằm trên [`main`](https://github.com/minhtuanhth811/NT548_Lab/blob/main/Lab_1/README.md). Các nhánh kế thừa có thể đã cải tiến hoặc sửa đổi mã để phục vụ bài sau; repository tách nhánh để giữ nội dung của từng bài. Xem [trang điều hướng chung](../README.md) trước khi thực hành.


Triển khai tự động kiến trúc mạng AWS theo mô hình **Infrastructure as Code (IaC)** với đầy đủ 2 công cụ **Terraform** (tổ chức theo **Terraform Modules**) và **AWS CloudFormation** (tổ chức theo **Nested Stacks**), đi kèm bộ kiểm thử tự động kiểm chứng từng dịch vụ.

---

## Mục lục

1. [Kiến trúc hạ tầng & Yêu cầu bài lab](#1-kiến-trúc-hạ-tầng--yêu-cầu-bài-lab)
2. [Cấu trúc thư mục & Thiết kế Module](#2-cấu-trúc-thư-mục--thiết-kế-module)
3. [Chuẩn bị môi trường (AWS Academy Learner Lab)](#3-chuẩn-bị-môi-trường-aws-academy-learner-lab)
4. [Phần 1: Triển khai hạ tầng bằng Terraform](#4-phần-1-triển-khai-hạ-tầng-bằng-terraform)
5. [Phần 2: Triển khai hạ tầng bằng AWS CloudFormation (Nested Stacks)](#5-phần-2-triển-khai-hạ-tầng-bằng-aws-cloudformation-nested-stacks)
6. [Phần 3: Kiểm thử từng dịch vụ (Test Cases TC01 – TC09)](#6-phần-3-kiểm-thử-từng-dịch-vụ-test-cases-tc01--tc09)
7. [Các biện pháp bảo mật đã áp dụng](#7-các-biện-pháp-bảo-mật-đã-áp-dụng)
8. [So sánh Terraform và CloudFormation trong bài lab](#8-so-sánh-terraform-và-cloudformation-trong-bài-lab)
9. [Dọn dẹp tài nguyên & Xử lý lỗi thường gặp](#9-dọn-dẹp-tài-nguyên--xử-lý-lỗi-thường-gặp)

---

## 1. Kiến trúc hạ tầng & Yêu cầu bài lab

### Sơ đồ kiến trúc tổng quan

![](assets/20261205_235213_image.png)


### Ánh xạ các dịch vụ triển khai theo yêu cầu đề bài


| Hạng mục          | Điểm | Thành phần đã triển khai                                                                                                                                                      | Ghi chú kỹ thuật                                                                                                                                                                      |
| :------------------ | :----: | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **VPC**             |  3đ  | VPC (`EnableDnsSupport`, `EnableDnsHostnames`), Public Subnet (`MapPublicIpOnLaunch=true`), Private Subnet (`MapPublicIpOnLaunch=false`), Internet Gateway, Default Security Group | Terraform quản lý trực tiếp`aws_default_security_group` (khóa toàn bộ traffic mặc định); CloudFormation xuất `DefaultSecurityGroupId` qua `!GetAtt VPC.DefaultSecurityGroup`. |
| **Route Tables**    |  2đ  | Public Route Table (`0.0.0.0/0 -> IGW`) gắn Public Subnet; Private Route Table (`0.0.0.0/0 -> NAT GW`) gắn Private Subnet                                                        | Tách riêng hoàn toàn khỏi Main Route Table của VPC.                                                                                                                                |
| **NAT Gateway**     |  1đ  | Elastic IP (`domain = vpc`) + NAT Gateway đặt trong **Public Subnet**                                                                                                            | Khai báo phụ thuộc đảm bảo IGW gắn vào VPC trước khi tạo NAT Gateway.                                                                                                         |
| **EC2**             |  2đ  | Public EC2 (Bastion) trong Public Subnet (có Public IP) và Private EC2 trong Private Subnet (không có Public IP)                                                               | Tự động lấy Amazon Linux 2023 AMI mới nhất theo region, bật IMDSv2 (`HttpTokens=required`) và mã hóa ổ cứng gốc (`gp3`, `Encrypted=true`).                                  |
| **Security Groups** |  2đ  | Public EC2 SG (chỉ mở TCP 22 từ`<YOUR_IP>/32`); Private EC2 SG (chỉ mở TCP 22 & ICMP từ **Security Group ID** của Public EC2)                                               | Có rule validation chặn tuyệt đối`0.0.0.0/0` ở cổng SSH.                                                                                                                          |

> **Lưu ý CIDR:** Terraform mặc định dùng `10.0.0.0/16` (prefix `nt548-lab01-tf`) và CloudFormation mặc định dùng `10.1.0.0/16` (prefix `nt548-lab01-cfn`) để tránh xung đột tên/dải mạng nếu triển khai song song. Tuy nhiên, để tiết kiệm credit AWS Academy, khuyến nghị **test và xóa xong công cụ thứ nhất rồi mới triển khai công cụ thứ hai**.

---

## 2. Cấu trúc thư mục & Thiết kế Module

```text
Lab_1/
├── README.md                              # Tài liệu hướng dẫn triển khai và kiểm thử chi tiết
├── NT548-BaiTapThucHanh-01.pdf            # Đề bài thực hành gốc
├── terraform/                             # Triển khai bằng Terraform (5 Modules)
│   ├── providers.tf                       # Cấu hình Terraform >= 1.5, AWS provider ~> 5.0, default_tags
│   ├── variables.tf                       # Biến đầu vào kèm validation (chặn 0.0.0.0/0 cho SSH)
│   ├── main.tf                            # Root module kết nối 5 module con
│   ├── outputs.tf                         # Xuất ID tài nguyên, IP và lệnh SSH mẫu
│   ├── terraform.tfvars.example           # File cấu hình biến mẫu
│   └── modules/
│       ├── vpc/                           # Module 1: VPC, Subnets, IGW, Default SG
│       ├── nat_gateway/                   # Module 2: Elastic IP + NAT Gateway
│       ├── route_tables/                  # Module 3: Public/Private Route Tables & Associations
│       ├── security_groups/               # Module 4: Public EC2 SG & Private EC2 SG
│       └── ec2/                           # Module 5: Dynamic AL2023 AMI + Public & Private EC2
├── cloudformation/                        # Triển khai bằng AWS CloudFormation (5 Nested Stacks)
│   ├── main.yaml                          # Root stack điều phối 5 Nested Stacks
│   ├── deploy.ps1                         # Script PowerShell: tạo S3 bảo mật, package & deploy
│   ├── destroy.ps1                        # Script PowerShell: xóa stack & dọn dẹp
│   └── nested/
│       ├── vpc.yaml                       # Nested Stack 1: VPC, Subnets, IGW, Default SG
│       ├── nat-gateway.yaml               # Nested Stack 2: Elastic IP + NAT Gateway
│       ├── route-tables.yaml              # Nested Stack 3: Public/Private Route Tables
│       ├── security-groups.yaml           # Nested Stack 4: Public & Private Security Groups
│       └── ec2.yaml                       # Nested Stack 5: LaunchTemplate (IMDSv2) + 2 EC2
└── scripts/
    └── verify-infra.ps1                   # Script kiểm thử tự động TC01-TC08 cho cả TF & CFN
```

---

## 3. Chuẩn bị môi trường (AWS Academy Learner Lab)

### 3.1. Phần mềm cần cài đặt

- **Terraform** `>= 1.5.0` — kiểm tra bằng `terraform version`
- **AWS CLI v2** — kiểm tra bằng `aws --version`
- **OpenSSH Client** (tích hợp sẵn trên Windows 10/11) — kiểm tra bằng `ssh -V`
- **Git** — kiểm tra bằng `git --version`

### 3.2. Cấu hình AWS Credentials từ AWS Academy Learner Lab

1. Mở **AWS Academy Learner Lab** → bấm **Start Lab** và đợi đèn trạng thái chuyển sang màu xanh.
2. Bấm **AWS Details** → bấm **Show** ở mục **AWS CLI** và copy toàn bộ khối `[default]` (gồm `aws_access_key_id`, `aws_secret_access_key`, `aws_session_token`).
3. Dán vào file `C:\Users\<TenNguoiDung>\.aws\credentials` (Windows) hoặc `~/.aws/credentials` (Linux/macOS).
4. Kiểm tra xác thực thành công trong PowerShell:

```powershell
aws sts get-caller-identity
```

> Nếu thấy lỗi `ExpiredToken`, chỉ cần quay lại AWS Academy, bấm Start Lab lại và cập nhật credentials mới.

### 3.3. Chuẩn bị SSH Key Pair (`vockey`)

AWS Academy Learner Lab tạo sẵn Key Pair tên **`vockey`** ở region `us-east-1`:

1. Trong mục **AWS Details**, bấm **Download PEM** để tải file `labsuser.pem`.
2. Trên Windows, thiết lập quyền truy cập chặt cho file `.pem` (bắt buộc để `ssh` không báo lỗi `UNPROTECTED PRIVATE KEY FILE`):

```powershell
$KeyPath = "$env:USERPROFILE\Downloads\labsuser.pem"
icacls $KeyPath /inheritance:r
icacls $KeyPath /grant:r "$($env:USERNAME):(R)"
```

*(Nếu dùng Key Pair tự tạo trên tài khoản AWS khác, thay `key_name` / `KeyName` tương ứng.)*

### 3.4. Lấy địa chỉ IP Public hiện tại của máy bạn

Chạy lệnh sau trong PowerShell để lấy đúng IPv4 công cộng của bạn:

```powershell
$MyIp = (Invoke-RestMethod -Uri "https://checkip.amazonaws.com").Trim()
Write-Host "IP cua ban: $MyIp/32"
```

---

## 4. Phần 1: Triển khai hạ tầng bằng Terraform

Di chuyển vào thư mục `Lab_1\terraform`:

```powershell
cd Lab_1\terraform
```

### Bước 1: Tạo file biến `terraform.tfvars`

Copy file mẫu và tự động điền địa chỉ IP hiện tại của bạn:

```powershell
Copy-Item terraform.tfvars.example terraform.tfvars
$MyIp = (Invoke-RestMethod -Uri "https://checkip.amazonaws.com").Trim()
(Get-Content terraform.tfvars) -replace '203\.0\.113\.10/32', "$MyIp/32" | Set-Content terraform.tfvars
Get-Content terraform.tfvars
```

> File `terraform.tfvars` đã được đưa vào `.gitignore` để không commit IP cá nhân lên GitHub.

### Bước 2: Khởi tạo, kiểm tra cú pháp và lập kế hoạch triển khai

```powershell
# Tải provider AWS và nạp các module cục bộ
terraform init

# Kiểm tra định dạng và tính hợp lệ của mã nguồn
terraform fmt -check -recursive
terraform validate

# Xem trước toàn bộ tài nguyên sẽ được tạo (khoảng 18 resources)
terraform plan
```

code valid

![](assets/20261205_232251_image.png)


### Bước 3: Triển khai hạ tầng lên AWS

```powershell
terraform apply
```

Gõ `yes` khi được hỏi xác nhận. Quá trình mất khoảng **3–4 phút** (chủ yếu chờ NAT Gateway khởi tạo).

Kết quả:

![](assets/20261205_233018_image.png)


### Bước 4: Xem các giá trị đầu ra (Outputs)

```powershell
terraform output
```

Các thông tin quan trọng sẽ hiển thị gồm: `vpc_id`, `default_security_group_id`, `public_subnet_id`, `private_subnet_id`, `internet_gateway_id`, `nat_gateway_id`, `nat_gateway_public_ip`, `public_ec2_public_ip`, `private_ec2_private_ip` và sẵn lệnh SSH.

### Bước 5: Chạy kiểm thử (xem chi tiết ở [Phần 3](#6-phần-3-kiểm-thử-từng-dịch-vụ-test-cases-tc01--tc09))

```powershell
cd ..
.\scripts\verify-infra.ps1 -Mode terraform -KeyPath "$env:USERPROFILE\Downloads\labsuser.pem"
```

Kết quả:

![](assets/20261205_233600_image.png)


### Bước 6: Hủy toàn bộ tài nguyên Terraform sau khi kiểm thử xong

```powershell
cd terraform
terraform destroy
```

Gõ `yes` và chờ thông báo `Destroy complete!`.

Kết quả:

![](assets/20261205_233942_image.png)


---

## 5. Phần 2: Triển khai hạ tầng bằng AWS CloudFormation (Nested Stacks)

Trong CloudFormation, mô hình module hóa được thực hiện bằng **Nested Stacks**: stack gốc `main.yaml` gọi 5 stack con trong `nested/`. AWS CloudFormation yêu cầu các template con phải nằm trên **Amazon S3**, do đó ta dùng lệnh `aws cloudformation package` để tự động upload các file `./nested/*.yaml` lên S3 và sinh ra file `packaged.yaml`.

Di chuyển vào thư mục `Lab_1\cloudformation`:

```powershell
cd Lab_1\cloudformation
```

### Cách 1: Triển khai nhanh bằng script PowerShell (Khuyến nghị)

Script `deploy.ps1` tự động kiểm tra credentials, lấy Public IP `/32` của bạn, tạo S3 bucket bảo mật (bật Block Public Access, mã hóa AES256, Versioning, chỉ cho phép HTTPS), chạy `package` và `deploy`:

```powershell
.\deploy.ps1 -KeyName vockey
```

*(Hoặc truyền IP thủ công: `.\deploy.ps1 -KeyName vockey -AllowedSshCidr "x.x.x.x/32"`)*

Kết quả:

![](assets/20261205_234539_image.png)


### Cách 2: Triển khai thủ công từng lệnh AWS CLI (dùng để minh họa chi tiết từng bước)

```powershell
# 1. Thiết lập biến môi trường
$Region     = "us-east-1"
$AccountId  = (aws sts get-caller-identity --query Account --output text).Trim()
$BucketName = "nt548-lab01-cfn-$AccountId-$Region"
$MyIp       = (Invoke-RestMethod -Uri "https://checkip.amazonaws.com").Trim()
$StackName  = "nt548-lab01-cfn"

# 2. Validate từng template trên AWS CloudFormation
aws cloudformation validate-template --template-body file://main.yaml --region $Region
Get-ChildItem .\nested\*.yaml | ForEach-Object {
    Write-Host "Validating $($_.Name)..."
    aws cloudformation validate-template --template-body "file://$($_.FullName)" --region $Region | Out-Null
}

# 3. Tạo S3 bucket (nếu chưa có) để lưu trữ Nested Stack templates
aws s3api create-bucket --bucket $BucketName --region $Region
aws s3api put-public-access-block --bucket $BucketName `
  --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

# 4. Đóng gói (upload ./nested/*.yaml lên S3 và tạo packaged.yaml)
aws cloudformation package `
  --template-file main.yaml `
  --s3-bucket $BucketName `
  --s3-prefix templates `
  --output-template-file packaged.yaml `
  --region $Region

# 5. Triển khai Root Stack (tự động tạo 5 Nested Stacks theo đúng thứ tự phụ thuộc)
aws cloudformation deploy `
  --template-file packaged.yaml `
  --stack-name $StackName `
  --region $Region `
  --parameter-overrides `
      ProjectName=nt548-lab01-cfn `
      AllowedSshCidr="$MyIp/32" `
      KeyName=vockey `
      InstanceType=t3.micro

# 6. Xem kết quả Outputs của Stack
aws cloudformation describe-stacks `
  --stack-name $StackName `
  --region $Region `
  --query "Stacks[0].Outputs[*].{Key:OutputKey,Value:OutputValue}" `
  --output table
```

### Chạy kiểm thử CloudFormation

```powershell
cd ..
.\scripts\verify-infra.ps1 -Mode cloudformation -StackName nt548-lab01-cfn -KeyPath "$env:USERPROFILE\Downloads\labsuser.pem"
```

Kết quả:

![](assets/20261205_234648_image.png)

### Xóa toàn bộ CloudFormation Stack sau khi kiểm thử xong

```powershell
cd cloudformation
.\destroy.ps1 -StackName nt548-lab01-cfn
```

*(Thêm cờ `-DeleteBucket` nếu muốn xóa luôn cả S3 bucket chứa template sau khi hoàn tất lab.)*

Kết quả:

![](assets/20261205_235033_image.png)

---

## 6. Phần 3: Kiểm thử từng dịch vụ (Test Cases TC01 – TC09)

### 6.1. Kiểm thử tự động bằng script `verify-infra.ps1`

Script [verify-infra.ps1](./scripts/verify-infra.ps1) kiểm tra tự động từ **TC01 đến TC08** bằng AWS CLI và OpenSSH, hoạt động cho cả Terraform và CloudFormation:

```powershell
# Kiểm thử hạ tầng Terraform
.\scripts\verify-infra.ps1 -Mode terraform -KeyPath "$env:USERPROFILE\Downloads\labsuser.pem"

# Kiểm thử hạ tầng CloudFormation
.\scripts\verify-infra.ps1 -Mode cloudformation -StackName nt548-lab01-cfn -KeyPath "$env:USERPROFILE\Downloads\labsuser.pem"
```

### 6.2. Bảng chi tiết toàn bộ Test Cases


|  Mã TC  | Dịch vụ kiểm thử           | Mô tả kịch bản kiểm thử                                                                                                                                                        | Kết quả mong đợi                                                                                                                                             | Cách thực hiện                                                |
| :-------: | :----------------------------- | :----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | :--------------------------------------------------------------------------------------------------------------------------------------------------------------- | :--------------------------------------------------------------- |
| **TC01** | **VPC & Default SG**           | Kiểm tra VPC ở trạng thái`available`, bật `enableDnsHostnames`, có Default Security Group thuộc đúng VPC.                                                                   | `State = available`, `EnableDnsHostnames = true`, tồn tại Default SG.                                                                                          | Tự động (`verify-infra.ps1`) hoặc AWS Console → VPC.        |
| **TC02** | **Subnets**                    | Kiểm tra Public Subnet bật tự động cấp Public IP; Private Subnet tắt tự động cấp Public IP.                                                                               | Public:`MapPublicIpOnLaunch = true`; Private: `MapPublicIpOnLaunch = false`.                                                                                     | Tự động (`verify-infra.ps1`).                                 |
| **TC03** | **Internet Gateway**           | Kiểm tra IGW được tạo và gắn (`attached`) đúng vào VPC.                                                                                                                    | `Attachments[].State = available` với đúng `VpcId`.                                                                                                           | Tự động (`verify-infra.ps1`).                                 |
| **TC04** | **NAT Gateway**                | Kiểm tra NAT Gateway ở trạng thái`available`, nằm trong **Public Subnet** và đã gắn Elastic IP.                                                                             | `State = available`, `SubnetId = PublicSubnetId`, có `PublicIp` (EIP).                                                                                          | Tự động (`verify-infra.ps1`).                                 |
| **TC05** | **Route Tables**               | Kiểm tra định tuyến và liên kết Subnet của cả 2 bảng định tuyến.                                                                                                        | Public RT gắn Public Subnet (`0.0.0.0/0 -> IGW`); Private RT gắn Private Subnet (`0.0.0.0/0 -> NAT GW`).                                                       | Tự động (`verify-infra.ps1`).                                 |
| **TC06** | **Security Groups**            | Kiểm tra nguyên tắc đặc quyền tối thiểu trên cả 2 Security Groups.                                                                                                         | Public SG: chỉ mở TCP 22 cho đúng`<YOUR_IP>/32` (không có `0.0.0.0/0`). Private SG: chỉ mở TCP 22 cho `SourceSecurityGroupId = PublicSG`.                | Tự động (`verify-infra.ps1`).                                 |
| **TC07** | **EC2 Instances**              | Kiểm tra trạng thái, vị trí Subnet, địa chỉ IP và cấu hình bảo mật IMDSv2 của 2 EC2.                                                                                   | Public EC2`running` có Public IP; Private EC2 `running` **không** có Public IP; cả hai đều bật `HttpTokens = required`.                                   | Tự động (`verify-infra.ps1`).                                 |
| **TC08a** | **Public EC2 + IGW (E2E)**     | SSH trực tiếp từ máy cá nhân vào Public EC2 và kiểm tra truy cập Internet ra ngoài.                                                                                       | SSH thành công;`curl https://checkip.amazonaws.com` trả về đúng **Public IP của Public EC2**.                                                             | Tự động (khi truyền`-KeyPath`) hoặc thủ công bên dưới. |
| **TC08b** | **Private EC2 + NAT GW (E2E)** | SSH vào Private EC2 thông qua Public EC2 (Bastion ProxyJump) và kiểm tra truy cập Internet ra ngoài qua NAT Gateway.                                                           | SSH thành công qua Bastion;`curl https://checkip.amazonaws.com` bên trong Private EC2 trả về **trùng khớp chính xác với Elastic IP của NAT Gateway**. | Tự động (khi truyền`-KeyPath`) hoặc thủ công bên dưới. |
| **TC09** | **Negative Security Test**     | Kiểm chứng tính cô lập & bảo mật: (1) Thử SSH trực tiếp từ máy cá nhân vào Private IP; (2) Đổi sang mạng khác (vd: 4G/Hotspot khác IP) rồi SSH vào Public EC2. | Cả hai đều bị chặn (`Connection timed out`).                                                                                                                | Kiểm thử thủ công.                                           |

### 6.3. Lệnh kiểm thử SSH thủ công (dùng để demo & chụp màn hình)

Thay `<PUBLIC_IP>`, `<PRIVATE_IP>`, `<NAT_EIP>` bằng giá trị lấy từ output:

```powershell
$KeyPath   = "$env:USERPROFILE\Downloads\labsuser.pem"
$PublicIp  = "<PUBLIC_IP>"
$PrivateIp = "<PRIVATE_IP>"

# 1. SSH trực tiếp vào Public EC2 (Bastion Host)
ssh -i $KeyPath ec2-user@$PublicIp

# Bên trong Public EC2, kiểm tra Internet và ping Private EC2:
#   curl -s https://checkip.amazonaws.com   # -> Phải ra đúng <PUBLIC_IP>
#   ping -c 3 <PRIVATE_IP>                  # -> Phải nhận phản hồi (nhờ rule ICMP từ Public SG)
#   exit

# 2. SSH bảo mật vào Private EC2 qua Bastion bằng ProxyCommand (KHÔNG copy file .pem lên Bastion!)
ssh -i $KeyPath -o "ProxyCommand=ssh -i `"$KeyPath`" -W %h:%p ec2-user@$PublicIp" ec2-user@$PrivateIp

# Bên trong Private EC2, kiểm chứng NAT Gateway hoạt động:
#   hostname -I                             # -> Chỉ có Private IP (10.x.2.x)
#   curl -s https://checkip.amazonaws.com   # -> PHẢI TRÙNG KHỚP VỚI <NAT_EIP> của NAT Gateway!
#   sudo dnf check-update                   # -> Tải metadata gói thành công qua Internet
#   exit
```

---

## 7. Các biện pháp bảo mật đã áp dụng

1. **Chặn mở rộng cổng SSH (`0.0.0.0/0`):** Cả Terraform (`validation` block) và CloudFormation (`AllowedPattern` bắt buộc `/32`) đều từ chối triển khai nếu người dùng cố tình nhập `0.0.0.0/0`.
2. **Tham chiếu Security Group (SG-to-SG):** Private EC2 Security Group chỉ chấp nhận SSH/ICMP từ **Security Group ID** của Public EC2 thay vì mở rộng theo dải IP của cả Subnet.
3. **Không lưu Private Key trên Bastion Host:** Sử dụng SSH `ProxyCommand` / `ProxyJump` giúp khóa bí mật `.pem` chỉ tồn tại duy nhất trên máy cục bộ.
4. **Khóa Default Security Group (Terraform):** Quản lý tường minh `aws_default_security_group` và loại bỏ toàn bộ rule ingress/egress mặc định theo chuẩn CIS AWS Benchmark.
5. **Tăng cường bảo mật EC2:** Bắt buộc sử dụng **IMDSv2** (`HttpTokens = required`) chống lỗ hổng SSRF đánh cắp metadata, và mã hóa ổ đĩa gốc EBS (`gp3`, `Encrypted = true`).
6. **Bảo mật S3 lưu CloudFormation templates:** Tự động bật `BlockPublicAccess` (4/4), mã hóa `AES256`, `Versioning` và Bucket Policy chặn truy cập không dùng HTTPS (`aws:SecureTransport = false`).
7. **Bảo mật mã nguồn Git:** File `.gitignore` chặn tuyệt đối các tập tin nhạy cảm (`.pem`, `.tfstate`, `terraform.tfvars`, `packaged.yaml`).

---

## 8. So sánh Terraform và CloudFormation trong bài lab


| Tiêu chí                         | Terraform                                                                                               | AWS CloudFormation                                                                                                                |
| :--------------------------------- | :------------------------------------------------------------------------------------------------------ | :-------------------------------------------------------------------------------------------------------------------------------- |
| **Ngôn ngữ**                     | HCL (HashiCorp Configuration Language)                                                                  | YAML / JSON                                                                                                                       |
| **Cơ chế Module hóa**           | **Terraform Modules** cục bộ (`source = "./modules/..."`), không cần lưu trữ trung gian           | **Nested Stacks** (`AWS::CloudFormation::Stack`), yêu cầu upload template con lên **Amazon S3** (`aws cloudformation package`) |
| **Quản lý trạng thái (State)** | Lưu file`terraform.tfstate` (cục bộ hoặc remote backend S3)                                         | AWS tự quản lý hoàn toàn trạng thái Stack ở phía server                                                                  |
| **Xem trước thay đổi**         | `terraform plan` rất trực quan, nhanh                                                                 | Change Sets (`aws cloudformation create-change-set`)                                                                              |
| **Tự động Rollback khi lỗi**   | Không tự động rollback (giữ lại các resource đã tạo thành công, sửa lỗi rồi`apply` lại) | Tự động Rollback toàn bộ Stack về trạng thái trước đó nếu có lỗi                                                   |
| **Khả năng đa nền tảng**      | Multi-cloud (AWS, Azure, GCP, Kubernetes...)                                                            | Chuyên biệt sâu cho AWS (tích hợp sẵn SSM Dynamic Parameter, IAM...)                                                        |
| **Xử lý Default Security Group** | Hỗ trợ resource chuyên biệt`aws_default_security_group` để adopt & chỉnh sửa                    | VPC tự sinh ra và trả về qua`!GetAtt VPC.DefaultSecurityGroup`                                                                |

---

## 9. Dọn dẹp tài nguyên & Xử lý lỗi thường gặp

### Cảnh báo chi phí AWS Academy

**NAT Gateway và Elastic IP tính phí theo từng giờ hoạt động.** Ngay sau khi hoàn tất kiểm thử và chụp hình bằng chứng, **bắt buộc xóa sạch tài nguyên**:

- **Terraform:** `cd Lab_1\terraform; terraform destroy`
- **CloudFormation:** `cd Lab_1\cloudformation; .\destroy.ps1 -DeleteBucket`
- Kiểm tra lại trên AWS Console: **VPC → NAT Gateways** (phải ở trạng thái `Deleted`) và **VPC → Elastic IPs** (không còn EIP dư thừa).

### Các lỗi thường gặp & Cách khắc phục


| Triệu chứng lỗi                                    | Nguyên nhân                                                       | Cách khắc phục                                                                                         |
| :---------------------------------------------------- | :------------------------------------------------------------------ | :-------------------------------------------------------------------------------------------------------- |
| `ExpiredToken` khi chạy `aws` / `terraform`          | Session token của AWS Academy hết hạn (sau ~4 giờ)              | Bấm**Start Lab** lại trên AWS Academy và copy credentials mới vào `~/.aws/credentials`.             |
| `allowed_ssh_cidr` báo lỗi validation               | Truyền`0.0.0.0/0` hoặc thiếu hậu tố `/32`                      | Lấy IP thật và truyền đúng định dạng`x.x.x.x/32`.                                                |
| SSH vào Public EC2 bị`Connection timed out`         | IP mạng của máy bạn vừa thay đổi (đổi Wi-Fi / reset modem) | Lấy lại IP mới, cập nhật`allowed_ssh_cidr` rồi chạy lại `terraform apply` hoặc `.\deploy.ps1`.   |
| SSH báo`Permissions for 'labsuser.pem' are too open` | File`.pem` trên Windows chưa giới hạn quyền đọc              | Chạy lại 2 lệnh`icacls` ở [Mục 3.3](#33-chuẩn-bị-ssh-key-pair-vockey).                             |
| `InvalidKeyPair.NotFound`                             | Tên Key Pair không tồn tại ở region`us-east-1`                 | Kiểm tra tên key trong EC2 → Key Pairs (mặc định AWS Academy là`vockey`).                          |
| `Cannot delete VPC: DependencyViolation`              | Còn tài nguyên phụ thuộc chưa giải phóng xong               | Chờ 1–2 phút cho NAT Gateway giải phóng ENI rồi chạy lại`terraform destroy` hoặc `delete-stack`. |
