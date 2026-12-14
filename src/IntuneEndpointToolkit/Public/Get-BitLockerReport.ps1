function Get-BitLockerReport {
    <#
    .SYNOPSIS
        Reports BitLocker status for every volume - without exposing recovery keys.
    .DESCRIPTION
        Returns protection status, encryption method and percentage, and which key
        protector *types* exist (TPM, RecoveryPassword, ...). Recovery password values
        are never read or output. Flags volumes that have no RecoveryPassword protector,
        because those cannot be escrowed to Entra ID / Intune.
    .EXAMPLE
        Get-BitLockerReport | Where-Object NeedsAttention
    #>
    [CmdletBinding()]
    param()

    if (-not (Test-IsWindowsPlatform)) { throw 'Get-BitLockerReport requires Windows.' }
    if (-not (Test-IsAdministrator)) { Write-Warning 'BitLocker data requires an elevated session; results may be incomplete.' }

    $volumes = Invoke-SafeCommand -Description 'Get-BitLockerVolume' -Default @() -ScriptBlock { Get-BitLockerVolume -ErrorAction Stop }

    foreach ($v in $volumes) {
        $protectorTypes = @($v.KeyProtector | ForEach-Object { [string]$_.KeyProtectorType } | Sort-Object -Unique)
        $hasRecovery = $protectorTypes -contains 'RecoveryPassword'
        $isOn = [string]$v.ProtectionStatus -eq 'On'
        $issues = @()
        if (-not $isOn) { $issues += 'Protection off' }
        if ([string]$v.VolumeStatus -notin 'FullyEncrypted', 'UsedSpaceOnlyEncrypted') { $issues += "Volume status: $($v.VolumeStatus)" }
        if ($isOn -and -not $hasRecovery) { $issues += 'No recovery password protector (cannot escrow)' }

        [pscustomobject]@{
            ComputerName         = $env:COMPUTERNAME
            MountPoint           = $v.MountPoint
            VolumeType           = [string]$v.VolumeType
            ProtectionStatus     = [string]$v.ProtectionStatus
            VolumeStatus         = [string]$v.VolumeStatus
            EncryptionMethod     = [string]$v.EncryptionMethod
            EncryptionPercentage = $v.EncryptionPercentage
            KeyProtectors        = $protectorTypes -join ', '
            HasRecoveryPassword  = $hasRecovery
            NeedsAttention       = $issues.Count -gt 0
            Issues               = $issues -join '; '
        }
    }
}
