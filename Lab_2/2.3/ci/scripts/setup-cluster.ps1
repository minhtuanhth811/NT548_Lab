param(
    [string]$ClusterName = "lab23",
    [string]$RegistryName = "lab23-registry.localhost",
    [int]$RegistryPort = 15000,
    [int]$IngressHostPort = 18081
)

$ErrorActionPreference = "Stop"

$k3dCmd = Get-Command k3d -ErrorAction SilentlyContinue
if ($k3dCmd) {
    $k3d = $k3dCmd.Source
} elseif (Test-Path "$env:USERPROFILE\.local\bin\k3d.exe") {
    $k3d = "$env:USERPROFILE\.local\bin\k3d.exe"
} else {
    throw "k3d not found. Install k3d or place k3d.exe in $env:USERPROFILE\.local\bin\k3d.exe"
}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$runtimeDir = Join-Path (Split-Path -Parent $scriptDir) "runtime"
New-Item -ItemType Directory -Force -Path $runtimeDir | Out-Null

# 1. Create local container registry if missing
$existingRegistry = & $k3d registry list --no-headers 2>$null | Select-String -Pattern "k3d-$RegistryName"
if (-not $existingRegistry) {
    Write-Host "==> Creating k3d local registry k3d-$RegistryName on port $RegistryPort..."
    & $k3d registry create $RegistryName --port "127.0.0.1:$RegistryPort"
} else {
    Write-Host "==> Registry k3d-$RegistryName already exists."
}

# 2. Create k3d Kubernetes cluster if missing
$existingCluster = & $k3d cluster list --no-headers 2>$null | Select-String -Pattern "^$ClusterName\b"
if (-not $existingCluster) {
    Write-Host "==> Creating k3d Kubernetes cluster '$ClusterName' (Ingress on 127.0.0.1:$IngressHostPort)..."
    & $k3d cluster create $ClusterName `
        --agents 0 `
        --api-port "127.0.0.1:16443" `
        --port "127.0.0.1:${IngressHostPort}:80@loadbalancer" `
        --registry-use "k3d-${RegistryName}:${RegistryPort}" `
        --wait
} else {
    Write-Host "==> Cluster '$ClusterName' already exists."
}

# Fix Windows host kubeconfig if k3d wrote host.docker.internal
$hostKubeconfig = Join-Path $env:USERPROFILE ".kube\config"
if (Test-Path $hostKubeconfig) {
    $hostCfgText = Get-Content -Raw -Path $hostKubeconfig
    if ($hostCfgText -match 'https://host\.docker\.internal:') {
        $hostCfgText = $hostCfgText -replace 'https://host\.docker\.internal:', 'https://127.0.0.1:'
        Set-Content -Path $hostKubeconfig -Value $hostCfgText -NoNewline -Encoding UTF8
    }
}

# 3. Export container-internal kubeconfig for Jenkins (points to k3d-lab23-serverlb:6443)
$kubeconfigPath = Join-Path $runtimeDir "kubeconfig"
$rawKubeconfig = (& $k3d kubeconfig get $ClusterName) -join "`n"
$internalKubeconfig = $rawKubeconfig -replace 'https://(0\.0\.0\.0|127\.0\.0\.1|host\.docker\.internal):\d+', "https://k3d-${ClusterName}-serverlb:6443"
[System.IO.File]::WriteAllText($kubeconfigPath, $internalKubeconfig + "`n", [System.Text.UTF8Encoding]::new($false))

Write-Host "==> Cluster ready. Jenkins kubeconfig saved to: $kubeconfigPath"
kubectl get nodes -o wide
