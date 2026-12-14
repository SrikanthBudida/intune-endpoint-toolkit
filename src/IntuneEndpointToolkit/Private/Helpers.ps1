function Test-IsWindowsPlatform {
    [CmdletBinding()]
    [OutputType([bool])]
    param()
    # $IsWindows does not exist in Windows PowerShell 5.1 (which is always Windows).
    if (Get-Variable -Name IsWindows -ErrorAction SilentlyContinue) { return [bool]$IsWindows }
    return $true
}

function Test-IsAdministrator {
    [CmdletBinding()]
    [OutputType([bool])]
    param()
    if (-not (Test-IsWindowsPlatform)) { return $false }
    $principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Invoke-SafeCommand {
    <#
    .SYNOPSIS
        Runs a script block and returns $Default (and logs a warning) if it throws.
        Keeps one failing data source from breaking a whole report.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [scriptblock] $ScriptBlock,
        [Parameter(Mandatory)] [string] $Description,
        $Default = $null
    )
    try {
        & $ScriptBlock
    }
    catch {
        Write-ToolkitLog -Level WARN -Message "$Description failed: $($_.Exception.Message)"
        $Default
    }
}

function Get-ComplianceBaseline {
    [CmdletBinding()]
    param([string] $Path)

    $defaults = [ordered]@{
        MinimumOSBuild               = 19045
        RequireBitLocker             = $true
        RequireSecureBoot            = $true
        RequireTpm                   = $true
        RequireFirewall              = $true
        RequireDefenderRealtime      = $true
        MaxDefenderSignatureAgeDays  = 3
        MaxDaysSinceLastUpdate       = 35
        AllowPendingReboot           = $false
    }
    if (-not $Path) { $Path = $script:DefaultBaselinePath }
    if ($Path -and (Test-Path $Path)) {
        $json = Get-Content -Path $Path -Raw | ConvertFrom-Json
        foreach ($p in $json.PSObject.Properties) { $defaults[$p.Name] = $p.Value }
    }
    return [pscustomobject]$defaults
}
