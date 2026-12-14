function Get-DeviceComplianceStatus {
    <#
    .SYNOPSIS
        Checks the local device against a compliance baseline.
    .DESCRIPTION
        Mirrors the settings typically enforced by an Intune device compliance policy
        (OS build, BitLocker, Secure Boot, TPM, firewall, Defender, patch age, pending
        reboot) so you can see *why* a device is non-compliant before Intune does.
        Thresholds come from config/compliance-baseline.json or -BaselinePath.
    .PARAMETER Facts
        Evaluate supplied facts instead of reading the device (testing / offline data).
    .EXAMPLE
        Get-DeviceComplianceStatus | Format-Table Rule, Status, Actual, Expected
    .EXAMPLE
        (Get-DeviceComplianceStatus -Summary).Compliant
    #>
    [CmdletBinding()]
    param(
        [string] $BaselinePath,
        $Facts,
        [switch] $Summary
    )

    $baseline = Get-ComplianceBaseline -Path $BaselinePath
    if (-not $Facts) {
        Write-ToolkitLog 'Collecting compliance data'
        $Facts = Get-ComplianceData
    }

    $results = @(Test-ComplianceRule -Facts $Facts -Baseline $baseline)
    $failed = @($results | Where-Object Status -eq 'Fail')
    Write-ToolkitLog ("Compliance evaluated: {0} rules, {1} failed" -f $results.Count, $failed.Count)

    if ($Summary) {
        $name = $null
        if ($Facts -is [System.Collections.IDictionary]) { $name = $Facts['ComputerName'] }
        elseif ($Facts.PSObject.Properties['ComputerName']) { $name = $Facts.ComputerName }
        return [pscustomobject]@{
            ComputerName = $name
            Compliant    = ($failed.Count -eq 0)
            FailedRules  = @($failed | ForEach-Object Rule)
            UnknownRules = @($results | Where-Object Status -eq 'Unknown' | ForEach-Object Rule)
            HealthScore  = ConvertTo-HealthScore -Results $results
            Results      = $results
        }
    }
    return $results
}
