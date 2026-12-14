@{
    RootModule        = 'IntuneEndpointToolkit.psm1'
    ModuleVersion     = '1.0.0'
    GUID              = '6f1d3c2a-8b4e-4f7a-9c11-2d5e7a9b0c41'
    Author            = 'Srikanth Budida'
    Description       = 'Endpoint compliance, BitLocker, application inventory, Windows Update and device health reporting for Intune-managed Windows devices.'
    PowerShellVersion = '5.1'
    CompatiblePSEditions = @('Desktop', 'Core')
    FunctionsToExport = @(
        'Get-DeviceComplianceStatus'
        'Get-BitLockerReport'
        'Get-InstalledApplication'
        'Get-WindowsUpdateStatus'
        'Get-DeviceHealthReport'
        'Export-EndpointReport'
    )
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
    PrivateData       = @{
        PSData = @{
            Tags       = @('Intune', 'Endpoint', 'Compliance', 'BitLocker', 'WindowsUpdate', 'Security')
            LicenseUri = 'https://github.com/SrikanthBudida/intune-endpoint-toolkit/blob/main/LICENSE'
            ProjectUri = 'https://github.com/SrikanthBudida/intune-endpoint-toolkit'
        }
    }
}
