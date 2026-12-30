
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$Username,

    [string]$ExpectedDepartment = "HR"
)

$ErrorActionPreference = "Stop"

# Load the Northstar audit function from the GitHub-Ready folder
$AuditScript = Join-Path $PSScriptRoot "..\Auditing\Write-NorthstarAudit.ps1"

if (-not (Test-Path $AuditScript)) {
    throw "Northstar audit helper not found: $AuditScript"
}

. $AuditScript

Import-Module ActiveDirectory

# Destination OU
$TargetOU = "OU=Leavers,OU=IAM,DC=adlab,DC=local"

try {
    # Validate employee
    $User = Get-ADUser -Identity $Username -Properties Department, DistinguishedName, Enabled

    if (-not $User.Enabled) {
        throw "Employee account is already disabled."
    }

    if ($User.Department -ne $ExpectedDepartment) {
        throw "Employee is not in the expected $ExpectedDepartment department."
    }

    if ($User.DistinguishedName -like "*,OU=Leavers,*") {
        throw "Employee is already in the Leavers OU."
    }

    # Validate destination OU
    Get-ADOrganizationalUnit -Identity $TargetOU | Out-Null

    # Disable account
    Disable-ADAccount -Identity $Username

    # Remove security-group memberships except Domain Users
    $Groups = Get-ADPrincipalGroupMembership -Identity $Username

    foreach ($Group in $Groups) {
        if ($Group.Name -ne "Domain Users") {
            Remove-ADGroupMember -Identity $Group -Members $Username -Confirm:$false
        }
    }

    # Move account to Leavers OU
    Move-ADObject -Identity $User.DistinguishedName -TargetPath $TargetOU

    # Verify final state
    $UpdatedUser = Get-ADUser -Identity $Username -Properties Enabled, Department, DistinguishedName

    if ($UpdatedUser.Enabled) {
        throw "Verification failed: account is still enabled."
    }

    if ($UpdatedUser.DistinguishedName -notlike "*,OU=Leavers,OU=IAM,*") {
        throw "Verification failed: account was not moved to the Leavers OU."
    }

    $RemainingGroups = Get-ADPrincipalGroupMembership -Identity $Username |
        Where-Object { $_.Name -ne "Domain Users" }

    if ($RemainingGroups) {
        throw "Verification failed: security-group memberships remain."
    }

    # Log success only after verification
    Write-NorthstarAudit -Username $Username -Action "LEAVER" -PreviousDepartment $ExpectedDepartment -NewDepartment "Leavers" -Result "SUCCESS" -Details "Account disabled, security-group access removed, and account moved to Leavers OU. Final state verified."

    Write-Host "LEAVER AUTOMATION SUCCESSFUL" -ForegroundColor Green
    Write-Host "Employee: $Username"
    Write-Host "Account Enabled: $($UpdatedUser.Enabled)"
    Write-Host "Department: $($UpdatedUser.Department)"
    Write-Host "Location: $($UpdatedUser.DistinguishedName)"
    Write-Host "Remaining Department Groups: None"
    Write-Host "Account preserved for audit and retention."
}
catch {
    $FailureMessage = $_.Exception.Message

    try {
        Write-NorthstarAudit -Username $Username -Action "LEAVER" -PreviousDepartment $ExpectedDepartment -NewDepartment "Leavers" -Result "FAILED" -Details $FailureMessage
    }
    catch {
        Write-Host "WARNING: Failure could not be written to the audit log." -ForegroundColor Yellow
    }

    Write-Host "LEAVER AUTOMATION FAILED" -ForegroundColor Red
    Write-Host $FailureMessage
    Write-Host "Review account status and group memberships before retrying."
}
