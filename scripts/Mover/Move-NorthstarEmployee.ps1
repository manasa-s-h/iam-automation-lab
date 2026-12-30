
. "C:\Northstar\Write-NorthstarAudit.ps1"
Import-Module ActiveDirectory

$ErrorActionPreference = "Stop"

# Employee information
$Username = "rcasady"
$SourceDepartment = "IT"
$TargetDepartment = "HR"

# Organizational Units
$TargetOU = "OU=HR,OU=Departments,OU=IAM,DC=adlab,DC=local"
$LeaversOU = "OU=Leavers,OU=IAM,DC=adlab,DC=local"

# Security groups
$OldGroup = "GG_IT_Users"
$NewGroup = "GG_HR_Users"

try {
    # Find employee
    $User = Get-ADUser -Identity $Username `
        -Properties Department,DistinguishedName,Enabled

    # Safety checks
    if (-not $User.Enabled) {
        throw "Employee account is disabled. Mover operation blocked."
    }

    if ($User.DistinguishedName -like "*,OU=Leavers,*") {
        throw "Employee is in the Leavers OU. Mover operation blocked."
    }

    if ($User.Department -ne $SourceDepartment) {
        throw "Employee is not currently in the expected IT department."
    }

    # Validate destination OU and groups
    Get-ADOrganizationalUnit -Identity $TargetOU | Out-Null
    Get-ADOrganizationalUnit -Identity $LeaversOU | Out-Null
    Get-ADGroup -Identity $OldGroup | Out-Null
    Get-ADGroup -Identity $NewGroup | Out-Null

    # Validate old group membership
    $OldMembership = Get-ADGroupMember -Identity $OldGroup |
        Where-Object { $_.SamAccountName -eq $Username }

    if (-not $OldMembership) {
        throw "Employee is not a member of the expected IT group."
    }

    # Add new department group first
    Add-ADGroupMember -Identity $NewGroup -Members $Username

    # Update department
    Set-ADUser -Identity $Username -Department $TargetDepartment

    # Move employee to HR OU
    Move-ADObject -Identity $User.DistinguishedName `
        -TargetPath $TargetOU

    # Remove old department group
    Remove-ADGroupMember -Identity $OldGroup `
        -Members $Username -Confirm:$false

    # Verify final state
    $UpdatedUser = Get-ADUser -Identity $Username `
        -Properties Department,DistinguishedName,Enabled

    $NewMembership = Get-ADGroupMember -Identity $NewGroup |
        Where-Object { $_.SamAccountName -eq $Username }

    $OldMembershipAfter = Get-ADGroupMember -Identity $OldGroup |
        Where-Object { $_.SamAccountName -eq $Username }

    if (-not $UpdatedUser.Enabled) {
        throw "Final verification failed: account is disabled."
    }

    if ($UpdatedUser.Department -ne $TargetDepartment) {
        throw "Final verification failed: incorrect department."
    }

    if ($UpdatedUser.DistinguishedName -notlike "*,OU=HR,OU=Departments,OU=IAM,*") {
        throw "Final verification failed: incorrect OU."
    }

    if (-not $NewMembership) {
        throw "Final verification failed: HR group membership missing."
    }

    if ($OldMembershipAfter) {
        throw "Final verification failed: IT group membership still exists."
    }

    Write-NorthstarAudit -Username $Username `
        -Action "MOVER" `
        -PreviousDepartment $SourceDepartment `
        -NewDepartment $TargetDepartment `
        -Result "SUCCESS" `
        -Details "Department, OU and security group updated and verified"

    Write-Host "MOVER AUTOMATION SUCCESSFUL" -ForegroundColor Green
    Write-Host "Employee: $Username"
    Write-Host "Department: $($UpdatedUser.Department)"
    Write-Host "Location: $($UpdatedUser.DistinguishedName)"
}
catch {
    $FailureMessage = $_.Exception.Message

    try {
        Write-NorthstarAudit -Username $Username `
            -Action "MOVER" `
            -PreviousDepartment $SourceDepartment `
            -NewDepartment $TargetDepartment `
            -Result "FAILED" `
            -Details $FailureMessage
    }
    catch {
        Write-Host "WARNING: Audit logging failed." -ForegroundColor Yellow
    }

    Write-Host "MOVER AUTOMATION FAILED" -ForegroundColor Red
    Write-Host $FailureMessage
}
