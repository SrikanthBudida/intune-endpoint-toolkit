<#
.SYNOPSIS
    Intune Remediations - detection: Defender real-time protection on and signatures fresh.
.NOTES
    Exit 0 = healthy, exit 1 = run remediation.
#>
$MaxSignatureAgeDays = 2
try {
    $s = Get-MpComputerStatus -ErrorAction Stop
    $problems = @()
    if (-not $s.AMServiceEnabled) { $problems += 'AM service disabled' }
    if (-not $s.RealTimeProtectionEnabled) { $problems += 'real-time protection off' }
    if ($s.AntivirusSignatureAge -gt $MaxSignatureAgeDays) { $problems += "signatures $($s.AntivirusSignatureAge) days old" }

    if ($problems) {
        Write-Output ("NonCompliant: " + ($problems -join ', '))
        exit 1
    }
    Write-Output "Compliant: RTP on, signatures $($s.AntivirusSignatureAge)d old ($($s.AntivirusSignatureVersion))"
    exit 0
}
catch {
    Write-Output "Error: $($_.Exception.Message)"
    exit 1
}
