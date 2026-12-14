#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

BeforeDiscovery {
    $script:OnWindows = $env:OS -eq 'Windows_NT'
}

BeforeAll {
    $root = Split-Path $PSScriptRoot -Parent
    Import-Module (Join-Path $root 'src/IntuneEndpointToolkit/IntuneEndpointToolkit.psd1') -Force

    $script:GoodFacts = [pscustomobject]@{
        ComputerName = 'DEMO-LT-0001'; OSBuild = 22631; BitLockerOn = $true; SecureBootOn = $true; TpmReady = $true
        FirewallAllProfilesOn = $true; DefenderRealtimeOn = $true; DefenderSignatureAgeDays = 1
        DaysSinceLastUpdate = 10; PendingReboot = $false
    }
}

Describe 'Module' {
    It 'exports the public functions only' {
        $cmds = (Get-Command -Module IntuneEndpointToolkit).Name
        $cmds | Should -Contain 'Get-DeviceComplianceStatus'
        $cmds | Should -Contain 'Export-EndpointReport'
        $cmds | Should -Not -Contain 'Test-ComplianceRule'
    }
}

Describe 'Test-ComplianceRule' {
    It 'passes every rule for a healthy device' {
        InModuleScope IntuneEndpointToolkit -Parameters @{ Facts = $GoodFacts } {
            $r = Test-ComplianceRule -Facts $Facts -Baseline (Get-ComplianceBaseline)
            ($r | Where-Object Status -ne 'Pass') | Should -BeNullOrEmpty
            $r.Count | Should -Be 9
        }
    }

    It 'fails BitLocker when protection is off' {
        InModuleScope IntuneEndpointToolkit -Parameters @{ Facts = $GoodFacts } {
            $f = $Facts.PSObject.Copy(); $f.BitLockerOn = $false
            $r = Test-ComplianceRule -Facts $f -Baseline (Get-ComplianceBaseline)
            ($r | Where-Object Rule -eq 'BitLocker on OS drive').Status | Should -Be 'Fail'
        }
    }

    It 'marks missing facts as Unknown and accepts hashtables' {
        InModuleScope IntuneEndpointToolkit {
            $r = Test-ComplianceRule -Facts @{ OSBuild = 22631 } -Baseline (Get-ComplianceBaseline)
            ($r | Where-Object Rule -eq 'Minimum OS build').Status | Should -Be 'Pass'
            ($r | Where-Object Rule -eq 'Secure Boot').Status | Should -Be 'Unknown'
        }
    }

    It 'fails an old OS build' {
        InModuleScope IntuneEndpointToolkit -Parameters @{ Facts = $GoodFacts } {
            $f = $Facts.PSObject.Copy(); $f.OSBuild = 18363
            (Test-ComplianceRule -Facts $f -Baseline (Get-ComplianceBaseline) | Where-Object Rule -eq 'Minimum OS build').Status | Should -Be 'Fail'
        }
    }
}

Describe 'ConvertTo-HealthScore' {
    It 'returns <Expected> for <Case>' -ForEach @(
        @{ Case = 'no results'; Results = @(); Expected = 100 }
        @{ Case = 'one critical failure'; Results = @([pscustomobject]@{ Status = 'Fail'; Severity = 'Critical' }); Expected = 70 }
        @{ Case = 'one low unknown'; Results = @([pscustomobject]@{ Status = 'Unknown'; Severity = 'Low' }); Expected = 98 }
        @{ Case = 'everything failing'; Results = @(1..10 | ForEach-Object { [pscustomobject]@{ Status = 'Fail'; Severity = 'Critical' } }); Expected = 0 }
    ) {
        InModuleScope IntuneEndpointToolkit -Parameters @{ Results = $Results; Expected = $Expected } {
            ConvertTo-HealthScore -Results $Results | Should -Be $Expected
        }
    }
}

Describe 'Get-DeviceComplianceStatus' {
    It 'summarises a non-compliant device from sample facts' {
        $facts = Get-Content (Join-Path $PSScriptRoot '../examples/sample-facts.json') -Raw | ConvertFrom-Json
        $s = Get-DeviceComplianceStatus -Facts $facts -Summary
        $s.ComputerName | Should -Be 'DEMO-LT-0177'
        $s.Compliant | Should -BeFalse
        $s.FailedRules | Should -Contain 'No pending reboot'
        $s.FailedRules | Should -Contain 'Days since last update'
        $s.HealthScore | Should -BeLessThan 100
    }

    It 'honours a custom baseline file' {
        $path = Join-Path $TestDrive 'baseline.json'
        '{ "AllowPendingReboot": true, "MaxDaysSinceLastUpdate": 60, "MaxDefenderSignatureAgeDays": 7 }' | Set-Content $path
        $facts = Get-Content (Join-Path $PSScriptRoot '../examples/sample-facts.json') -Raw | ConvertFrom-Json
        (Get-DeviceComplianceStatus -Facts $facts -BaselinePath $path -Summary).Compliant | Should -BeTrue
    }
}

Describe 'Export-EndpointReport' {
    BeforeAll {
        $script:Report = [pscustomobject]@{
            ComputerName = 'DEMO-LT-0001'; GeneratedAt = '2026-12-01T10:00:00'; Manufacturer = 'Demo'; Model = 'Model <X>'
            SerialNumber = 'DEMO123'; OS = 'Windows 11 (22631)'; UptimeDays = 2; HealthScore = 85; Rating = 'Needs attention'
            Compliance = @([pscustomobject]@{ Rule = 'Secure Boot'; Status = 'Fail'; Actual = $false; Expected = 'On'; Severity = 'High' })
            BitLocker = @([pscustomobject]@{ MountPoint = 'C:'; ProtectionStatus = 'On'; EncryptionMethod = 'XtsAes256'; EncryptionPercentage = 100; KeyProtectors = 'Tpm, RecoveryPassword'; Issues = '' })
            WindowsUpdate = [pscustomobject]@{ Status = 'Current'; LastInstalledOn = '2026-11-20'; PendingUpdates = 0 }
        }
    }

    It 'writes <Ext> reports' -ForEach @(@{ Ext = '.html' }, @{ Ext = '.json' }, @{ Ext = '.csv' }) {
        $path = Join-Path $TestDrive "report$Ext"
        $Report | Export-EndpointReport -Path $path | Should -Not -BeNullOrEmpty
        Test-Path $path | Should -BeTrue
    }

    It 'HTML-encodes values' {
        $path = Join-Path $TestDrive 'enc.html'
        $Report | Export-EndpointReport -Path $path | Out-Null
        Get-Content $path -Raw | Should -Match 'Model &lt;X&gt;'
    }

    It 'rejects unknown formats' {
        { $Report | Export-EndpointReport -Path (Join-Path $TestDrive 'r.txt') } | Should -Throw '*Unsupported*'
    }

    It 'supports -WhatIf' {
        $path = Join-Path $TestDrive 'whatif.json'
        $Report | Export-EndpointReport -Path $path -WhatIf
        Test-Path $path | Should -BeFalse
    }
}

Describe 'Get-BitLockerReport' -Skip:(-not $OnWindows) {
    BeforeAll {
        # Windows Server CI images may not have the BitLocker module; give Pester something to mock.
        if (-not (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue)) {
            InModuleScope IntuneEndpointToolkit { function script:Get-BitLockerVolume { param($MountPoint) } }
        }
    }

    It 'flags a protected volume without a recovery password and never outputs keys' {
        Mock -ModuleName IntuneEndpointToolkit Test-IsAdministrator { $true }
        Mock -ModuleName IntuneEndpointToolkit Get-BitLockerVolume {
            [pscustomobject]@{
                MountPoint = 'C:'; VolumeType = 'OperatingSystem'; ProtectionStatus = 'On'; VolumeStatus = 'FullyEncrypted'
                EncryptionMethod = 'XtsAes256'; EncryptionPercentage = 100
                KeyProtector = @([pscustomobject]@{ KeyProtectorType = 'Tpm'; RecoveryPassword = '' })
            }
        }
        $r = Get-BitLockerReport
        $r.NeedsAttention | Should -BeTrue
        $r.Issues | Should -Match 'recovery password'
        $r.PSObject.Properties.Name | Should -Not -Contain 'RecoveryPassword'
    }
}

Describe 'Get-InstalledApplication' -Skip:(-not $OnWindows) {
    It 'returns objects with Name and Version' {
        $apps = @(Get-InstalledApplication)
        if ($apps.Count) { $apps[0].PSObject.Properties.Name | Should -Contain 'Version' }
    }
}
