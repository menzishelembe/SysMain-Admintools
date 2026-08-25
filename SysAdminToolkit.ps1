#Requires -RunAsAdministrator
<#
.SYNOPSIS
    System Maintenance & Administration Toolkit (PowerShell edition)
    VIKZTECH IT Solutions

.DESCRIPTION
    Menu-driven admin toolkit. Designed to be run locally OR through an
    authenticated remote session (SSH / PowerShell Remoting) - see the
    companion "Remote Access Setup" guide for how to reach it from home.
#>

$ErrorActionPreference = 'Continue'
$LogDir  = Join-Path $PSScriptRoot 'Logs'
if (-not (Test-Path $LogDir)) { New-Item -ItemType Directory -Path $LogDir | Out-Null }
$LogFile = Join-Path $LogDir ("SysAdminToolkit_{0}.log" -f (Get-Date -Format 'yyyyMMdd'))

function Write-Log {
    param([string]$Message)
    $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
    Add-Content -Path $LogFile -Value $line
}

function Pause-Continue {
    Write-Host ""
    Read-Host "Press Enter to return to the menu" | Out-Null
}

Write-Log "Toolkit started by $env:USERNAME on $env:COMPUTERNAME"

function Show-Menu {
    Clear-Host
    Write-Host "============================================================"
    Write-Host "      SYSTEM MAINTENANCE & ADMINISTRATION TOOLKIT (PS)"
    Write-Host "============================================================"
    Write-Host " User: $env:USERNAME   Computer: $env:COMPUTERNAME"
    Write-Host "============================================================"
    Write-Host " SYSTEM INFO & HEALTH"
    Write-Host "  1. System Information Summary"
    Write-Host "  2. Check Disk Health (CHKDSK, read-only)"
    Write-Host "  3. Run SFC Scan"
    Write-Host "  4. Run DISM Repair"
    Write-Host "  5. View Recent Error Event Logs (24h)"
    Write-Host ""
    Write-Host " CLEANUP & PERFORMANCE"
    Write-Host "  6. Clear Temp Files"
    Write-Host "  7. Disk Cleanup (built-in utility)"
    Write-Host "  8. Flush DNS Cache"
    Write-Host "  9. Restart Windows Explorer"
    Write-Host ""
    Write-Host " NETWORK"
    Write-Host " 10. Network Diagnostics"
    Write-Host " 11. Reset Network Stack (Winsock + TCP/IP)"
    Write-Host " 12. Release/Renew IP Address"
    Write-Host ""
    Write-Host " SERVICES & PROCESSES"
    Write-Host " 13. Restart Print Spooler"
    Write-Host " 14. List Running Services"
    Write-Host " 15. Restart a Specific Service"
    Write-Host " 16. Top Processes by Memory Usage"
    Write-Host ""
    Write-Host " USERS & ACCOUNTS"
    Write-Host " 17. List Local User Accounts"
    Write-Host " 18. List Local Administrators Group Members"
    Write-Host " 19. Reset Local User Password"
    Write-Host ""
    Write-Host " UPDATES & SOFTWARE"
    Write-Host " 20. Check Windows Update Status"
    Write-Host " 21. List Installed Programs"
    Write-Host ""
    Write-Host " LOG"
    Write-Host " 22. View Toolkit Log File"
    Write-Host ""
    Write-Host "  0. Exit"
    Write-Host "============================================================"
}

function Invoke-Choice {
    param([string]$Choice)

    switch ($Choice) {
        '1' {
            Write-Log "System Information Summary"
            Get-ComputerInfo | Select-Object CsName, OsName, OsVersion, CsManufacturer, CsModel, OsTotalVisibleMemorySize, OsFreePhysicalMemory | Format-List
            Write-Host "---- Disk Volumes ----"
            Get-Volume | Format-Table DriveLetter, FileSystemLabel, SizeRemaining, Size -AutoSize
        }
        '2' {
            Write-Log "Ran CHKDSK (read-only)"
            chkdsk C:
        }
        '3' {
            Write-Log "Ran SFC /scannow"
            sfc /scannow
        }
        '4' {
            Write-Log "Ran DISM RestoreHealth"
            DISM /Online /Cleanup-Image /RestoreHealth
        }
        '5' {
            Write-Log "Viewed recent Error event logs"
            Get-WinEvent -FilterHashtable @{LogName='System'; Level=2; StartTime=(Get-Date).AddDays(-1)} -ErrorAction SilentlyContinue |
                Select-Object TimeCreated, Id, ProviderName, Message | Format-Table -Wrap -AutoSize
        }
        '6' {
            Write-Log "Cleared temp files"
            Remove-Item "$env:TEMP\*" -Recurse -Force -ErrorAction SilentlyContinue
            Remove-Item "C:\Windows\Temp\*" -Recurse -Force -ErrorAction SilentlyContinue
            Write-Host "Temp files cleared (locked files were skipped)."
        }
        '7' {
            Write-Log "Launched Disk Cleanup"
            Start-Process cleanmgr -ArgumentList '/d C:'
        }
        '8' {
            Write-Log "Flushed DNS cache"
            Clear-DnsClientCache
            Write-Host "DNS cache flushed."
        }
        '9' {
            Write-Log "Restarted Windows Explorer"
            Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
            Start-Process explorer.exe
        }
        '10' {
            Write-Log "Ran network diagnostics"
            Get-NetIPConfiguration | Format-List
            $gw = (Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Select-Object -First 1).NextHop
            if ($gw) {
                Write-Host "---- Pinging Gateway ($gw) ----"
                Test-Connection -ComputerName $gw -Count 4
            }
            Write-Host "---- Pinging Public DNS (8.8.8.8) ----"
            Test-Connection -ComputerName 8.8.8.8 -Count 4
        }
        '11' {
            Write-Log "Reset network stack"
            netsh winsock reset
            netsh int ip reset
            Write-Host "Reset complete. Please restart the computer."
        }
        '12' {
            Write-Log "Released/renewed IP address"
            ipconfig /release
            ipconfig /renew
        }
        '13' {
            Write-Log "Restarted Print Spooler"
            Restart-Service -Name Spooler -Force
        }
        '14' {
            Write-Log "Listed running services"
            Get-Service | Where-Object { $_.Status -eq 'Running' } | Format-Table Name, DisplayName -AutoSize
        }
        '15' {
            $svc = Read-Host "Enter the exact service name to restart"
            Write-Log "Restarted service: $svc"
            Restart-Service -Name $svc -Force
        }
        '16' {
            Write-Log "Listed top processes by memory"
            Get-Process | Sort-Object WS -Descending | Select-Object -First 10 Name, Id, @{N='MemMB';E={[math]::Round($_.WS/1MB,1)}} | Format-Table -AutoSize
        }
        '17' {
            Write-Log "Listed local user accounts"
            Get-LocalUser | Format-Table Name, Enabled, LastLogon -AutoSize
        }
        '18' {
            Write-Log "Listed local administrators group"
            Get-LocalGroupMember -Group "Administrators" | Format-Table Name, ObjectClass -AutoSize
        }
        '19' {
            $uname = Read-Host "Enter the local username to reset"
            $newpass = Read-Host "Enter the new password" -AsSecureString
            Write-Log "Reset password for local user: $uname"
            Set-LocalUser -Name $uname -Password $newpass
            Write-Host "Password updated for $uname."
        }
        '20' {
            Write-Log "Checked Windows Update status"
            Get-Service wuauserv | Format-Table Name, Status, StartType -AutoSize
            try {
                $updates = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher().Search("IsInstalled=0").Updates
                $updates | Select-Object Title
            } catch { Write-Host "Could not query pending updates: $_" }
        }
        '21' {
            Write-Log "Listed installed programs"
            Get-ItemProperty 'HKLM:\Software\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
                              'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*' |
                Where-Object { $_.DisplayName } |
                Select-Object DisplayName, DisplayVersion | Sort-Object DisplayName | Format-Table -AutoSize
        }
        '22' {
            Get-Content $LogFile
        }
        default {
            Write-Host "Invalid option, try again."
        }
    }
}

do {
    Show-Menu
    $choice = Read-Host "Select an option"
    if ($choice -ne '0') {
        Invoke-Choice -Choice $choice
        Pause-Continue
    }
} while ($choice -ne '0')

Write-Log "Toolkit closed by $env:USERNAME"
Write-Host "Exiting System Maintenance & Administration Toolkit. Goodbye, $env:USERNAME."
