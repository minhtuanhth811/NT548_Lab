<#
.SYNOPSIS
    Packages and deploys the NT548 Lab 01 CloudFormation Nested Stacks.
.EXAMPLE
    .\deploy.ps1 -KeyName vockey
.EXAMPLE
    .\deploy.ps1 -KeyName vockey -AllowedSshCidr "203.0.113.10/32" -StackName nt548-lab01-cfn
#>
[CmdletBinding()]
param(
    [string]$StackName = "nt548-lab01-cfn",
    [string]$ProjectName = "nt548-lab01-cfn",
    [string]$Region = "us-east-1",
    [string]$KeyName = "vockey",
    [string]$InstanceType = "t3.micro",
    [string]$AllowedSshCidr = "",
    [string]$S3Bucket = ""
)

$ErrorActionPreference = "Stop"

# 1. Verify AWS credentials
Write-Host "[1/5] Checking AWS credentials..." -ForegroundColor Cyan
$identityJson = aws sts get-caller-identity --output json
if ($LASTEXITCODE -ne 0) {
    throw "AWS credentials are missing or expired. Please refresh ~/.aws/credentials from AWS Academy Learner Lab."
}
$identity = $identityJson | ConvertFrom-Json
$accountId = $identity.Account
Write-Host "      Authenticated as Account: $accountId ($($identity.Arn))" -ForegroundColor Green

# 2. Detect public IP if AllowedSshCidr not explicitly provided
if ([string]::IsNullOrWhiteSpace($AllowedSshCidr)) {
    Write-Host "[2/5] Detecting your current public IPv4 address..." -ForegroundColor Cyan
    $myIp = (Invoke-RestMethod -Uri "https://checkip.amazonaws.com").Trim()
    $AllowedSshCidr = "$myIp/32"
}
if ($AllowedSshCidr -eq "0.0.0.0/0") {
    throw "Security violation: AllowedSshCidr must NOT be 0.0.0.0/0. Use <YOUR_IP>/32."
}
Write-Host "      Allowed SSH CIDR: $AllowedSshCidr" -ForegroundColor Green

# 3. Ensure S3 bucket exists for CloudFormation Nested Stack templates
if ([string]::IsNullOrWhiteSpace($S3Bucket)) {
    $S3Bucket = "nt548-lab01-cfn-$accountId-$Region"
}
Write-Host "[3/5] Ensuring S3 bucket '$S3Bucket' exists for nested templates..." -ForegroundColor Cyan

$ErrorActionPreference = "Continue"
aws s3api head-bucket --bucket $S3Bucket --region $Region 2>$null | Out-Null
$bucketExists = ($LASTEXITCODE -eq 0)
$ErrorActionPreference = "Stop"

if (-not $bucketExists) {
    Write-Host "      Creating S3 bucket '$S3Bucket' in $Region..." -ForegroundColor Yellow
    if ($Region -eq "us-east-1") {
        aws s3api create-bucket --bucket $S3Bucket --region $Region | Out-Null
    } else {
        aws s3api create-bucket --bucket $S3Bucket --region $Region --create-bucket-configuration LocationConstraint=$Region | Out-Null
    }
    if ($LASTEXITCODE -ne 0) { throw "Failed to create S3 bucket '$S3Bucket'." }

    # Apply security defaults: Block Public Access, SSE-S3 encryption, Versioning, Enforce HTTPS
    aws s3api put-public-access-block --bucket $S3Bucket --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true" | Out-Null
    aws s3api put-bucket-encryption --bucket $S3Bucket --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}' | Out-Null
    aws s3api put-bucket-versioning --bucket $S3Bucket --versioning-configuration Status=Enabled | Out-Null

    $bucketPolicy = @"
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyInsecureTransport",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:*",
      "Resource": [
        "arn:aws:s3:::$S3Bucket",
        "arn:aws:s3:::$S3Bucket/*"
      ],
      "Condition": {
        "Bool": {
          "aws:SecureTransport": "false"
        }
      }
    }
  ]
}
"@
    $policyTempFile = Join-Path $env:TEMP "cfn-bucket-policy-$accountId.json"
    Set-Content -Path $policyTempFile -Value $bucketPolicy -Encoding Ascii
    aws s3api put-bucket-policy --bucket $S3Bucket --policy "file://$policyTempFile" | Out-Null
    Remove-Item -Path $policyTempFile -Force -ErrorAction SilentlyContinue
    Write-Host "      S3 bucket created with Block Public Access, AES256 encryption, Versioning, and TLS-only policy." -ForegroundColor Green
} else {
    Write-Host "      Using existing S3 bucket '$S3Bucket'." -ForegroundColor Green
}

# 4. Package Nested Stacks (uploads ./nested/*.yaml to S3 and rewrites TemplateURLs)
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$mainTemplate = Join-Path $scriptDir "main.yaml"
$packagedTemplate = Join-Path $scriptDir "packaged.yaml"

Write-Host "[4/5] Packaging nested templates and uploading to s3://$S3Bucket/templates/ ..." -ForegroundColor Cyan
aws cloudformation package `
    --template-file $mainTemplate `
    --s3-bucket $S3Bucket `
    --s3-prefix "templates" `
    --output-template-file $packagedTemplate `
    --region $Region

if ($LASTEXITCODE -ne 0) { throw "aws cloudformation package failed." }

# 5. Deploy root stack
Write-Host "[5/5] Deploying CloudFormation stack '$StackName' (this may take 3-5 minutes due to NAT Gateway)..." -ForegroundColor Cyan
aws cloudformation deploy `
    --template-file $packagedTemplate `
    --stack-name $StackName `
    --region $Region `
    --no-fail-on-empty-changeset `
    --parameter-overrides `
        "ProjectName=$ProjectName" `
        "AllowedSshCidr=$AllowedSshCidr" `
        "KeyName=$KeyName" `
        "InstanceType=$InstanceType"

if ($LASTEXITCODE -ne 0) {
    Write-Host "Deployment failed! Recent failed events:" -ForegroundColor Red
    aws cloudformation describe-events --stack-name $StackName --region $Region --filters FailedEvents=true --output table 2>$null
    throw "CloudFormation deployment failed."
}

Write-Host "`nDeployment succeeded! Stack Outputs:" -ForegroundColor Green
aws cloudformation describe-stacks `
    --stack-name $StackName `
    --region $Region `
    --query "Stacks[0].Outputs[*].{Key:OutputKey,Value:OutputValue}" `
    --output table

