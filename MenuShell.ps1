<#
.SYNOPSIS
    A custom shell menu that allows selecting and launching other shells.
.DESCRIPTION
    Reads a shells.ini file from the same directory and presents a list of available
    shells. Once a shell is selected, it launches it and waits for it to exit. When
    it exits, the menu is presented again. This ensures the user is not left without
    a shell.
#>

$ErrorActionPreference = "Stop"

$logFile = "$env:USERPROFILE\MenuShell_Debug.log"

function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss.fff"
    "$timestamp - $Message" | Out-File -FilePath $logFile -Append -Encoding UTF8
}

Write-Log "----------------------------------------"
Write-Log "MenuShell starting. User: $env:USERNAME, Domain: $env:USERDOMAIN"

try {
    Write-Log "Loading WinForms assemblies."
    # Load WinForms assemblies
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    Write-Log "Hiding console window."
    # Hide the console window immediately
    $code = '[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow); [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();'
    $winApi = Add-Type -MemberDefinition $code -Name "Win32ShowWindow" -Namespace "Win32" -PassThru
    $winApi::ShowWindow($winApi::GetConsoleWindow(), 0) # 0 = SW_HIDE

    $scriptDir = $PSScriptRoot
    $iniPath = Join-Path -Path $scriptDir -ChildPath "shells.ini"
    Write-Log "Script directory: $scriptDir"
    Write-Log "INI path: $iniPath"

    function Read-IniFile {
        param([string]$Path)
        $ini = @{}
        if (-not (Test-Path $Path)) {
            Write-Log "INI file not found at path: $Path"
            return $ini
        }
        
        $content = Get-Content -Path $Path
        $currentSection = "Default"
        foreach ($line in $content) {
            $line = $line.Trim()
            if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith(";")) { continue }
            
            if ($line -match "^\[(.*)\]$") {
                $currentSection = $matches[1]
                if (-not $ini.ContainsKey($currentSection)) {
                    $ini[$currentSection] = @{}
                }
            }
            elseif ($line -match "^([^=]+)=(.*)$") {
                $key = $matches[1].Trim()
                $value = $matches[2].Trim()
                if (-not $ini.ContainsKey($currentSection)) {
                    $ini[$currentSection] = @{}
                }
                $ini[$currentSection][$key] = $value
            }
        }
        return $ini
    }

    function Show-GuiMenu {
        param([hashtable]$Shells)
        
        $script:selectedChoice = $null

        # Create Form
        $form = New-Object System.Windows.Forms.Form
        $form.Text = "Windows Menu Shell"
        $form.Size = New-Object System.Drawing.Size(400, 500)
        $form.StartPosition = "CenterScreen"
        $form.BackColor = [System.Drawing.Color]::FromArgb(30, 30, 30)
        $form.ForeColor = [System.Drawing.Color]::White
        $form.FormBorderStyle = "FixedDialog"
        $form.MaximizeBox = $false
        $form.MinimizeBox = $false
        $form.TopMost = $true

        # Header
        $label = New-Object System.Windows.Forms.Label
        $label.Text = "Select a Shell"
        $label.Font = New-Object System.Drawing.Font("Segoe UI", 18, [System.Drawing.FontStyle]::Bold)
        $label.Size = New-Object System.Drawing.Size(380, 50)
        $label.Location = New-Object System.Drawing.Point(10, 20)
        $label.TextAlign = "MiddleCenter"
        $form.Controls.Add($label)

        $currentY = 100
        $shellNames = $Shells.Keys | Sort-Object
        
        foreach ($name in $shellNames) {
            $btn = New-Object System.Windows.Forms.Button
            $btn.Text = $name
            $btn.Size = New-Object System.Drawing.Size(300, 45)
            $btn.Location = New-Object System.Drawing.Point(50, $currentY)
            $btn.Font = New-Object System.Drawing.Font("Segoe UI", 12)
            $btn.FlatStyle = "Flat"
            $btn.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 50)
            $btn.FlatAppearance.BorderSize = 1
            $btn.FlatAppearance.BorderColor = [System.Drawing.Color]::Cyan
            
            $path = $Shells[$name]
            $btn.Tag = $path
            $btn.Add_Click({
                    $script:selectedChoice = @{ Name = $this.Text; Path = $this.Tag }
                    $form.Close()
                })
            
            $form.Controls.Add($btn)
            $currentY += 55
        }

        # Spacer before Logoff
        $currentY += 20

        # Logoff Button
        $logoffBtn = New-Object System.Windows.Forms.Button
        $logoffBtn.Text = "Logoff Windows"
        $logoffBtn.Size = New-Object System.Drawing.Size(300, 45)
        $logoffBtn.Location = New-Object System.Drawing.Point(50, $currentY)
        $logoffBtn.Font = New-Object System.Drawing.Font("Segoe UI", 12, [System.Drawing.FontStyle]::Bold)
        $logoffBtn.FlatStyle = "Flat"
        $logoffBtn.BackColor = [System.Drawing.Color]::FromArgb(80, 20, 20)
        $logoffBtn.FlatAppearance.BorderSize = 1
        $logoffBtn.FlatAppearance.BorderColor = [System.Drawing.Color]::Red
        
        $logoffBtn.Add_Click({
                $script:selectedChoice = "logoff"
                $form.Close()
            })
        $form.Controls.Add($logoffBtn)

        # Adjust form size based on content
        $form.Height = $currentY + 100

        Write-Log "Displaying GUI dialog now."
        [void]$form.ShowDialog()
        Write-Log "GUI dialog closed."
        return $script:selectedChoice
    }

    Write-Log "Entering main loop."
    # Main Loop
    while ($true) {
        try {
            Write-Log "Reading INI file."
            $iniData = Read-IniFile -Path $iniPath
            $availableShells = @{}
            if ($iniData.ContainsKey("Shells")) {
                $availableShells = $iniData["Shells"]
                Write-Log "Found $( $availableShells.Count ) shells in INI."
            }
            else {
                Write-Log "No 'Shells' section found in INI."
            }
            
            Write-Log "Showing GUI Menu."
            $choice = Show-GuiMenu -Shells $availableShells
            
            if ($null -eq $choice) {
                Write-Log "User closed form without selection. Repeating loop."
                # User closed the form without selecting anything, repeat
                continue
            }
            
            if ($choice -eq "logoff") {
                Write-Log "User selected logoff. Calling logoff.exe."
                logoff.exe
                break
            }
            
            $shellPath = $choice.Path
            $shellName = $choice.Name
            Write-Log "User selected shell: '$shellName' ($shellPath)"
            
            # Check if the shell path exists or is in PATH
            $command = Get-Command $shellPath -ErrorAction SilentlyContinue
            
            if ($null -ne $command) {
                Write-Log "Resolved command to: $($command.Source)"
                # Start process and wait for it to exit
                # We don't need -Wait here if we want the menu to stay responsive, 
                # BUT for a Shell Launcher, we usually want to block until the app closes.
                Write-Log "Starting process and waiting..."
                $proc = Start-Process -FilePath $command.Source -Wait -PassThru
                Write-Log "Process exited with code: $($proc.ExitCode)"
            }
            else {
                Write-Log "Error: Command '$shellPath' not found."
                [System.Windows.Forms.MessageBox]::Show("Error: The path '$shellPath' for '$shellName' does not exist.", "Menu Shell Error", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error)
            }
        }
        catch {
            Write-Log "Error in main loop: $_"
            [System.Windows.Forms.MessageBox]::Show("An unexpected error occurred: $_", "Menu Shell Critical Error", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error)
            "An unexpected error occurred: $_" | Out-File -FilePath "$env:TEMP\MenuShell_Error.log" -Append
            Start-Sleep -Seconds 5
        }
    }
}
catch {
    Write-Log "FATAL ERROR during initialization: $_"
    [System.Windows.Forms.MessageBox]::Show("Fatal error during initialization: $_", "Menu Shell Fatal Error", [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error)
    Start-Sleep -Seconds 5
}
Write-Log "MenuShell exiting."
