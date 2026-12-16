# NT548 Lab 2.2 - Hướng dẫn chạy từ A đến Z

Tài liệu này hướng dẫn triển khai bộ CloudFormation trong thư mục `cloudformation/` bằng AWS CLI.

## 1. Kiến trúc được triển khai

```text
main.yaml
├── nested/vpc.yaml
├── nested/nat-gateway.yaml
├── nested/route-tables.yaml
├── nested/security-groups.yaml
└── nested/ec2.yaml
```

Các thành phần được tạo:

- VPC, Public Subnet, Private Subnet, Internet Gateway.
- Public Route Table và Private Route Table.
- Elastic IP và NAT Gateway.
- Public/Private Security Group.
- Public Bastion EC2 và Private EC2.

> Không deploy trực tiếp `nested/route-tables.yaml`. File này cần các ID được tạo bởi VPC và NAT Gateway. Luôn deploy root template sau khi package.

## 2. Công cụ cần có

Kiểm tra trong PowerShell:

```powershell
aws --version
ssh -V
```

AWS CLI phải đăng nhập bằng credentials của AWS Academy Learner Lab.

Kiểm tra account hiện tại:

```powershell
aws sts get-caller-identity
```

Phải chắc chắn account trả về là AWS Lab, không phải tài khoản cá nhân.

## 3. Kiểm tra region và key pair

Lab này sử dụng region `us-east-1`:

```powershell
$Region = "us-east-1"
aws ec2 describe-key-pairs --region $Region --query "KeyPairs[].KeyName" --output table
```

AWS Academy thường sử dụng key pair `vockey` và file private key `labsuser.pem`.

Nếu danh sách không có `vockey`, thay `vockey` trong các lệnh bên dưới bằng key pair đang có.

## 4. Di chuyển vào repository

```powershell
cd D:\UIT\NT548\NT548_Lab
```

Đặt các biến dùng chung:

```powershell
$Region = "us-east-1"
$StackName = "nt548-lab22-cfn-stack"
$AccountId = (aws sts get-caller-identity --query Account --output text).Trim()
$Bucket = "nt548-lab22-cfn-$AccountId-$Region"
$KeyName = "vockey"
```

## 5. Lấy Public IP của máy local

Security Group chỉ cho phép SSH từ IP này:

```powershell
$MyIp = (Invoke-RestMethod -Uri "https://checkip.amazonaws.com").Trim()
$AllowedSshCidr = "$MyIp/32"
Write-Host "Allowed SSH CIDR: $AllowedSshCidr"
```

Nếu đổi Wi-Fi/VPN hoặc IP mạng thay đổi, cần cập nhật lại stack với CIDR mới.

## 6. Tạo S3 bucket cho nested templates

Kiểm tra bucket đã tồn tại chưa:

```powershell
aws s3api head-bucket --bucket $Bucket --region $Region 2>$null
```

Nếu chưa tồn tại, tạo bucket:

```powershell
if ($LASTEXITCODE -ne 0) {
    aws s3api create-bucket --bucket $Bucket --region $Region
}
```

Bật Block Public Access:

```powershell
aws s3api put-public-access-block `
  --bucket $Bucket `
  --public-access-block-configuration `
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true `
  --region $Region
```

## 7. Kiểm tra CloudFormation templates

Nếu đã cài `cfn-lint`:

```powershell
cfn-lint Lab_2/2.2/cloudformation/main.yaml
cfn-lint Lab_2/2.2/cloudformation/nested/*.yaml
```

Nếu máy chưa có `cfn-lint`, có thể bỏ qua bước này hoặc cài bằng:

```powershell
py -m pip install cfn-lint
```

## 8. Package nested templates lên S3

Chạy lệnh sau từ thư mục repository:

```powershell
aws cloudformation package `
  --template-file Lab_2/2.2/cloudformation/main.yaml `
  --s3-bucket $Bucket `
  --s3-prefix cfn-templates `
  --output-template-file Lab_2/2.2/packaged.yaml `
  --region $Region
```

Kiểm tra các file đã upload:

```powershell
aws s3 ls "s3://$Bucket/cfn-templates/" --region $Region
```

Lệnh `package` sẽ upload 5 nested templates và tạo file [packaged.yaml](./packaged.yaml). File này chứa các URL S3 thay cho đường dẫn local.

## 9. Deploy CloudFormation stack

```powershell
aws cloudformation deploy `
  --template-file Lab_2/2.2/packaged.yaml `
  --stack-name $StackName `
  --region $Region `
  --capabilities CAPABILITY_IAM `
  --parameter-overrides `
    ProjectName=nt548-lab02-cfn `
    AllowedSshCidr=$AllowedSshCidr `
    KeyName=$KeyName `
    InstanceType=t3.micro
```

Quá trình có thể mất vài phút vì NAT Gateway và EC2 cần thời gian khởi tạo.

## 10. Theo dõi trạng thái stack

```powershell
aws cloudformation describe-stacks `
  --stack-name $StackName `
  --region $Region `
  --query "Stacks[0].{Status:StackStatus,Reason:StackStatusReason}" `
  --output table
```

Trạng thái thành công:

```text
CREATE_COMPLETE
```

Nếu thất bại, xem event:

```powershell
aws cloudformation describe-stack-events `
  --stack-name $StackName `
  --region $Region `
  --query "StackEvents[?ResourceStatus=='CREATE_FAILED'].[LogicalResourceId,ResourceStatusReason]" `
  --output table
```

## 11. Lấy output của stack

```powershell
aws cloudformation describe-stacks `
  --stack-name $StackName `
  --region $Region `
  --query "Stacks[0].Outputs" `
  --output table
```

Lưu lại:

- `PublicEC2PublicIp`: IP public của Bastion.
- `PrivateEC2PrivateIp`: IP private của Private EC2.
- `NatGatewayId`: ID NAT Gateway.
- `VpcId`: ID VPC.

Có thể lấy riêng hai IP:

```powershell
$PublicIp = aws cloudformation describe-stacks `
  --stack-name $StackName `
  --region $Region `
  --query "Stacks[0].Outputs[?OutputKey=='PublicEC2PublicIp'].OutputValue" `
  --output text

$PrivateIp = aws cloudformation describe-stacks `
  --stack-name $StackName `
  --region $Region `
  --query "Stacks[0].Outputs[?OutputKey=='PrivateEC2PrivateIp'].OutputValue" `
  --output text

Write-Host "Public EC2: $PublicIp"
Write-Host "Private EC2: $PrivateIp"
```

## 12. Kiểm tra resource trong stack

```powershell
aws cloudformation list-stack-resources `
  --stack-name $StackName `
  --region $Region `
  --output table
```

Kiểm tra EC2:

```powershell
aws ec2 describe-instances `
  --region $Region `
  --filters "Name=tag:Project,Values=nt548-lab02-cfn" `
  --query "Reservations[].Instances[].{Id:InstanceId,State:State.Name,PrivateIp:PrivateIpAddress,PublicIp:PublicIpAddress}" `
  --output table
```

## 13. SSH vào Public EC2

Đặt đường dẫn private key:

```powershell
$KeyPath = "$env:USERPROFILE\Downloads\labsuser.pem"
```

SSH trực tiếp vào Bastion:

```powershell
ssh -o IdentitiesOnly=yes -i $KeyPath ec2-user@$PublicIp
```

Nếu gặp `Permission denied (publickey)`, kiểm tra:

1. Key pair của stack có đúng với file `labsuser.pem` không.
2. Username có phải `ec2-user` không.
3. Security Group có cho phép IP hiện tại không.
4. File key có đúng đường dẫn không.

## 14. SSH vào Private EC2 qua Bastion

Chạy trên máy local:

```powershell
$ProxyCommand = "ssh -o IdentitiesOnly=yes -i `"$KeyPath`" -W %h:%p ec2-user@$PublicIp"

ssh `
  -o IdentitiesOnly=yes `
  -i $KeyPath `
  -o "ProxyCommand=$ProxyCommand" `
  ec2-user@$PrivateIp
```

Private EC2 không có Public IP và chỉ được truy cập thông qua Bastion.

## 15. Kiểm tra kết nối Private EC2

Sau khi SSH vào Private EC2:

```bash
curl https://checkip.amazonaws.com
```

Kết quả phải là public IP của NAT Gateway.

Kiểm tra DNS và Internet:

```bash
nslookup amazon.com
curl -I https://amazon.com
```

## 16. Dọn tài nguyên sau khi kiểm thử

NAT Gateway và Elastic IP có thể phát sinh phí. Xóa stack:

```powershell
aws cloudformation delete-stack `
  --stack-name $StackName `
  --region $Region
```

Chờ xóa hoàn tất:

```powershell
aws cloudformation wait stack-delete-complete `
  --stack-name $StackName `
  --region $Region
```

Xóa bucket và các template đã package:

```powershell
aws s3 rb "s3://$Bucket" --force --region $Region
```

Kiểm tra stack đã biến mất:

```powershell
aws cloudformation describe-stacks `
  --stack-name $StackName `
  --region $Region
```

Lỗi `Stack with id ... does not exist` sau bước cleanup là kết quả đúng.

## 17. Tóm tắt nhanh

```text
1. aws sts get-caller-identity
2. Tạo S3 bucket
3. aws cloudformation package
4. aws cloudformation deploy packaged.yaml
5. Kiểm tra CREATE_COMPLETE
6. Lấy Public/Private IP
7. SSH Bastion
8. SSH Private EC2 qua ProxyCommand
9. curl kiểm tra NAT
10. delete-stack và xóa S3 bucket
```
