<#
.SYNOPSIS
    Intune Remediations - detection only (report): device has a pending reboot or long uptime.
.NOTES
    Use as a detection-only script to build a report in Intune of devices that need a restart.
#>
$MaxUptimeDays = 14
$reasons = @()
if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { $reasons += 'CBS' }
if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { $reasons += 'WindowsUpdate' }
$pfro = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
if ($pfro) { $reasons += 'PendingFileRename' }

$os = Get-CimInstance Win32_OperatingSystem
$uptime = [int]((Get-Date) - $os.LastBootUpTime).TotalDays
if ($uptime -gt $MaxUptimeDays) { $reasons += "Uptime ${uptime}d" }

if ($reasons) {
    Write-Output ("RebootNeeded: " + ($reasons -join ', '))
    exit 1
}
Write-Output "OK: no pending reboot, uptime ${uptime}d"
exit 0
