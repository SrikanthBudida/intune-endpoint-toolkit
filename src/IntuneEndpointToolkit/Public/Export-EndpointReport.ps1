function Export-EndpointReport {
    <#
    .SYNOPSIS
        Exports a device health report to HTML, JSON or CSV (format chosen from the file extension).
    .EXAMPLE
        Get-DeviceHealthReport | Export-EndpointReport -Path C:\Reports\$env:COMPUTERNAME.html
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, ValueFromPipeline)] $Report,
        [Parameter(Mandatory)] [string] $Path
    )

    process {
        $ext = [System.IO.Path]::GetExtension($Path).ToLowerInvariant()
        $dir = Split-Path -Path $Path -Parent
        if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        if (-not $PSCmdlet.ShouldProcess($Path, "Write $ext report")) { return }

        switch ($ext) {
            '.json' { $Report | ConvertTo-Json -Depth 6 | Set-Content -Path $Path -Encoding UTF8 }
            '.csv' {
                $Report.Compliance | Select-Object @{ n = 'ComputerName'; e = { $Report.ComputerName } }, Rule, Status, Actual, Expected, Severity |
                    Export-Csv -Path $Path -NoTypeInformation -Encoding UTF8
            }
            '.html' { ConvertTo-EndpointHtml -Report $Report | Set-Content -Path $Path -Encoding UTF8 }
            default { throw "Unsupported report format '$ext'. Use .html, .json or .csv." }
        }
        Write-ToolkitLog "Report written to $Path"
        Get-Item -Path $Path
    }
}
