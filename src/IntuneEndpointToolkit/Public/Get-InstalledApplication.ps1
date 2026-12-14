function Get-InstalledApplication {
    <#
    .SYNOPSIS
        Lists installed applications from the registry (64-bit, 32-bit and per-user).
    .DESCRIPTION
        Uses the Uninstall registry keys rather than Win32_Product, which is slow and
        can trigger MSI self-repair. System components and updates are excluded.
    .PARAMETER Name
        Wildcard filter on display name, e.g. '*Chrome*'.
    .EXAMPLE
        Get-InstalledApplication -Name '*Zoom*' | Format-Table Name, Version, Scope
    #>
    [CmdletBinding()]
    param([string] $Name = '*')

    if (-not (Test-IsWindowsPlatform)) { throw 'Get-InstalledApplication requires Windows.' }

    $sources = @(
        @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'; Scope = 'Machine (64-bit)' }
        @{ Path = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'; Scope = 'Machine (32-bit)' }
        @{ Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'; Scope = 'User' }
    )

    $apps = foreach ($s in $sources) {
        $items = Invoke-SafeCommand -Description "Read $($s.Path)" -Default @() -ScriptBlock { Get-ItemProperty -Path $s.Path -ErrorAction Stop }
        foreach ($i in $items) {
            $p = $i.PSObject.Properties
            $display = if ($p['DisplayName']) { [string]$i.DisplayName } else { '' }
            if (-not $display) { continue }
            if ($p['SystemComponent'] -and $i.SystemComponent -eq 1) { continue }
            if ($p['ParentKeyName'] -and $i.ParentKeyName) { continue }   # updates/patches
            if ($display -notlike $Name) { continue }

            $installDate = $null
            if ($p['InstallDate'] -and $i.InstallDate -match '^\d{8}$') {
                $installDate = [datetime]::ParseExact($i.InstallDate, 'yyyyMMdd', $null).ToString('yyyy-MM-dd')
            }
            [pscustomobject]@{
                Name        = $display.Trim()
                Version     = if ($p['DisplayVersion']) { [string]$i.DisplayVersion } else { '' }
                Publisher   = if ($p['Publisher']) { [string]$i.Publisher } else { '' }
                InstallDate = $installDate
                Scope       = $s.Scope
            }
        }
    }

    $apps | Sort-Object Name, Version -Unique
}
