function Get-WindowsUpdateStatus {
    <#
    .SYNOPSIS
        Reports Windows Update health: pending updates, last install, reboot state, service status.
    .DESCRIPTION
        Uses the Windows Update Agent COM API to search for applicable updates that are
        not yet installed. Searching can take a minute; use -SkipSearch for a fast check.
    .EXAMPLE
        Get-WindowsUpdateStatus -SkipSearch
    #>
    [CmdletBinding()]
    param([switch] $SkipSearch)

    if (-not (Test-IsWindowsPlatform)) { throw 'Get-WindowsUpdateStatus requires Windows.' }

    $pending = $null
    $pendingTitles = @()
    $security = $null
    if (-not $SkipSearch) {
        $search = Invoke-SafeCommand -Description 'Windows Update search' -ScriptBlock {
            $session = New-Object -ComObject Microsoft.Update.Session
            $session.CreateUpdateSearcher().Search("IsInstalled=0 and IsHidden=0 and Type='Software'")
        }
        if ($search) {
            $updates = @($search.Updates | ForEach-Object { $_ })
            $pending = $updates.Count
            $pendingTitles = @($updates | Select-Object -First 15 | ForEach-Object Title)
            $security = @($updates | Where-Object { $_.MsrcSeverity }).Count
        }
    }

    $last = Invoke-SafeCommand -Description 'Get-HotFix' -ScriptBlock {
        Get-HotFix -ErrorAction Stop | Where-Object InstalledOn | Sort-Object InstalledOn -Descending | Select-Object -First 1
    }

    $wu = Invoke-SafeCommand -Description 'wuauserv' -ScriptBlock { Get-Service -Name wuauserv -ErrorAction Stop }

    $reboot = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
              (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')

    # Windows Update for Business / Intune update ring indicators
    $wufb = Invoke-SafeCommand -Description 'WUfB policy' -ScriptBlock {
        Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Update' -ErrorAction Stop
    }

    $daysSince = if ($last) { [int]((Get-Date) - [datetime]$last.InstalledOn).TotalDays } else { $null }
    [pscustomobject]@{
        ComputerName           = $env:COMPUTERNAME
        PendingUpdates         = $pending
        PendingSecurityUpdates = $security
        PendingUpdateTitles    = $pendingTitles
        LastHotfix             = if ($last) { $last.HotFixID } else { $null }
        LastInstalledOn        = if ($last) { ([datetime]$last.InstalledOn).ToString('yyyy-MM-dd') } else { $null }
        DaysSinceLastUpdate    = $daysSince
        RebootRequired         = [bool]$reboot
        WindowsUpdateService   = if ($wu) { [string]$wu.Status } else { 'Unknown' }
        ManagedByPolicy        = [bool]$wufb
        Status                 = if ($reboot) { 'RebootRequired' } elseif ($pending -gt 0) { 'UpdatesPending' } elseif ($null -ne $daysSince -and $daysSince -gt 35) { 'Stale' } else { 'Current' }
    }
}
