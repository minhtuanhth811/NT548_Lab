# BÁO CÁO THỰC HÀNH 02

## Câu 2: Triển khai hạ tầng AWS bằng CloudFormation và tự động hóa với CodePipeline

**Môn học:** Công nghệ DevOps và Ứng dụng (NT548)  
**Sinh viên:** `<HỌ VÀ TÊN>`  
**MSSV:** `<MSSV>`  
**Lớp:** `<MÃ LỚP>`

## 1. Mục tiêu

Lab 2.2 xây dựng hạ tầng AWS bằng CloudFormation Nested Stacks, kiểm tra template bằng `cfn-lint` và Taskcat, sau đó tự động hóa quy trình từ CodeCommit đến CloudFormation bằng CodeBuild và CodePipeline.

## PHẦN 1 — TRIỂN KHAI HẠ TẦNG BẰNG CLOUDFORMATION

Phần này thực hiện yêu cầu xây dựng hạ tầng AWS bằng CloudFormation Nested Stacks.

### 1.1. Kiến trúc

```text
CodeCommit -> CodePipeline Source -> CodeBuild -> CloudFormation Deploy
                                      |
                                      +-- cfn-lint
                                      +-- aws cloudformation package
                                      `-- Taskcat
```

Root template [main.yaml](./cloudformation/main.yaml) gọi năm nested template:

```text
main.yaml
|- nested/vpc.yaml
|- nested/nat-gateway.yaml
|- nested/route-tables.yaml
|- nested/security-groups.yaml
`- nested/ec2.yaml
```

Lệnh `aws cloudformation package` upload các template con lên S3 và tạo `packaged.yaml` chứa các URL S3 tương ứng.

### 1.2. Thiết kế hạ tầng

#### 1.2.1. VPC và subnet

File [vpc.yaml](./cloudformation/nested/vpc.yaml) tạo VPC `10.1.0.0/16`, public subnet `10.1.1.0/24`, private subnet `10.1.2.0/24` và Internet Gateway. Public subnet tự động cấp public IPv4; private subnet không cấp public IPv4.

#### 1.2.2. NAT Gateway và route table

File [nat-gateway.yaml](./cloudformation/nested/nat-gateway.yaml) tạo Elastic IP và NAT Gateway trong public subnet. File [route-tables.yaml](./cloudformation/nested/route-tables.yaml) cấu hình:

- Public route: `0.0.0.0/0 -> Internet Gateway`.
- Private route: `0.0.0.0/0 -> NAT Gateway`.

Nhờ đó private EC2 truy cập Internet outbound được nhưng không nhận kết nối trực tiếp từ Internet.

#### 1.2.3. Security Groups

File [security-groups.yaml](./cloudformation/nested/security-groups.yaml) tạo public và private Security Group. Public SG chỉ cho phép SSH từ `AllowedSshCidr` dạng `/32`. Private SG cho phép SSH và ICMP từ public SG, không mở SSH từ `0.0.0.0/0`.

#### 1.2.4. EC2

File [ec2.yaml](./cloudformation/nested/ec2.yaml) tạo public EC2 làm Bastion Host và private EC2 trong private subnet. EC2 sử dụng IMDSv2, EBS mã hóa, volume `gp3` và tự xóa root volume khi instance bị xóa.

### 1.3. Các file chính

| File | Vai trò |
|---|---|
| [main.yaml](./cloudformation/main.yaml) | Root stack điều phối nested stack |
| [vpc.yaml](./cloudformation/nested/vpc.yaml) | VPC, subnet, Internet Gateway |
| [nat-gateway.yaml](./cloudformation/nested/nat-gateway.yaml) | Elastic IP, NAT Gateway |
| [route-tables.yaml](./cloudformation/nested/route-tables.yaml) | Route table và association |
| [security-groups.yaml](./cloudformation/nested/security-groups.yaml) | Public/private Security Group |
| [ec2.yaml](./cloudformation/nested/ec2.yaml) | Public/private EC2 |
| [buildspec.yml](./buildspec.yml) | Các bước CodeBuild |
| [taskcat.yml](./taskcat.yml) | Cấu hình Taskcat |
| [pipeline.yaml](./pipeline.yaml) | CodeCommit, CodeBuild, CodePipeline |

`packaged.yaml` và `template-config.json` là artifact sinh trong quá trình build, không phải source file cần commit.

## PHẦN 2 — AWS CODEBUILD, CFN-LINT VÀ TASKCAT

Phần này thực hiện yêu cầu dùng AWS CodeBuild, tích hợp `cfn-lint` và Taskcat để kiểm tra tính đúng đắn của mã CloudFormation.

### 2.1. Kiểm tra bằng cfn-lint

File [buildspec.yml](./buildspec.yml) cài `cfn-lint` trong phase `install` và kiểm tra root template, nested template trong phase `pre_build`.

Chạy local:

```powershell
cd D:\UIT\NT548\NT548_Lab
cfn-lint Lab_2/2.2/cloudformation/main.yaml --ignore-checks W3002
cfn-lint Lab_2/2.2/cloudformation/nested/*.yaml
cfn-lint Lab_2/2.2/pipeline.yaml
```

`W3002` được bỏ qua ở root template vì các nested template dùng đường dẫn tương đối trước khi được xử lý bởi lệnh `package`. Các `DependsOn` dư thừa gây `W3005` đã được loại bỏ; CloudFormation tự suy ra dependency từ `Ref` và `GetAtt`.

Nếu cfn-lint trả về exit code khác `0`, CodeBuild dừng và CodePipeline không chuyển sang Deploy.

### 2.2. Kiểm thử bằng Taskcat

File [taskcat.yml](./taskcat.yml) kiểm thử tại `us-east-1` với `ProjectName`, `AllowedSshCidr`, `KeyName` và `InstanceType`.

Sau khi có `packaged.yaml`, chạy:

```powershell
cd D:\UIT\NT548\NT548_Lab\Lab_2\2.2
taskcat test run --input-file taskcat.yml --project-root .
```

Taskcat có thể tạo tài nguyên AWS thật rồi tự xóa test stack sau khi chạy. Vì vậy stack biến mất sau test là bình thường; cần theo dõi NAT Gateway, EC2 và S3 để tránh chi phí.

## PHẦN 3 — AWS CODEPIPELINE VÀ CODECOMMIT

Phần này thực hiện yêu cầu tự động hóa quy trình build và deploy từ mã nguồn trên CodeCommit.

### 3.1. Package và deploy thủ công

Kiểm tra đúng tài khoản:

```powershell
aws sts get-caller-identity
```

Package nested template:

```powershell
$Region = "us-east-1"
$AccountId = (aws sts get-caller-identity --query Account --output text).Trim()
$Bucket = "nt548-lab22-cfn-$AccountId-$Region"
```

Tạo S3 bucket để lưu các nested template. Tên bucket phải duy nhất trên toàn AWS:

```powershell
aws s3api head-bucket --bucket $Bucket --region $Region 2>$null

if ($LASTEXITCODE -ne 0) {
  aws s3api create-bucket `
    --bucket $Bucket `
    --region $Region
}

aws s3api put-public-access-block `
  --bucket $Bucket `
  --public-access-block-configuration `
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true `
  --region $Region

aws cloudformation package `
  --template-file Lab_2/2.2/cloudformation/main.yaml `
  --s3-bucket $Bucket `
  --s3-prefix cfn-templates `
  --output-template-file Lab_2/2.2/packaged.yaml `
  --region $Region
```

Deploy stack:

```powershell
$MyIp = (Invoke-RestMethod -Uri "https://checkip.amazonaws.com").Trim()

aws cloudformation deploy `
  --template-file Lab_2/2.2/packaged.yaml `
  --stack-name nt548-lab22-cfn-stack `
  --region us-east-1 `
  --capabilities CAPABILITY_IAM `
  --parameter-overrides `
    ProjectName=nt548-lab02-cfn `
    AllowedSshCidr="$MyIp/32" `
    KeyName=vockey `
    InstanceType=t3.micro
```

Stack thành công khi có trạng thái `CREATE_COMPLETE`.

### 3.2. CodePipeline

File [pipeline.yaml](./pipeline.yaml) tạo S3 artifact bucket, CodeCommit repository, CodeBuild project, các IAM role và pipeline gồm ba stage. Source stage theo dõi repository `NT548_Lab` trên CodeCommit ở branch `lab2.2`.

Deploy pipeline stack:

```powershell
$MyIp = (Invoke-RestMethod -Uri "https://checkip.amazonaws.com").Trim()
aws cloudformation deploy `
  --template-file Lab_2/2.2/pipeline.yaml `
  --stack-name nt548-lab22-pipeline `
  --region us-east-1 `
  --capabilities CAPABILITY_IAM `
  --parameter-overrides `
    RepositoryName=NT548_Lab `
    BranchName=lab2.2 `
    AllowedSshCidr="$MyIp/32" `
    KeyName=vockey `
    InstanceType=t3.micro
```

Sau khi pipeline được tạo, mỗi commit push lên branch `lab2.2` của CodeCommit sẽ tạo `SourceArtifact` và kích hoạt Build.

```text
CodeCommit (lab2.2) -> Source -> Build -> Deploy
                              |
                              +-- cfn-lint
                              +-- package
                              `-- Taskcat
```

Build stage đọc [buildspec.yml](./buildspec.yml), kiểm tra template, package nested template, chạy Taskcat rồi xuất `packaged.yaml` và `template-config.json` thành `BuildArtifact`.

Deploy stage dùng:

```text
TemplatePath: BuildArtifact::packaged.yaml
TemplateConfiguration: BuildArtifact::template-config.json
ActionMode: CREATE_UPDATE
```

Nếu Source hoặc Build thất bại, pipeline dừng và không deploy hạ tầng.

### 3.3. Kiểm tra kết quả

```powershell
aws cloudformation describe-stacks `
  --stack-name nt548-lab22-cfn-stack `
  --region us-east-1 `
  --query "Stacks[0].{Status:StackStatus,Reason:StackStatusReason}" `
  --output table

aws cloudformation list-stack-resources `
  --stack-name nt548-lab22-cfn-stack `
  --region us-east-1 `
  --output table
```

Kết quả cần có VPC, subnet, Internet Gateway, NAT Gateway, route table, Security Group và EC2. Public EC2 được dùng làm Bastion Host để truy cập private EC2. Từ private EC2 có thể kiểm tra NAT bằng:

```bash
curl https://checkip.amazonaws.com
curl -I https://amazon.com
```

## 4. KẾT QUẢ VÀ BẰNG CHỨNG

| Hạng mục | Kết quả mong đợi |
|---|---|
| cfn-lint | Không có lỗi trên các template |
| Taskcat | Test stack tạo thành công và cleanup hoàn tất |
| CodeBuild | Có `packaged.yaml`, `template-config.json` |
| Pipeline Source | Nhận commit từ CodeCommit branch `lab2.2` |
| Pipeline Build | Validate, package và test thành công |
| Pipeline Deploy | Stack đạt `CREATE_COMPLETE` hoặc `UPDATE_COMPLETE` |
| Kết nối mạng | Private EC2 truy cập Internet qua NAT Gateway |

Cần bổ sung ảnh chụp account identity, S3, CloudFormation, CodeBuild, Taskcat, CodePipeline và SSH vào báo cáo khi thực hiện trên AWS.

## 5. DỌN TÀI NGUYÊN

Chờ pipeline/CodeBuild chạy xong trước khi dọn. Xóa pipeline stack sẽ xóa cả repo CodeCommit; giữ code cần thiết ở local/GitHub.

### Xóa các stack

```powershell
$Region = "us-east-1"

# Stack deploy thủ công và stack do pipeline deploy là hai stack riêng.
aws cloudformation delete-stack --stack-name nt548-lab22-cfn-stack --region $Region
aws cloudformation delete-stack --stack-name nt548-lab02-cfn-stack --region $Region
aws cloudformation delete-stack --stack-name nt548-lab22-pipeline --region $Region

aws cloudformation wait stack-delete-complete --stack-name nt548-lab22-cfn-stack --region $Region
aws cloudformation wait stack-delete-complete --stack-name nt548-lab02-cfn-stack --region $Region
aws cloudformation wait stack-delete-complete --stack-name nt548-lab22-pipeline --region $Region

# Nếu Taskcat còn stack test, thay TEN_STACK_TCAT bằng tên root stack trong console.
# Không xóa từng nested stack hoặc stack hệ thống AWS Academy.
aws cloudformation delete-stack --stack-name TEN_STACK_TCAT --region $Region
aws cloudformation wait stack-delete-complete --stack-name TEN_STACK_TCAT --region $Region
```

Bỏ qua hai lệnh `TEN_STACK_TCAT` nếu không còn stack test. Chờ xóa stack xong rồi mới xóa bucket chứa template.

### Xóa bucket package và Taskcat

```powershell
aws s3 rb s3://nt548-lab22-cfn-560581133179-us-east-1 --force --region $Region

# Nếu còn bucket Taskcat, thay TEN_BUCKET_TCAT bằng tên bucket rồi chạy cho từng bucket.
aws s3 rb s3://TEN_BUCKET_TCAT --force --region $Region
```

### Xóa bucket artifact của pipeline

Bucket này được giữ lại sau khi xóa stack và có versioning. Dùng tên bucket của lần triển khai hiện tại; nếu tạo lại stack thì tên sẽ đổi.

```powershell
$ArtifactBucket = "nt548-lab22-pipeline-artifactbucket-wpds01vwbubh"
$Versions = aws s3api list-object-versions --bucket $ArtifactBucket --region $Region --output json | ConvertFrom-Json
foreach ($Version in $Versions.Versions) {
    aws s3api delete-object --bucket $ArtifactBucket --key $Version.Key --version-id $Version.VersionId --region $Region
}
foreach ($Marker in $Versions.DeleteMarkers) {
    aws s3api delete-object --bucket $ArtifactBucket --key $Marker.Key --version-id $Marker.VersionId --region $Region
}
aws s3 rb "s3://$ArtifactBucket" --force --region $Region
```

## 6. KẾT LUẬN

Lab 2.2 triển khai hạ tầng AWS bằng CloudFormation Nested Stacks, giúp tách mạng và máy chủ thành các module dễ kiểm tra, tái sử dụng và bảo trì. `cfn-lint` kiểm tra tính đúng đắn, Taskcat kiểm thử khả năng triển khai, CodeBuild thực hiện validate/package, còn CodePipeline điều phối quy trình từ CodeCommit đến CloudFormation Deploy. Mô hình public/private subnet, Bastion Host và NAT Gateway minh họa cách phân tách mạng và kiểm soát truy cập trong AWS.
