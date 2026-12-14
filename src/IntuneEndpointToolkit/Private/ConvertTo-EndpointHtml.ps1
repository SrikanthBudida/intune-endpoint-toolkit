function ConvertTo-EndpointHtml {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Report)

    $enc = { param($v) [System.Net.WebUtility]::HtmlEncode([string]$v) }
    $color = if ($Report.HealthScore -ge 90) { '#16a34a' } elseif ($Report.HealthScore -ge 70) { '#d97706' } else { '#dc2626' }

    $ruleRows = ($Report.Compliance | ForEach-Object {
        $c = @{ Pass = '#16a34a'; Fail = '#dc2626'; Unknown = '#64748b' }[[string]$_.Status]
        "<tr><td>$(& $enc $_.Rule)</td><td><b style='color:$c'>$(& $enc $_.Status)</b></td><td>$(& $enc $_.Actual)</td><td>$(& $enc $_.Expected)</td><td>$(& $enc $_.Severity)</td></tr>"
    }) -join "`n"

    $blRows = ($Report.BitLocker | ForEach-Object {
        "<tr><td>$(& $enc $_.MountPoint)</td><td>$(& $enc $_.ProtectionStatus)</td><td>$(& $enc $_.EncryptionMethod)</td><td>$(& $enc $_.EncryptionPercentage)%</td><td>$(& $enc $_.KeyProtectors)</td><td>$(& $enc $_.Issues)</td></tr>"
    }) -join "`n"

    $wu = $Report.WindowsUpdate
@"
<!doctype html><html><head><meta charset="utf-8"><title>Endpoint report - $(& $enc $Report.ComputerName)</title>
<style>body{font-family:Segoe UI,Arial,sans-serif;margin:32px;color:#111;background:#f6f7f9}h1{margin:0}.card{background:#fff;border:1px solid #e2e6ed;border-radius:10px;padding:16px 20px;margin:14px 0}
table{border-collapse:collapse;width:100%;font-size:14px}td,th{text-align:left;padding:6px 10px;border-bottom:1px solid #eef0f4}th{color:#667;font-weight:500}.score{font-size:42px;font-weight:700;color:$color}.grid{display:grid;grid-template-columns:repeat(4,1fr);gap:12px}.k{color:#667;font-size:12px}</style></head>
<body><h1>$(& $enc $Report.ComputerName)</h1><div class="k">Generated $(& $enc $Report.GeneratedAt) by IntuneEndpointToolkit</div>
<div class="card grid"><div><div class="k">Health score</div><div class="score">$($Report.HealthScore)</div><div>$(& $enc $Report.Rating)</div></div>
<div><div class="k">Device</div><b>$(& $enc $Report.Manufacturer) $(& $enc $Report.Model)</b><div>S/N $(& $enc $Report.SerialNumber)</div></div>
<div><div class="k">Operating system</div><b>$(& $enc $Report.OS)</b><div>Uptime $(& $enc $Report.UptimeDays) days</div></div>
<div><div class="k">Windows Update</div><b>$(& $enc $wu.Status)</b><div>Last: $(& $enc $wu.LastInstalledOn) | Pending: $(& $enc $wu.PendingUpdates)</div></div></div>
<div class="card"><h3>Compliance</h3><table><tr><th>Rule</th><th>Status</th><th>Actual</th><th>Expected</th><th>Severity</th></tr>$ruleRows</table></div>
<div class="card"><h3>BitLocker</h3><table><tr><th>Volume</th><th>Protection</th><th>Method</th><th>Encrypted</th><th>Protectors</th><th>Issues</th></tr>$blRows</table></div>
</body></html>
"@
}
