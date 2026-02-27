<#
.SYNOPSIS
    Uninstalls MenuShell from Windows Shell Launcher for a specific user/group.
.DESCRIPTION
    Requires Windows Enterprise/Education/IoT with Shell Launcher enabled.
    Removes the configuration for a given identity, restoring them to the default shell.
.PARAMETER Identity
    The User or Group name (e.g., "Domain\User" or "Builtin\Administrators").
    Defaults to the current user if not provided.
.PARAMETER DisableLauncher
    If specified, completely disables Windows Shell Launcher for all users and 
    restores the default system shell.
#>

param(
    [string]$Identity = "$env:USERDOMAIN\$env:USERNAME",
    [switch]$DisableLauncher
)

$ErrorActionPreference = "Stop"

$namespace = 'root\standardcimv2\embedded'
$className = 'WESL_UserSetting'

try {
    if (-not (Get-CimClass -Namespace $namespace -ClassName $className -ErrorAction SilentlyContinue)) {
        Write-Host "Shell Launcher WMI provider not found. It may not be installed." -ForegroundColor Yellow
        exit 0
    }

    # Get SID for the provided identity
    $objUser = New-Object System.Security.Principal.NTAccount($Identity)
    $strSID = $objUser.Translate([System.Security.Principal.SecurityIdentifier]).Value
    
    Write-Host "Removing Shell Launcher configuration for: $Identity (SID: $strSID)"

    # Remove existing configuration for this SID
    $existing = Get-CimInstance -Namespace $namespace -ClassName $className -Filter "Sid = '$strSID'" -ErrorAction SilentlyContinue
    if ($existing) {
        Invoke-CimMethod -Namespace $namespace -ClassName $className -MethodName RemoveCustomShell -Arguments @{ Sid = $strSID } -ErrorAction Stop | Out-Null
        Write-Host "Successfully removed configuration for '$Identity'." -ForegroundColor Green
    }
    else {
        Write-Host "No configuration found for '$Identity'." -ForegroundColor Yellow
    }

    if ($DisableLauncher) {
        Write-Host "Disabling Shell Launcher feature globally..." -ForegroundColor Cyan
        Invoke-CimMethod -Namespace $namespace -ClassName 'WESL_UserSetting' -MethodName SetEnabled -Arguments @{ Enabled = $false } | Out-Null
        Write-Host "Shell Launcher disabled." -ForegroundColor Green
    }
    else {
        # Check if there are any remaining configurations. If not, maybe we should warn or ask?
        # But by default we just leave Windows Shell Launcher Enabled, as it falls back to explorer if no SID matches.
    }

}
catch {
    Write-Error "Failed to remove Shell Launcher configuration: $_"
}
