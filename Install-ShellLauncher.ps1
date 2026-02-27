<#
.SYNOPSIS
    Installs MenuShell via Windows Shell Launcher (V1/V2).
.DESCRIPTION
    Requires Windows Enterprise/Education/IoT with the Shell Launcher feature enabled.
    Configures a specific User or Group to use MenuShell.ps1 instead of explorer.exe.
.PARAMETER Identity
    The User or Group name (e.g., "Domain\User" or "Builtin\Administrators").
    Defaults to the current user if not provided.
#>

param(
    [string]$Identity = "$env:USERDOMAIN\$env:USERNAME"
)

$ErrorActionPreference = "Stop"

# Verify script path
$scriptDir = $PSScriptRoot
$menuShellPath = Join-Path -Path $scriptDir -ChildPath "MenuShell.ps1"

if (-not (Test-Path $menuShellPath)) {
    Write-Error "MenuShell.ps1 not found in $scriptDir. Cannot install."
    exit 1
}

# WMI Configuration
$namespace = 'root\standardcimv2\embedded'
$className = 'WESL_UserSetting'

# Run PowerShell, bypass execution policy, launch MenuShell.ps1 max window
$shellCommand = "$PSHOME\powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$menuShellPath`""

# Default Return Code Action (0 = Restart Shell, 1 = Restart System, 2 = Shutdown, 3 = Do Nothing)
$defaultAction = 0

try {
    # Check if Shell Launcher WMI provider exists
    if (-not (Get-CimClass -Namespace $namespace -ClassName $className -ErrorAction SilentlyContinue)) {
        Write-Warning "Shell Launcher WMI provider ($namespace : $className) not found."
        Write-Warning "Please ensure the Shell Launcher feature is enabled on this system."
        Write-Warning "To enable, run: Enable-WindowsOptionalFeature -Online -FeatureName Client-EmbeddedShellLauncher"
        exit 1
    }

    # Get SID for the provided identity
    $objUser = New-Object System.Security.Principal.NTAccount($Identity)
    $strSID = $objUser.Translate([System.Security.Principal.SecurityIdentifier]).Value
    
    Write-Host "Configuring Shell Launcher for: $Identity (SID: $strSID)"

    # Remove existing configuration for this SID if it exists
    $existing = Get-CimInstance -Namespace $namespace -ClassName $className -Filter "Sid = '$strSID'" -ErrorAction SilentlyContinue
    if ($existing) {
        Remove-CimInstance -InputObject $existing
    }

    # Create new Shell Launcher configuration
    Invoke-CimMethod -Namespace $namespace -ClassName $className -MethodName SetCustomShell -Arguments @{
        Sid                     = $strSID
        Shell                   = $shellCommand
        CustomReturnCodesAction = $null
        CustomReturnCodes       = $null
        DefaultAction           = [int]$defaultAction
    } -ErrorAction Stop | Out-Null

    # Enable Shell Launcher (if not already enabled)
    Get-CimClass -Namespace $namespace -ClassName 'WESL_UserSetting' | Out-Null
    Invoke-CimMethod -Namespace $namespace -ClassName 'WESL_UserSetting' -MethodName SetEnabled -Arguments @{ Enabled = $true } | Out-Null

    Write-Host "Successfully configured Shell Launcher for '$Identity'." -ForegroundColor Green
    Write-Host "Shell: $shellCommand"
    Write-Host "Note: System restart or relogon may be required depending on if Shell Launcher was just enabled." -ForegroundColor Yellow

}
catch {
    Write-Error "Failed to configure Shell Launcher: $_"
}
