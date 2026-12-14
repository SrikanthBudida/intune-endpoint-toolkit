<#
.SYNOPSIS
    Intune Remediations - remediation script: ensure the OS drive has a recovery password
    protector and back it up to Microsoft Entra ID.
.DESCRIPTION
    Does NOT start encryption (that is the job of the Intune disk encryption policy).
    It only fixes the common "encrypted but key not escrowed" state.
    Recovery password values are never written to output or logs.
.NOTES
    Run as SYSTEM, 64-bit PowerShell. Device must be Entra joined or hybrid joined.
#>
$ErrorActionPreference = 'Stop'
$log = Join-Path $env:ProgramData 'IntuneEndpointToolkit\Logs\Remediate-BitLocker.log'
function Log([string]$m) {
    $dir = Split-Path $log
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    Add-Content -Path $log -Value ('{0} {1}' -f (Get-Date -Format s), $m)
}

try {
    $vol = Get-BitLockerVolume -MountPoint $env:SystemDrive
    if ([string]$vol.VolumeStatus -eq 'FullyDecrypted') {
        Write-Output 'Skipped: OS drive is not encrypted; disk encryption policy must enable BitLocker first'
        Log 'OS drive not encrypted - nothing to escrow'
        exit 1
    }

    $recovery = @($vol.KeyProtector | Where-Object { [string]$_.KeyProtectorType -eq 'RecoveryPassword' })
    if ($recovery.Count -eq 0) {
        Log 'Adding RecoveryPassword protector'
        Add-BitLockerKeyProtector -MountPoint $env:SystemDrive -RecoveryPasswordProtector -WarningAction SilentlyContinue | Out-Null
        $vol = Get-BitLockerVolume -MountPoint $env:SystemDrive
        $recovery = @($vol.KeyProtector | Where-Object { [string]$_.KeyProtectorType -eq 'RecoveryPassword' })
    }

    foreach ($kp in $recovery) {
        BackupToAAD-BitLockerKeyProtector -MountPoint $env:SystemDrive -KeyProtectorId $kp.KeyProtectorId | Out-Null
        Log "Backed up protector $($kp.KeyProtectorId) to Entra ID"
    }

    if ([string]$vol.ProtectionStatus -ne 'On') {
        Resume-BitLocker -MountPoint $env:SystemDrive | Out-Null
        Log 'Resumed BitLocker protection'
    }

    Write-Output "Remediated: $($recovery.Count) recovery protector(s) escrowed to Entra ID"
    exit 0
}
catch {
    Log "ERROR $($_.Exception.Message)"
    Write-Output "Failed: $($_.Exception.Message)"
    exit 1
}
