# Architecture

## Module layout

```mermaid
flowchart TB
    subgraph Public["Public (exported)"]
        GDC[Get-DeviceComplianceStatus]
        GBL[Get-BitLockerReport]
        GIA[Get-InstalledApplication]
        GWU[Get-WindowsUpdateStatus]
        GDH[Get-DeviceHealthReport]
        EER[Export-EndpointReport]
    end
    subgraph Private
        GCD[Get-ComplianceData]
        TCR[Test-ComplianceRule]
        CHS[ConvertTo-HealthScore]
        BAS[Get-ComplianceBaseline]
        SAFE[Invoke-SafeCommand]
        LOG[Write-ToolkitLog]
        HTML[ConvertTo-EndpointHtml]
    end
    GDC --> GCD & TCR & BAS & CHS
    GDH --> GDC & GBL & GWU & GIA
    EER --> HTML
    GCD --> SAFE --> LOG
```

## Collection vs. evaluation

```mermaid
sequenceDiagram
    participant U as Caller
    participant S as Get-DeviceComplianceStatus
    participant C as Get-ComplianceData
    participant T as Test-ComplianceRule (pure)
    U->>S: (optional -Facts)
    alt no facts supplied
        S->>C: collect from CIM / BitLocker / Defender / registry
        C-->>S: facts object (null for any source that failed)
    end
    S->>T: facts + baseline
    T-->>S: [Rule, Expected, Actual, Status, Severity]
    S-->>U: results or summary (Compliant, FailedRules, HealthScore)
```

- Each data source is wrapped in `Invoke-SafeCommand`. A missing cmdlet or access-denied error logs a warning and yields `$null`, which evaluates to **Unknown** rather than crashing the report.
- `Test-ComplianceRule` and `ConvertTo-HealthScore` have no side effects, so they're unit-tested with synthetic data.

## Health score

Start at 100 and deduct per rule:

| Severity | Fail | Unknown |
|---|---|---|
| Critical | −30 | −15 |
| High | −15 | −7.5 |
| Medium | −8 | −4 |
| Low | −4 | −2 |

`Get-DeviceHealthReport` also deducts 10 if the system drive has less than 10% free, and 5 if security updates are pending. Ratings: **≥ 90 Healthy**, **≥ 70 Needs attention**, otherwise **At risk**.

## Intune Remediations contract

| Exit code | Meaning |
|---|---|
| `0` | Compliant / remediated |
| `1` | Issue found (detection) or remediation failed |

Scripts write a **single line** to stdout, which Intune shows in the *pre/post-remediation detection output* columns. Remediation scripts log to `%ProgramData%\IntuneEndpointToolkit\Logs`.

## Security principles

- BitLocker recovery passwords are **never** read, logged or returned. Only protector *types* and IDs are used.
- The BitLocker remediation only escrows existing protection. Encryption itself remains the job of the Intune disk encryption policy.
- Reports are HTML-encoded. Exports support `-WhatIf`.
