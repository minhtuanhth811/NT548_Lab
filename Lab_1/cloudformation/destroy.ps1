<#
.SYNOPSIS
    Deletes the NT548 Lab 01 CloudFormation stack (including all Nested Stacks) to stop AWS charges.
.EXAMPLE
    .\destroy.ps1
.EXAMPLE
    .\destroy.ps1 -StackName nt548-lab01-cfn -DeleteBucket
#>
[CmdletBinding()]
param(
    [string]$StackName = "nt548-lab01-cfn",
    [string]$Region = "us-east-1",
    [string]$S3Bucket = "",
    [switch]$DeleteBucket
)

$ErrorActionPreference = "Stop"

Write-Host "[1/2] Deleting CloudFormation stack '$StackName' in $Region..." -ForegroundColor Cyan
aws cloudformation delete-stack --stack-name $StackName --region $Region
if ($LASTEXITCODE -ne 0) { throw "Failed to initiate stack deletion." }

Write-Host "[2/2] Waiting for stack deletion to complete (NAT Gateway cleanup takes ~2-3 minutes)..." -ForegroundColor Yellow
aws cloudformation wait stack-delete-complete --stack-name $StackName --region $Region
if ($LASTEXITCODE -ne 0) { throw "Stack deletion failed or timed out. Check CloudFormation console." }

Write-Host "Stack '$StackName' and all nested stacks have been deleted." -ForegroundColor Green

# Clean local packaged.yaml if present
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$packagedTemplate = Join-Path $scriptDir "packaged.yaml"
if (Test-Path $packagedTemplate) {
    Remove-Item -Path $packagedTemplate -Force
}

if ($DeleteBucket) {
    if ([string]::IsNullOrWhiteSpace($S3Bucket)) {
        $accountId = (aws sts get-caller-identity --query Account --output text).Trim()
        $S3Bucket = "nt548-lab01-cfn-$accountId-$Region"
    }
    Write-Host "Removing S3 bucket '$S3Bucket' (including object versions)..." -ForegroundColor Yellow
    $versions = aws s3api list-object-versions --bucket $S3Bucket --region $Region --output json | ConvertFrom-Json
    if ($versions.Versions) {
        foreach ($v in $versions.Versions) {
            aws s3api delete-object --bucket $S3Bucket --key $v.Key --version-id $v.VersionId --region $Region | Out-Null
        }
    }
    if ($versions.DeleteMarkers) {
        foreach ($d in $versions.DeleteMarkers) {
            aws s3api delete-object --bucket $S3Bucket --key $d.Key --version-id $d.VersionId --region $Region | Out-Null
        }
    }
    aws s3api delete-bucket --bucket $S3Bucket --region $Region
    Write-Host "S3 bucket '$S3Bucket' deleted." -ForegroundColor Green
}

