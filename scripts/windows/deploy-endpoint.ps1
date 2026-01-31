# Tailscale Windows Endpoint Deployment
# Run this script as Administrator

$ErrorActionPreference = "Stop"

Write-Host "Tailscale Windows Endpoint Deployment" -ForegroundColor Blue
Write-Host "======================================" -ForegroundColor Blue
Write-Host ""

# Check if running as Administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Error: This script must be run as Administrator" -ForegroundColor Red
    Write-Host "Right-click PowerShell and select 'Run as Administrator'" -ForegroundColor Yellow
    exit 1
}

# Check if Tailscale is already installed
$tailscalePath = "C:\Program Files\Tailscale\tailscale.exe"
if (Test-Path $tailscalePath) {
    Write-Host "✓ Tailscale is already installed" -ForegroundColor Green
    & $tailscalePath version
} else {
    Write-Host "Installing Tailscale..." -ForegroundColor Yellow

    # Check if winget is available
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        winget install tailscale.tailscale
    } else {
        Write-Host "Winget not found. Please download and install Tailscale from:" -ForegroundColor Yellow
        Write-Host "https://tailscale.com/download/windows" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "After installation, run this script again." -ForegroundColor Yellow
        exit 1
    }

    Write-Host "✓ Tailscale installed" -ForegroundColor Green
}

Write-Host ""
Write-Host "Starting Tailscale..." -ForegroundColor Yellow

# Check if already connected
try {
    & $tailscalePath status | Out-Null
    $isRunning = $true
} catch {
    $isRunning = $false
}

if ($isRunning) {
    Write-Host "Tailscale is already running" -ForegroundColor Yellow
    & $tailscalePath status
    Write-Host ""
    $reconfigure = Read-Host "Do you want to reconfigure? (y/N)"
    if ($reconfigure -ne "y" -and $reconfigure -ne "Y") {
        Write-Host "Exiting without changes"
        exit 0
    }
    & $tailscalePath down
}

Write-Host ""
Write-Host "Authentication Required" -ForegroundColor Blue
Write-Host "You need an auth key from: https://login.tailscale.com/admin/settings/keys" -ForegroundColor Cyan
Write-Host "Make sure the auth key has the 'tag:endpoint' tag pre-authorized."
Write-Host ""
$authKey = Read-Host "Enter your Tailscale auth key (or press Enter to use web auth)"

if ([string]::IsNullOrWhiteSpace($authKey)) {
    # Use web authentication
    & $tailscalePath up --accept-routes --accept-dns --ssh
} else {
    # Use auth key
    & $tailscalePath up --authkey="$authKey" --accept-routes --accept-dns --ssh
}

Write-Host ""
Write-Host "✓ Tailscale configured successfully!" -ForegroundColor Green
Write-Host ""
Write-Host "Configuration:"
Write-Host "  - Accept routes: Yes (can access other networks)"
Write-Host "  - Accept DNS: Yes (use Tailscale DNS)"
Write-Host "  - SSH: Enabled (Tailscale SSH access)"
Write-Host "  - Tags: Should be tagged as 'tag:endpoint' via auth key or admin console"
Write-Host ""
Write-Host "Status:"
& $tailscalePath status
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Blue
Write-Host "1. Verify your device appears in the admin console"
Write-Host "2. Apply 'tag:endpoint' tag if not already applied"
Write-Host "3. Test connectivity to other devices"
