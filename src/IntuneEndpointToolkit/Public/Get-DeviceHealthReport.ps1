function Get-DeviceHealthReport {
    <#
    .SYNOPSIS
        One object describing the device: hardware, compliance, BitLocker, updates, disk and a 0-100 health score.
    .EXAMPLE
        Get-DeviceHealthReport | Export-EndpointReport -Path .\report.html
    .EXAMPLE
        Get-DeviceHealthReport -IncludeApplications | ConvertTo-Json -Depth 5 | Out-File health.json
    #>
    [CmdletBinding()]
    param(
        [string] $BaselinePath,
        [switch] $IncludeApplications,
        [switch] $SkipUpdateSearch
    )

    if (-not (Test-IsWindowsPlatform)) { throw 'Get-DeviceHealthReport requires Windows.' }
    Write-ToolkitLog 'Building device health report'

    $cs = Invoke-SafeCommand -Description 'Win32_ComputerSystem' -ScriptBlock { Get-CimInstance Win32_ComputerSystem -ErrorAction Stop }
    $os = Invoke-SafeCommand -Description 'Win32_OperatingSystem' -ScriptBlock { Get-CimInstance Win32_OperatingSystem -ErrorAction Stop }
    $bios = Invoke-SafeCommand -Description 'Win32_BIOS' -ScriptBlock { Get-CimInstance Win32_BIOS -ErrorAction Stop }
    $disk = Invoke-SafeCommand -Description 'System drive' -ScriptBlock {
        Get-CimInstance Win32_LogicalDisk -Filter ("DeviceID='{0}'" -f $env:SystemDrive) -ErrorAction Stop
    }

    $compliance = Get-DeviceComplianceStatus -BaselinePath $BaselinePath -Summary
    $updates = Get-WindowsUpdateStatus -SkipSearch:$SkipUpdateSearch
    $bitlocker = @(Get-BitLockerReport)

    $freePct = if ($disk -and $disk.Size) { [Math]::Round(100 * $disk.FreeSpace / $disk.Size, 1) } else { $null }
    $score = $compliance.HealthScore
    if ($null -ne $freePct -and $freePct -lt 10) { $score = [Math]::Max(0, $score - 10) }
    if ($updates.PendingSecurityUpdates -gt 0) { $score = [Math]::Max(0, $score - 5) }

    $report = [ordered]@{
        ComputerName   = $env:COMPUTERNAME
        GeneratedAt    = (Get-Date).ToString('s')
        Manufacturer   = if ($cs) { $cs.Manufacturer } else { $null }
        Model          = if ($cs) { $cs.Model } else { $null }
        SerialNumber   = if ($bios) { $bios.SerialNumber } else { $null }
        OS             = if ($os) { '{0} ({1})' -f $os.Caption, $os.BuildNumber } else { $null }
        UptimeDays     = if ($os) { [Math]::Round(((Get-Date) - $os.LastBootUpTime).TotalDays, 1) } else { $null }
        MemoryGB       = if ($cs) { [Math]::Round($cs.TotalPhysicalMemory / 1GB, 1) } else { $null }
        SystemDriveFreePercent = $freePct
        HealthScore    = [int]$score
        Rating         = if ($score -ge 90) { 'Healthy' } elseif ($score -ge 70) { 'Needs attention' } else { 'At risk' }
        Compliant      = $compliance.Compliant
        FailedRules    = $compliance.FailedRules
        Compliance     = $compliance.Results
        BitLocker      = $bitlocker
        WindowsUpdate  = $updates
    }
    if ($IncludeApplications) { $report.Applications = @(Get-InstalledApplication) }

    Write-ToolkitLog ("Health report complete: score {0}, compliant {1}" -f $score, $compliance.Compliant)
    [pscustomobject]$report
}
