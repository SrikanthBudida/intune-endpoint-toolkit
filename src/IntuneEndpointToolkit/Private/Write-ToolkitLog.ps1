function Write-ToolkitLog {
    <#
    .SYNOPSIS
        Writes a timestamped entry to the toolkit log (and the verbose stream).
    .DESCRIPTION
        Logs go to %ProgramData%\IntuneEndpointToolkit\Logs on Windows (the folder Intune
        diagnostics can collect), or to the temp folder elsewhere. Logging must never
        break the calling script, so all I/O errors are swallowed.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string] $Message,
        [ValidateSet('INFO', 'WARN', 'ERROR')] [string] $Level = 'INFO'
    )

    $line = '{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    Write-Verbose $line

    try {
        $base = if ($env:ProgramData) { $env:ProgramData } else { [System.IO.Path]::GetTempPath() }
        $dir = Join-Path $base 'IntuneEndpointToolkit/Logs'
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Add-Content -Path (Join-Path $dir ('toolkit-{0:yyyyMMdd}.log' -f (Get-Date))) -Value $line -ErrorAction Stop
    }
    catch {
        Write-Verbose "Could not write log file: $($_.Exception.Message)"
    }
}
