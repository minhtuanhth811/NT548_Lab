param(
    [string]$ClusterName = "lab23",
    [string]$RegistryName = "lab23-registry.localhost"
)

$ErrorActionPreference = "Continue"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ciDir = Split-Path -Parent $scriptDir
$composeFile = Join-Path $ciDir "docker-compose.ci.yml"

Write-Host "==> Stopping Jenkins and SonarQube containers..."
docker compose -f $composeFile down -v

$k3dCmd = Get-Command k3d -ErrorAction SilentlyContinue
$k3d = if ($k3dCmd) { $k3dCmd.Source } else { "$env:USERPROFILE\.local\bin\k3d.exe" }

if (Test-Path $k3d) {
    Write-Host "==> Deleting k3d cluster '$ClusterName'..."
    & $k3d cluster delete $ClusterName
    Write-Host "==> Deleting k3d registry 'k3d-$RegistryName'..."
    & $k3d registry delete "k3d-$RegistryName"
}

Write-Host "==> Cleanup complete."
