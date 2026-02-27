<#
.SYNOPSIS
    Installs MenuShell as the default shell for the current user via the Registry.
.DESCRIPTION
    Modifies the HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon\Shell
    registry key to point to MenuShell.ps1. This will only affect the current user.
#>

$ErrorActionPreference = "Stop"

$scriptDir = $PSScriptRoot
$menuShellPath = Join-Path -Path $scriptDir -ChildPath "MenuShell.ps1"

if (-not (Test-Path $menuShellPath)) {
    Write-Error "MenuShell.ps1 not found in $scriptDir. Cannot install."
    exit 1
}

$registryPath = "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon"
$name = "Shell"

# The command to launch PowerShell hidden, executing the MenuShell script
$shellCommand = "$PSHOME\powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$menuShellPath`""

try {
    if (-not (Test-Path $registryPath)) {
        New-Item -Path "HKCU:\Software\Microsoft\Windows NT\CurrentVersion" -Name "Winlogon" -Force | Out-Null
    }
    
    Set-ItemProperty -Path $registryPath -Name $name -Value $shellCommand -Force
    Write-Host "Successfully configured MenuShell as the default shell for the current user." -ForegroundColor Green
    Write-Host "Registry Key: $registryPath\$name"
    Write-Host "Value: $shellCommand"
    Write-Host "`nPlease log off and log back in to see the changes." -ForegroundColor Yellow
}
catch {
    Write-Error "Failed to set registry key: $_"
}
