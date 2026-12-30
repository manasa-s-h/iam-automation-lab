# Northstar – Project Architecture

## 1. Overview

Northstar is a fictional enterprise Active Directory IAM automation environment built in the `adlab.local` domain.

The architecture demonstrates how employee identities are organized, provisioned, transferred, deprovisioned, and audited through PowerShell automation.

## 2. Active Directory Architecture

The lab uses an IAM organizational structure with department-specific organizational units.

Conceptual structure:

```text
adlab.local
└── IAM
    ├── Departments
    │   ├── IT
    │   ├── HR
    │   ├── Marketing
    │   ├── Sales
    │   ├── Finance
    │   └── Security
    └── Leavers
```

Additional organizational units, including Admins and Management, support the lab's identity organization.

Employee accounts are placed in the appropriate department OU. Deprovisioned accounts are moved to the Leavers OU.

## 3. Security Group Architecture

Department-based security groups are used to represent department access.

Examples:

- `GG_IT_Users`
- `GG_HR_Users`

The Joiner workflow assigns the appropriate department group during provisioning.

The Mover workflow adds the destination department group and removes the previous department group after the transfer.

The Leaver workflow removes department-specific group memberships while preserving the default Domain Users membership.

## 4. IAM Lifecycle Architecture

Northstar implements three primary lifecycle workflows.

### Joiner

```text
Employee Information
        |
        v
Validate Input
        |
        v
Check Duplicate Account
        |
        v
Generate Initial Password
        |
        v
Create AD Account
        |
        v
Assign Department Group
        |
        v
Verify Account and Access
        |
        v
Write Audit Record
```

### Mover

```text
Employee Transfer Request
        |
        v
Validate Employee and Department
        |
        v
Validate Destination OU and Group
        |
        v
Assign New Department Group
        |
        v
Update Department and Move OU
        |
        v
Remove Previous Department Group
        |
        v
Verify Final State
        |
        v
Write Audit Record
```

### Leaver

```text
Employee Offboarding
        |
        v
Validate Employee Account
        |
        v
Disable AD Account
        |
        v
Remove Department Group Memberships
        |
        v
Move Account to Leavers OU
        |
        v
Verify Disabled Account and Access Removal
        |
        v
Write Audit Record
```

## 5. PowerShell Script Organization

| Directory | Responsibility |
|---|---|
| `scripts/Joiner/` | Employee onboarding |
| `scripts/Mover/` | Department transfers |
| `scripts/Leaver/` | Employee offboarding |
| `scripts/Auditing/` | Audit logging and reporting |
| `scripts/Provisioning/` | Initial lab user provisioning |
| `scripts/Validation/` | Environment validation |

The lifecycle scripts use reusable audit functionality from the Auditing directory.

## 6. Audit Architecture

IAM lifecycle operations generate audit records containing:

- Timestamp
- Username
- Action
- Previous department
- New department
- Result
- Execution details

The audit records support operational troubleshooting and demonstrate accountability for identity changes.

## 7. Security Controls

The lab demonstrates the following security practices:

- Duplicate account validation.
- Department-specific group assignment.
- Account status verification.
- Password change at first sign-in.
- Restricted access to initial credential storage.
- Removal of obsolete department group membership.
- Account disabling during offboarding.
- Post-execution validation.
- Audit logging of successful and failed operations.

## 8. Architecture Summary

Northstar demonstrates a structured Active Directory IAM architecture in which employee identity lifecycle changes are automated through reusable PowerShell scripts, department-based security groups, organizational unit management, verification, and audit logging.