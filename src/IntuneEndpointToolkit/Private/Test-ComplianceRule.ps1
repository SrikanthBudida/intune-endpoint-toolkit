function Test-ComplianceRule {
    <#
    .SYNOPSIS
        Evaluates compliance facts against a baseline. Pure function - no system access.
    .OUTPUTS
        One object per rule: Rule, Expected, Actual, Status (Pass | Fail | Unknown), Severity.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Facts,
        [Parameter(Mandatory)] $Baseline
    )

    function New-Result($Rule, $Expected, $Actual, [Nullable[bool]]$Pass, $Severity) {
        $status = if ($null -eq $Pass) { 'Unknown' } elseif ($Pass) { 'Pass' } else { 'Fail' }
        [pscustomobject]@{ Rule = $Rule; Expected = $Expected; Actual = $Actual; Status = $status; Severity = $Severity }
    }

    function Test-Bool($Value, [bool]$Want) {
        if ($null -eq $Value) { return $null }
        return ([bool]$Value -eq $Want)
    }

    # Accept hashtables or objects, and tolerate missing properties under StrictMode.
    if ($Facts -is [System.Collections.IDictionary]) { $Facts = [pscustomobject]$Facts }
    function Get-Fact([string]$Name) {
        $p = $Facts.PSObject.Properties[$Name]
        if ($p) { return $p.Value }
        return $null
    }

    $results = [System.Collections.Generic.List[object]]::new()

    $build = (Get-Fact 'OSBuild')
    $results.Add((New-Result 'Minimum OS build' ">= $($Baseline.MinimumOSBuild)" $build $(if ($null -eq $build) { $null } else { $build -ge $Baseline.MinimumOSBuild }) 'High'))

    if ($Baseline.RequireBitLocker) {
        $results.Add((New-Result 'BitLocker on OS drive' 'On' (Get-Fact 'BitLockerOn') (Test-Bool (Get-Fact 'BitLockerOn') $true) 'Critical'))
    }
    if ($Baseline.RequireSecureBoot) {
        $results.Add((New-Result 'Secure Boot' 'On' (Get-Fact 'SecureBootOn') (Test-Bool (Get-Fact 'SecureBootOn') $true) 'High'))
    }
    if ($Baseline.RequireTpm) {
        $results.Add((New-Result 'TPM present and ready' 'Ready' (Get-Fact 'TpmReady') (Test-Bool (Get-Fact 'TpmReady') $true) 'High'))
    }
    if ($Baseline.RequireFirewall) {
        $results.Add((New-Result 'Firewall (all profiles)' 'On' (Get-Fact 'FirewallAllProfilesOn') (Test-Bool (Get-Fact 'FirewallAllProfilesOn') $true) 'High'))
    }
    if ($Baseline.RequireDefenderRealtime) {
        $results.Add((New-Result 'Defender real-time protection' 'On' (Get-Fact 'DefenderRealtimeOn') (Test-Bool (Get-Fact 'DefenderRealtimeOn') $true) 'Critical'))
    }

    $sig = (Get-Fact 'DefenderSignatureAgeDays')
    $results.Add((New-Result 'Defender signature age (days)' "<= $($Baseline.MaxDefenderSignatureAgeDays)" $sig $(if ($null -eq $sig) { $null } else { $sig -le $Baseline.MaxDefenderSignatureAgeDays }) 'Medium'))

    $upd = (Get-Fact 'DaysSinceLastUpdate')
    $results.Add((New-Result 'Days since last update' "<= $($Baseline.MaxDaysSinceLastUpdate)" $upd $(if ($null -eq $upd) { $null } else { $upd -le $Baseline.MaxDaysSinceLastUpdate }) 'Medium'))

    if (-not $Baseline.AllowPendingReboot) {
        $results.Add((New-Result 'No pending reboot' 'False' (Get-Fact 'PendingReboot') (Test-Bool (Get-Fact 'PendingReboot') $false) 'Low'))
    }

    return $results
}

function ConvertTo-HealthScore {
    <#
    .SYNOPSIS
        Turns rule results into a 0-100 health score. Failed rules deduct points by
        severity; Unknown deducts half. Pure function.
    #>
    [CmdletBinding()]
    [OutputType([int])]
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [object[]] $Results)

    $weights = @{ Critical = 30; High = 15; Medium = 8; Low = 4 }
    $score = 100.0
    foreach ($r in $Results) {
        $w = $weights[[string]$r.Severity]
        if (-not $w) { $w = 5 }
        switch ($r.Status) {
            'Fail'    { $score -= $w }
            'Unknown' { $score -= $w / 2 }
        }
    }
    return [int][Math]::Max(0, [Math]::Round($score))
}
