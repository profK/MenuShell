<#
.SYNOPSIS
    Uninstalls MenuShell and restores the default Windows shell for the current user.
.DESCRIPTION
    Removes the HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon\Shell
    registry key. This allows Windows to fall back to the machine-wide default shell,
    which is typically explorer.exe.
#>

$ErrorActionPreference = "Stop"

$registryPath = "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon"
$name = "Shell"

try {
    if (Test-Path $registryPath) {
        $key = Get-ItemProperty -Path $registryPath -Name $name -ErrorAction SilentlyContinue
        if ($null -ne $key) {
            Remove-ItemProperty -Path $registryPath -Name $name -Force
            Write-Host "Successfully removed custom shell configuration for the current user." -ForegroundColor Green
            Write-Host "The system will now use the default shell (explorer.exe)."
            Write-Host "`nPlease log off and log back in to see the changes." -ForegroundColor Yellow
        }
        else {
            Write-Host "No custom shell configuration found for the current user. Nothing to remove." -ForegroundColor Yellow
        }
    }
    else {
        Write-Host "Winlogon key not found for current user. Nothing to remove." -ForegroundColor Yellow
    }
}
catch {
    Write-Error "Failed to remove registry key: $_"
}
