<#
.SYNOPSIS
    Intune Remediations - remediation: update Defender signatures.
.DESCRIPTION
    Real-time protection being off is usually enforced by policy or tamper protection,
    so this script does not try to force it on; it reports it so the policy can be fixed.
#>
try {
    Update-MpSignature -ErrorAction Stop
    $s = Get-MpComputerStatus -ErrorAction Stop
    $note = if (-not $s.RealTimeProtectionEnabled) { ' (WARNING: real-time protection still off - check Defender policy / tamper protection)' } else { '' }
    Write-Output "Remediated: signatures now $($s.AntivirusSignatureVersion), age $($s.AntivirusSignatureAge)d$note"
    exit 0
}
catch {
    Write-Output "Failed: $($_.Exception.Message)"
    exit 1
}
