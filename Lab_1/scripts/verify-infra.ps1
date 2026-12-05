<#
.SYNOPSIS
    Automated verification suite (Test Cases TC01-TC08) for NT548 Lab 01.
    Supports verifying infrastructure deployed by either Terraform or CloudFormation.
.EXAMPLE
    .\verify-infra.ps1 -Mode terraform
.EXAMPLE
    .\verify-infra.ps1 -Mode terraform -KeyPath "$env:USERPROFILE\Downloads\labsuser.pem"
.EXAMPLE
    .\verify-infra.ps1 -Mode cloudformation -StackName nt548-lab01-cfn -KeyPath "$env:USERPROFILE\Downloads\labsuser.pem"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("terraform", "cloudformation")]
    [string]$Mode,

    [string]$Region = "us-east-1",
    [string]$StackName = "nt548-lab01-cfn",
    [string]$KeyPath = ""
)

$ErrorActionPreference = "Stop"
$results = @()

function Add-TestResult {
    param(
        [string]$Id,
        [string]$Service,
        [string]$TestCase,
        [bool]$Passed,
        [string]$Details
    )
    $status = if ($Passed) { "PASS" } else { "FAIL" }
    $color = if ($Passed) { "Green" } else { "Red" }
    Write-Host ("[{0}] {1} ({2}): {3}" -f $status, $Id, $Service, $TestCase) -ForegroundColor $color
    if ($Details) {
        Write-Host ("       -> {0}" -f $Details) -ForegroundColor Gray
    }
    $script:results += [PSCustomObject]@{
        ID       = $Id
        Service  = $Service
        TestCase = $TestCase
        Status   = $status
        Details  = $Details
    }
}

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  NT548 Lab 01 - Automated Infrastructure Verification" -ForegroundColor Cyan
Write-Host "  Mode: $($Mode.ToUpper()) | Region: $Region" -ForegroundColor Cyan
Write-Host "============================================================`n" -ForegroundColor Cyan

# Load resource IDs from Terraform outputs or CloudFormation stack outputs
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$labDir = Split-Path -Parent $scriptDir

$ids = @{}
if ($Mode -eq "terraform") {
    $tfDir = Join-Path $labDir "terraform"
    Push-Location $tfDir
    try {
        $tfOutJson = terraform output -json
        if ($LASTEXITCODE -ne 0) { throw "Failed to read Terraform outputs. Has 'terraform apply' been run?" }
        $tfOut = $tfOutJson | ConvertFrom-Json
        $ids.VpcId            = $tfOut.vpc_id.value
        $ids.DefaultSgId      = $tfOut.default_security_group_id.value
        $ids.PublicSubnetId   = $tfOut.public_subnet_id.value
        $ids.PrivateSubnetId  = $tfOut.private_subnet_id.value
        $ids.IgwId            = $tfOut.internet_gateway_id.value
        $ids.NatGwId          = $tfOut.nat_gateway_id.value
        $ids.NatPublicIp      = $tfOut.nat_gateway_public_ip.value
        $ids.PublicRtId       = $tfOut.public_route_table_id.value
        $ids.PrivateRtId      = $tfOut.private_route_table_id.value
        $ids.PublicSgId       = $tfOut.public_ec2_sg_id.value
        $ids.PrivateSgId      = $tfOut.private_ec2_sg_id.value
        $ids.PublicInstanceId = $tfOut.public_ec2_instance_id.value
        $ids.PublicIp         = $tfOut.public_ec2_public_ip.value
        $ids.PrivateInstanceId = $tfOut.private_ec2_instance_id.value
        $ids.PrivateIp        = $tfOut.private_ec2_private_ip.value
    } finally {
        Pop-Location
    }
} else {
    $cfnOutJson = aws cloudformation describe-stacks --stack-name $StackName --region $Region --query "Stacks[0].Outputs" --output json
    if ($LASTEXITCODE -ne 0) { throw "Failed to describe CloudFormation stack '$StackName'." }
    $cfnOutputs = @{}
    foreach ($item in ($cfnOutJson | ConvertFrom-Json)) {
        $cfnOutputs[$item.OutputKey] = $item.OutputValue
    }
    $ids.VpcId             = $cfnOutputs["VpcId"]
    $ids.DefaultSgId       = $cfnOutputs["DefaultSecurityGroupId"]
    $ids.PublicSubnetId    = $cfnOutputs["PublicSubnetId"]
    $ids.PrivateSubnetId   = $cfnOutputs["PrivateSubnetId"]
    $ids.IgwId             = $cfnOutputs["InternetGatewayId"]
    $ids.NatGwId           = $cfnOutputs["NatGatewayId"]
    $ids.NatPublicIp       = $cfnOutputs["NatGatewayPublicIp"]
    $ids.PublicRtId        = $cfnOutputs["PublicRouteTableId"]
    $ids.PrivateRtId       = $cfnOutputs["PrivateRouteTableId"]
    $ids.PublicSgId        = $cfnOutputs["PublicEC2SecurityGroupId"]
    $ids.PrivateSgId       = $cfnOutputs["PrivateEC2SecurityGroupId"]
    $ids.PublicInstanceId  = $cfnOutputs["PublicEC2InstanceId"]
    $ids.PublicIp          = $cfnOutputs["PublicEC2PublicIp"]
    $ids.PrivateInstanceId = $cfnOutputs["PrivateEC2InstanceId"]
    $ids.PrivateIp         = $cfnOutputs["PrivateEC2PrivateIp"]
}

# TC01: VPC & Default Security Group
$vpc = (aws ec2 describe-vpcs --vpc-ids $ids.VpcId --region $Region --output json | ConvertFrom-Json).Vpcs[0]
$dnsHostnames = (aws ec2 describe-vpc-attribute --vpc-id $ids.VpcId --attribute enableDnsHostnames --region $Region --output json | ConvertFrom-Json).EnableDnsHostnames.Value
$defaultSg = (aws ec2 describe-security-groups --group-ids $ids.DefaultSgId --region $Region --output json | ConvertFrom-Json).SecurityGroups[0]
$tc01Pass = ($vpc.State -eq "available") -and ($dnsHostnames -eq $true) -and ($defaultSg.VpcId -eq $ids.VpcId)
Add-TestResult -Id "TC01" -Service "VPC" -TestCase "VPC available, DNS hostnames enabled, Default SG exists" -Passed $tc01Pass -Details "VPC=$($ids.VpcId) ($($vpc.CidrBlock)), DefaultSG=$($ids.DefaultSgId)"

# TC02: Public & Private Subnets
$pubSub = (aws ec2 describe-subnets --subnet-ids $ids.PublicSubnetId --region $Region --output json | ConvertFrom-Json).Subnets[0]
$privSub = (aws ec2 describe-subnets --subnet-ids $ids.PrivateSubnetId --region $Region --output json | ConvertFrom-Json).Subnets[0]
$tc02Pass = ($pubSub.VpcId -eq $ids.VpcId) -and ($pubSub.MapPublicIpOnLaunch -eq $true) -and ($privSub.VpcId -eq $ids.VpcId) -and ($privSub.MapPublicIpOnLaunch -eq $false)
Add-TestResult -Id "TC02" -Service "Subnets" -TestCase "Public Subnet auto-assigns Public IP; Private Subnet does not" -Passed $tc02Pass -Details "Public=$($ids.PublicSubnetId) ($($pubSub.CidrBlock)), Private=$($ids.PrivateSubnetId) ($($privSub.CidrBlock))"

# TC03: Internet Gateway
$igw = (aws ec2 describe-internet-gateways --internet-gateway-ids $ids.IgwId --region $Region --output json | ConvertFrom-Json).InternetGateways[0]
$igwAttached = @($igw.Attachments | Where-Object { $_.VpcId -eq $ids.VpcId -and $_.State -eq "available" }).Count -gt 0
Add-TestResult -Id "TC03" -Service "IGW" -TestCase "Internet Gateway attached to VPC" -Passed $igwAttached -Details "IGW=$($ids.IgwId) attached to VPC=$($ids.VpcId)"

# TC04: NAT Gateway
$nat = (aws ec2 describe-nat-gateways --nat-gateway-ids $ids.NatGwId --region $Region --output json | ConvertFrom-Json).NatGateways[0]
$natIp = $nat.NatGatewayAddresses[0].PublicIp
$tc04Pass = ($nat.State -eq "available") -and ($nat.SubnetId -eq $ids.PublicSubnetId) -and (-not [string]::IsNullOrWhiteSpace($natIp))
Add-TestResult -Id "TC04" -Service "NAT GW" -TestCase "NAT Gateway available in Public Subnet with Elastic IP" -Passed $tc04Pass -Details "NAT=$($ids.NatGwId), Subnet=$($nat.SubnetId), EIP=$natIp"

# TC05: Route Tables
$pubRt = (aws ec2 describe-route-tables --route-table-ids $ids.PublicRtId --region $Region --output json | ConvertFrom-Json).RouteTables[0]
$privRt = (aws ec2 describe-route-tables --route-table-ids $ids.PrivateRtId --region $Region --output json | ConvertFrom-Json).RouteTables[0]
$pubHasIgwRoute = @($pubRt.Routes | Where-Object { $_.DestinationCidrBlock -eq "0.0.0.0/0" -and $_.GatewayId -eq $ids.IgwId -and $_.State -eq "active" }).Count -gt 0
$pubAssocOk = @($pubRt.Associations | Where-Object { $_.SubnetId -eq $ids.PublicSubnetId }).Count -gt 0
$privHasNatRoute = @($privRt.Routes | Where-Object { $_.DestinationCidrBlock -eq "0.0.0.0/0" -and $_.NatGatewayId -eq $ids.NatGwId -and $_.State -eq "active" }).Count -gt 0
$privAssocOk = @($privRt.Associations | Where-Object { $_.SubnetId -eq $ids.PrivateSubnetId }).Count -gt 0
$tc05Pass = $pubHasIgwRoute -and $pubAssocOk -and $privHasNatRoute -and $privAssocOk
Add-TestResult -Id "TC05" -Service "RouteTables" -TestCase "Public RT -> IGW (Public Subnet) & Private RT -> NAT GW (Private Subnet)" -Passed $tc05Pass -Details "PublicRT=$($ids.PublicRtId) (0.0.0.0/0->IGW=$pubHasIgwRoute), PrivateRT=$($ids.PrivateRtId) (0.0.0.0/0->NAT=$privHasNatRoute)"

# TC06: Security Groups (Least Privilege)
$pubSg = (aws ec2 describe-security-groups --group-ids $ids.PublicSgId --region $Region --output json | ConvertFrom-Json).SecurityGroups[0]
$privSg = (aws ec2 describe-security-groups --group-ids $ids.PrivateSgId --region $Region --output json | ConvertFrom-Json).SecurityGroups[0]

$pubSshRules = $pubSg.IpPermissions | Where-Object { $_.IpProtocol -eq "tcp" -and $_.FromPort -eq 22 -and $_.ToPort -eq 22 }
$pubCidrs = @($pubSshRules | ForEach-Object { $_.IpRanges } | ForEach-Object { $_.CidrIp })
$pubSgSafe = ($pubCidrs.Count -gt 0) -and ($pubCidrs -notcontains "0.0.0.0/0") -and (($pubCidrs | Where-Object { $_ -like "*/32" }).Count -eq $pubCidrs.Count)

$privSshRules = $privSg.IpPermissions | Where-Object { $_.IpProtocol -eq "tcp" -and $_.FromPort -eq 22 -and $_.ToPort -eq 22 }
$privSrcSgs = @($privSshRules | ForEach-Object { $_.UserIdGroupPairs } | ForEach-Object { $_.GroupId })
$privCidrs = @($privSshRules | ForEach-Object { $_.IpRanges } | ForEach-Object { $_.CidrIp })
$privSgSafe = ($privSrcSgs -contains $ids.PublicSgId) -and ($privCidrs.Count -eq 0)

$tc06Pass = $pubSgSafe -and $privSgSafe
Add-TestResult -Id "TC06" -Service "SecGroups" -TestCase "Public SG allows SSH only from /32 IP; Private SG allows SSH only from Public SG" -Passed $tc06Pass -Details "PublicSG SSH CIDRs=[$($pubCidrs -join ', ')], PrivateSG SSH SourceSG=[$($privSrcSgs -join ', ')]"

# TC07: EC2 Instances & IMDSv2
$pubEc2 = (aws ec2 describe-instances --instance-ids $ids.PublicInstanceId --region $Region --output json | ConvertFrom-Json).Reservations[0].Instances[0]
$privEc2 = (aws ec2 describe-instances --instance-ids $ids.PrivateInstanceId --region $Region --output json | ConvertFrom-Json).Reservations[0].Instances[0]
$pubEc2Ok = ($pubEc2.State.Name -eq "running") -and ($pubEc2.SubnetId -eq $ids.PublicSubnetId) -and (-not [string]::IsNullOrWhiteSpace($pubEc2.PublicIpAddress)) -and ($pubEc2.MetadataOptions.HttpTokens -eq "required")
$privEc2Ok = ($privEc2.State.Name -eq "running") -and ($privEc2.SubnetId -eq $ids.PrivateSubnetId) -and ([string]::IsNullOrWhiteSpace($privEc2.PublicIpAddress)) -and ($privEc2.MetadataOptions.HttpTokens -eq "required")
$tc07Pass = $pubEc2Ok -and $privEc2Ok
Add-TestResult -Id "TC07" -Service "EC2" -TestCase "Public EC2 running with Public IP (IMDSv2); Private EC2 running with NO Public IP (IMDSv2)" -Passed $tc07Pass -Details "Public=$($ids.PublicInstanceId) ($($pubEc2.PublicIpAddress)), Private=$($ids.PrivateInstanceId) (PrivateIP=$($privEc2.PrivateIpAddress), PublicIP=None)"

# TC08: Live SSH & NAT Gateway End-to-End Connectivity (when -KeyPath is provided)
if (-not [string]::IsNullOrWhiteSpace($KeyPath)) {
    if (-not (Test-Path $KeyPath)) {
        Add-TestResult -Id "TC08" -Service "E2E SSH" -TestCase "SSH to Public EC2 & ProxyJump to Private EC2 + NAT Gateway Internet check" -Passed $false -Details "Key file not found: $KeyPath"
    } else {
        Write-Host "`nRunning live SSH end-to-end tests using key '$KeyPath'..." -ForegroundColor Cyan

        # 8a. SSH into Public EC2 and verify outbound Internet
        $ErrorActionPreference = "Continue"
        $pubOut = ssh -i $KeyPath -o StrictHostKeyChecking=no -o BatchMode=yes -o ConnectTimeout=15 "ec2-user@$($ids.PublicIp)" "curl -s --max-time 10 https://checkip.amazonaws.com" 2>&1
        $pubExit = $LASTEXITCODE
        $pubEgressIp = ($pubOut | Select-Object -Last 1).ToString().Trim()
        $tc08aPass = ($pubExit -eq 0) -and ($pubEgressIp -eq $ids.PublicIp)
        Add-TestResult -Id "TC08a" -Service "Public SSH" -TestCase "Direct SSH into Public EC2 and outbound Internet via IGW" -Passed $tc08aPass -Details "Public EC2 egress IP=$pubEgressIp (expected $($ids.PublicIp))"

        # 8b. SSH into Private EC2 via ProxyCommand (Bastion) and verify outbound IP == NAT Gateway EIP
        $proxyCmd = "ssh -i `"$KeyPath`" -o StrictHostKeyChecking=no -o BatchMode=yes -W %h:%p ec2-user@$($ids.PublicIp)"
        $privOut = ssh -i $KeyPath -o StrictHostKeyChecking=no -o BatchMode=yes -o ConnectTimeout=20 -o "ProxyCommand=$proxyCmd" "ec2-user@$($ids.PrivateIp)" "curl -s --max-time 10 https://checkip.amazonaws.com" 2>&1
        $privExit = $LASTEXITCODE
        $privEgressIp = ($privOut | Select-Object -Last 1).ToString().Trim()
        $tc08bPass = ($privExit -eq 0) -and ($privEgressIp -eq $ids.NatPublicIp)
        Add-TestResult -Id "TC08b" -Service "Private+NAT" -TestCase "SSH into Private EC2 via Bastion & outbound Internet matches NAT Gateway EIP" -Passed $tc08bPass -Details "Private EC2 egress IP=$privEgressIp (expected NAT EIP=$($ids.NatPublicIp))"
        $ErrorActionPreference = "Stop"
    }
} else {
    Write-Host "`n[INFO] Skipped TC08 (Live SSH & NAT E2E check). Pass -KeyPath <path-to-key.pem> to run live SSH verification." -ForegroundColor Yellow
}

# Summary Table
Write-Host "`n======================== SUMMARY ========================" -ForegroundColor Cyan
$results | Format-Table -AutoSize ID, Service, Status, TestCase
$failedCount = ($results | Where-Object { $_.Status -eq "FAIL" }).Count
if ($failedCount -gt 0) {
    Write-Host "$failedCount test case(s) FAILED." -ForegroundColor Red
    exit 1
} else {
    Write-Host "ALL $($results.Count) test cases PASSED!" -ForegroundColor Green
    exit 0
}

