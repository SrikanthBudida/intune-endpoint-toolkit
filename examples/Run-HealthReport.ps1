<#
.SYNOPSIS
    Example: generate HTML + JSON health reports for this device.
    Run from an elevated PowerShell prompt in the repository root.
#>
Import-Module "$PSScriptRoot\..\src\IntuneEndpointToolkit\IntuneEndpointToolkit.psd1" -Force

$outDir = Join-Path $PSScriptRoot '..\reports'
$report = Get-DeviceHealthReport -SkipUpdateSearch -Verbose
$report | Export-EndpointReport -Path (Join-Path $outDir "$env:COMPUTERNAME.html")
$report | Export-EndpointReport -Path (Join-Path $outDir "$env:COMPUTERNAME.json")

"{0}: health score {1} ({2}), compliant: {3}" -f $report.ComputerName, $report.HealthScore, $report.Rating, $report.Compliant
