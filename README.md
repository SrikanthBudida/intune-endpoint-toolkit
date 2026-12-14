# 💻 Intune Endpoint Management Toolkit

[![CI](https://github.com/SrikanthBudida/intune-endpoint-toolkit/actions/workflows/ci.yml/badge.svg)](https://github.com/SrikanthBudida/intune-endpoint-toolkit/actions/workflows/ci.yml)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207-5391FE?logo=powershell&logoColor=white)
![Intune](https://img.shields.io/badge/Microsoft_Intune-0078D4?logo=microsoft&logoColor=white)
![Pester](https://img.shields.io/badge/tested_with-Pester_5-6E4C9C)
![License](https://img.shields.io/badge/license-MIT-green)

PowerShell tooling for Intune-managed endpoints. It **checks device compliance**, **reports BitLocker status**, **inventories applications**, **checks Windows Update state** and produces a **device health report** with a 0-100 score. It also includes ready-to-upload **Intune Remediations** script pairs and **macOS** (FileVault / health) scripts.

> These are generic, reusable scripts written for this portfolio. They contain no organisation-specific configuration, and no recovery keys are ever read or output.

## ✨ What's inside

| Component | Purpose |
|---|---|
| `Get-DeviceComplianceStatus` | Evaluates OS build, BitLocker, Secure Boot, TPM, firewall, Defender RTP and signature age, patch age and pending reboot against a JSON baseline. Tells you **why** a device would be non-compliant. |
| `Get-BitLockerReport` | Per-volume protection, method, percentage and key-protector **types**. Flags volumes with no recovery password protector, which can't be escrowed to Entra ID. |
| `Get-InstalledApplication` | Fast registry-based inventory (64-bit, 32-bit and per-user). Never uses `Win32_Product`. |
| `Get-WindowsUpdateStatus` | Pending (and security) updates via the WUA API, last hotfix, reboot required, service state and WUfB policy presence. |
| `Get-DeviceHealthReport` | Combines everything plus hardware, uptime and disk into one object with a health score and rating. |
| `Export-EndpointReport` | HTML / JSON / CSV export (`-WhatIf` supported). |
| `intune/detection` + `intune/remediation` | Standalone **Intune Remediations** scripts: BitLocker escrow, Defender health, pending reboot. |
| `macos/` | FileVault status (custom attribute) and macOS device health (FileVault, firewall, Gatekeeper, SIP, updates). |

## 🏗️ Architecture

```mermaid
flowchart LR
    subgraph Device["Windows endpoint"]
        C[Get-ComplianceData<br/>CIM · BitLocker · Defender · registry]
        R[Test-ComplianceRule<br/>pure evaluation]
        B[(compliance-baseline.json)]
        H[Get-DeviceHealthReport]
        X[Export-EndpointReport<br/>HTML · JSON · CSV]
        L[(ProgramData logs)]
    end
    C --> R
    B --> R
    R --> H --> X
    C -.-> L
    subgraph Intune
        D[Detection script] -->|exit 1| M[Remediation script]
    end
```

Data **collection** and rule **evaluation** are separate functions. The evaluation is a pure function, so it's unit-tested with synthetic facts on any OS, while collection is exercised on a real Windows runner in CI. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## 🚀 Quick start

```powershell
git clone https://github.com/SrikanthBudida/intune-endpoint-toolkit.git
cd intune-endpoint-toolkit
Import-Module .\src\IntuneEndpointToolkit\IntuneEndpointToolkit.psd1

# Run elevated for complete BitLocker / Defender data
Get-DeviceComplianceStatus | Format-Table Rule, Status, Actual, Expected
Get-BitLockerReport | Format-Table MountPoint, ProtectionStatus, EncryptionMethod, KeyProtectors, Issues
Get-InstalledApplication -Name '*Teams*'
Get-WindowsUpdateStatus -SkipSearch

Get-DeviceHealthReport -SkipUpdateSearch | Export-EndpointReport -Path .\reports\$env:COMPUTERNAME.html
```

Try the evaluation logic without a Windows device:

```powershell
$facts = Get-Content .\examples\sample-facts.json -Raw | ConvertFrom-Json
Get-DeviceComplianceStatus -Facts $facts -Summary
```

## 📤 Deploying the Remediations in Intune

1. **Intune admin center → Devices → Scripts and remediations → Create.**
2. Upload a pair:

   | Detection | Remediation | Schedule |
   |---|---|---|
   | `Detect-BitLockerProtection.ps1` | `Remediate-BitLockerRecoveryKeyBackup.ps1` | Daily |
   | `Detect-DefenderHealth.ps1` | `Remediate-DefenderSignatures.ps1` | Every 8 hours |
   | `Detect-PendingReboot.ps1` | *(none: detection-only report)* | Daily |

3. Settings: **Run as logged-on credentials = No** (SYSTEM), **Run in 64-bit PowerShell = Yes**, signature check as per your policy.
4. Assign to a pilot device group first and review the *Device status* output column. Each script writes one clear line.

### macOS

Upload `macos/filevault-status.sh` under **Devices → macOS → Custom attributes**, and `macos/device-health.sh` under **Shell scripts**.

## ⚙️ Configuration

Edit `config/compliance-baseline.json`, or pass `-BaselinePath`:

```json
{ "MinimumOSBuild": 19045, "MaxDefenderSignatureAgeDays": 3, "MaxDaysSinceLastUpdate": 35, "AllowPendingReboot": false }
```

Logs: `%ProgramData%\IntuneEndpointToolkit\Logs\toolkit-YYYYMMDD.log`. Use `-Verbose` to see them live.

## 🧪 Testing

```powershell
Install-Module Pester -MinimumVersion 5.5 -Scope CurrentUser -Force
Install-Module PSScriptAnalyzer -Scope CurrentUser -Force
Invoke-ScriptAnalyzer -Path . -Recurse -Severity Error
Invoke-Pester -Path .\tests -Output Detailed
```

GitHub Actions runs PSScriptAnalyzer and Pester on `windows-latest` for every push. The macOS scripts are checked with ShellCheck.

## 📸 Screenshots

See [`docs/screenshots/`](docs/screenshots/README.md). Add a capture of the generated HTML report from your own test device.

## 📁 Project structure

```text
intune-endpoint-toolkit/
├── src/IntuneEndpointToolkit/   # module: Public/ (exported) and Private/ (helpers)
├── intune/detection/            # Intune Remediations — detection scripts
├── intune/remediation/          # Intune Remediations — remediation scripts
├── macos/                       # FileVault + health shell scripts
├── config/compliance-baseline.json
├── examples/                    # sample facts + report runner
├── tests/                       # Pester 5
└── .github/workflows/ci.yml
```

## 📄 License

[MIT](LICENSE) © Srikanth Budida
