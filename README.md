# Active Directory IAM Automation Lab

## Project Overview

IAM Automation Lab is an enterprise Active Directory Identity and Access Management (IAM) automation lab built using Windows Server, Active Directory Domain Services, and PowerShell.

The project demonstrates how enterprise IAM teams automate employee identity lifecycle operations while enforcing access controls, validating account changes, and maintaining audit records.

**Lab domain:** `adlab.local`

## Project Objectives

- Automate employee onboarding, transfers, and offboarding.
- Apply department-based Organizational Unit (OU) placement.
- Manage security group memberships based on employee departments.
- Generate secure initial passwords and require password changes at first sign-in.
- Validate account changes after automation.
- Record IAM lifecycle activities in centralized audit logs.

## Bulk User Provisioning

**Script:** `scripts/Provisioning/Create-NorthstarUsers.ps1`

**Input file:** `sample-data/sample-employees.csv`

Developed a CSV-driven PowerShell automation script to perform bulk Active Directory user provisioning.

The automation:

- Reads employee information from a CSV input file.
- Processes employee records in bulk.
- Creates Active Directory user accounts.
- Places users in the appropriate department Organizational Units (OUs).
- Generates random initial passwords for provisioned accounts.
- Requires users to change their passwords at first sign-in.
- Assigns department-based security group memberships.
- Exports generated initial credentials to a separate restricted file.
- Supports validation of account creation and provisioning results.

**Lab execution:** Successfully provisioned 119 employee accounts using the bulk provisioning script.

The generated credential file is maintained separately with restricted access and is not included in the public GitHub repository.

## IAM Lifecycle Automation

### 1. Joiner - Employee Provisioning

**Script:** `scripts/Joiner/New-NorthstarEmployee.ps1`

Automates new employee onboarding by:

- Validating required employee information.
- Checking for duplicate Active Directory accounts.
- Creating accounts in the appropriate department OU.
- Generating an initial password.
- Requiring a password change at first sign-in.
- Assigning the appropriate department security group.
- Verifying account creation and group membership.
- Recording the result in the audit log.

### 2. Mover - Department Transfer

**Script:** `scripts/Mover/Move-NorthstarEmployee.ps1`

Automates employee department transfers by:

- Validating the employee's current account status and department.
- Identifying the source and destination OUs.
- Assigning the destination department security group.
- Updating department information.
- Moving the account to the appropriate OU.
- Removing the previous department group.
- Verifying the final account state.
- Recording the transfer in the audit log.

### 3. Leaver - Employee Deprovisioning

**Script:** `scripts/Leaver/Disable-NorthstarEmployee.ps1`

Automates employee offboarding by:

- Validating the employee account and department.
- Disabling the Active Directory account.
- Removing department-specific group memberships.
- Moving the account to the Leavers OU.
- Preserving the account for audit and retention purposes.
- Verifying the final account state.
- Recording the offboarding result.

## Audit and Reporting

The auditing scripts are located in `scripts/Auditing/`.

They provide:

- Timestamped IAM activity records.
- Employee username and lifecycle action.
- Previous and new department information.
- Success or failure status.
- Additional execution details.
- Audit report generation.

## Project Structure

```text
IAM-Automation-Lab/
|-- docs/
|-- reports/
|   `-- sample-audit-summary.csv
|-- sample-data/
|   `-- sample-employees.csv
|-- scripts/
|   |-- Auditing/
|   |-- Joiner/
|   |-- Leaver/
|   |-- Mover/
|   |-- Provisioning/
|   `-- Validation/
`-- README.md

```

## Technology Stack

- Windows Server
- Active Directory Domain Services
- PowerShell
- Active Directory Users and Computers
- Organizational Units (OUs)
- Active Directory Security Groups
- CSV-based input and reporting
- NTFS permissions and access control
- Git and GitHub

## Testing and Validation

The project includes end-to-end lab testing of the three primary IAM lifecycle workflows:

| Workflow | Validation |
|---|---|
| Joiner | Account created, enabled, correctly placed, and assigned to department group |
| Mover | Department and OU updated, new group assigned, previous group removed |
| Leaver | Account disabled, department groups removed, account moved to Leavers OU |
| Auditing | Lifecycle actions recorded with success or failure status |

All three primary lifecycle automations have been successfully tested in the IAM Automation Lab environment.

## Security Considerations

This is a controlled demonstration environment, not a production deployment.

- Initial credentials are stored in a restricted lab directory.
- Credential files are excluded from Git tracking.
- Backup scripts and real audit data are excluded from the public repository.
- Production implementations should use an enterprise secrets vault and approved credential-delivery mechanisms.
- Production deployments should include additional approval workflows, privileged access controls, monitoring, and change management.

## Learning Outcomes

This project demonstrates practical IAM engineering skills in:

- Active Directory administration.
- Joiner-Mover-Leaver (JML) automation.
- PowerShell scripting.
- Identity provisioning and deprovisioning.
- Role and group-based access management.
- Account lifecycle validation.
- IAM auditing and reporting.
- Security-conscious automation design.

## Disclaimer

IAM Automation Lab is a fictional enterprise lab for demonstration purposes. All employee identities and organizational information are fictional.