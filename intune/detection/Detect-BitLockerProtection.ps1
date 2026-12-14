<#
.SYNOPSIS
    Intune Remediations - detection script: OS drive must be BitLocker-protected and have a
    recovery password protector (so the key can be escrowed to Entra ID).
.NOTES
    Exit 0 = compliant, exit 1 = run remediation. Run as SYSTEM, 64-bit PowerShell.
    Never outputs recovery key values.
#>
try {
    $vol = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop
    $hasRecovery = @($vol.KeyProtector | Where-Object { [string]$_.KeyProtectorType -eq 'RecoveryPassword' }).Count -gt 0

    if ([string]$vol.ProtectionStatus -ne 'On') {
        Write-Output "NonCompliant: BitLocker protection is $($vol.ProtectionStatus) on $env:SystemDrive"
        exit 1
    }
    if (-not $hasRecovery) {
        Write-Output 'NonCompliant: no RecoveryPassword protector on OS drive'
        exit 1
    }
    Write-Output "Compliant: BitLocker On ($($vol.EncryptionMethod)), recovery password protector present"
    exit 0
}
catch {
    Write-Output "Error: $($_.Exception.Message)"
    exit 1
}
