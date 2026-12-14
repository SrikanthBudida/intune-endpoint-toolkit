function Get-ComplianceData {
    <#
    .SYNOPSIS
        Collects raw compliance facts from the local Windows device.
    .DESCRIPTION
        Data collection is kept separate from evaluation (Test-ComplianceRule) so the
        evaluation logic can be unit-tested on any machine with synthetic facts.
        Every source is wrapped in Invoke-SafeCommand: a missing cmdlet or access
        denied produces $null for that fact instead of a terminating error.
    #>
    [CmdletBinding()]
    param()

    if (-not (Test-IsWindowsPlatform)) {
        throw 'Get-ComplianceData collects data from Windows only. Pass -Facts to evaluate synthetic data.'
    }

    $os = Invoke-SafeCommand -Description 'OS info' -ScriptBlock { Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop }

    $bitlocker = Invoke-SafeCommand -Description 'BitLocker' -ScriptBlock {
        $v = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop
        [string]$v.ProtectionStatus -eq 'On'
    }

    $secureBoot = Invoke-SafeCommand -Description 'Secure Boot' -ScriptBlock { [bool](Confirm-SecureBootUEFI -ErrorAction Stop) } -Default $false

    $tpm = Invoke-SafeCommand -Description 'TPM' -ScriptBlock {
        $t = Get-Tpm -ErrorAction Stop
        [bool]($t.TpmPresent -and $t.TpmReady)
    }

    $firewall = Invoke-SafeCommand -Description 'Firewall' -ScriptBlock {
        $profiles = Get-NetFirewallProfile -ErrorAction Stop
        -not ($profiles | Where-Object { -not $_.Enabled })
    }

    $defender = Invoke-SafeCommand -Description 'Defender' -ScriptBlock { Get-MpComputerStatus -ErrorAction Stop }

    $lastUpdate = Invoke-SafeCommand -Description 'Last hotfix' -ScriptBlock {
        (Get-HotFix -ErrorAction Stop | Where-Object InstalledOn | Sort-Object InstalledOn -Descending | Select-Object -First 1).InstalledOn
    }

    $pendingReboot = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
                     (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')

    [pscustomobject]@{
        ComputerName             = $env:COMPUTERNAME
        OSCaption                = if ($os) { $os.Caption } else { $null }
        OSBuild                  = if ($os) { [int]$os.BuildNumber } else { $null }
        BitLockerOn              = $bitlocker
        SecureBootOn             = $secureBoot
        TpmReady                 = $tpm
        FirewallAllProfilesOn    = $firewall
        DefenderRealtimeOn       = if ($defender) { [bool]$defender.RealTimeProtectionEnabled } else { $null }
        DefenderSignatureAgeDays = if ($defender) { [int]$defender.AntivirusSignatureAge } else { $null }
        DaysSinceLastUpdate      = if ($lastUpdate) { [int]((Get-Date) - [datetime]$lastUpdate).TotalDays } else { $null }
        PendingReboot            = [bool]$pendingReboot
        CollectedAt              = (Get-Date).ToString('s')
    }
}
