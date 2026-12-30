param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$FirstName,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$LastName,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [ValidatePattern('^[a-zA-Z0-9._-]+$')]
    [string]$Username,

    [Parameter(Mandatory = $true)]
    [ValidateSet('Admins', 'Management', 'HR', 'IT', 'Marketing', 'Sales', 'Finance', 'Security')]
    [string]$Department,

    [string]$EmailDomain = "example.com",

    [string]$Company = "Northstar",

    [string]$CredentialDirectory = "$env:ProgramData\Northstar\Secure"
)

$ErrorActionPreference = "Stop"

$AccountCreated = $false
$ProvisioningCompleted = $false
$CredentialFile = $null
$TargetGroup = $null

$AuditScript = Join-Path $PSScriptRoot "..\Auditing\Write-NorthstarAudit.ps1"

try {
    # Load audit logging and Active Directory modules
    if (-not (Test-Path $AuditScript)) {
        throw "Audit helper script was not found: $AuditScript"
    }

    . $AuditScript

    Import-Module ActiveDirectory

    # Build employee information
    $UPN = "$Username@$EmailDomain"
    $Email = "$Username@$EmailDomain"
    $DisplayName = "$FirstName $LastName"

    # Determine target OU and security group
    $DomainDN = (Get-ADDomain).DistinguishedName
    $TargetOU = "OU=$Department,OU=Departments,OU=IAM,$DomainDN"
    $TargetGroup = "GG_${Department}_Users"

    # Prevent duplicate accounts
    $ExistingUser = Get-ADUser -Filter {
        SamAccountName -eq $Username -or UserPrincipalName -eq $UPN
    }

    if ($ExistingUser) {
        throw "An account with this username or UPN already exists."
    }

    # Validate target OU and group
    if (-not (Get-ADOrganizationalUnit -Identity $TargetOU -ErrorAction SilentlyContinue)) {
        throw "Target OU does not exist: $TargetOU"
    }

    if (-not (Get-ADGroup -Identity $TargetGroup -ErrorAction SilentlyContinue)) {
        throw "Target security group does not exist: $TargetGroup"
    }

    # Create protected credential directory
    if (-not (Test-Path $CredentialDirectory)) {
        New-Item -Path $CredentialDirectory -ItemType Directory -Force | Out-Null
    }

    # Restrict credential directory access to Administrators and SYSTEM
    & icacls.exe $CredentialDirectory /inheritance:r /grant:r "Administrators:(OI)(CI)F" "SYSTEM:(OI)(CI)F" | Out-Null

    if ($LASTEXITCODE -ne 0) {
        throw "Failed to configure credential directory permissions."
    }

    # Define credential output file
    $CredentialFile = Join-Path $CredentialDirectory "$Username-Initial-Credential.csv"

    if (Test-Path $CredentialFile) {
        throw "Credential file already exists. Refusing to overwrite it."
    }

    # Generate a temporary password using a cryptographic random number generator
    $Characters = "abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789!@#$%^&*"
    $RandomBytes = New-Object byte[] 20

    $RNG = [System.Security.Cryptography.RandomNumberGenerator]::Create()

    try {
        $RNG.GetBytes($RandomBytes)
    }
    finally {
        $RNG.Dispose()
    }

    $RandomPart = -join ($RandomBytes | ForEach-Object {
        $Characters[[int]($_ % $Characters.Length)]
    })

    # Prefix supplies uppercase, lowercase, numeric, and special characters
    $TemporaryPassword = "Qm7!$RandomPart"

    $SecurePassword = ConvertTo-SecureString $TemporaryPassword -AsPlainText -Force

    # Create the Active Directory account
    New-ADUser `
        -Name $DisplayName `
        -GivenName $FirstName `
        -Surname $LastName `
        -DisplayName $DisplayName `
        -SamAccountName $Username `
        -UserPrincipalName $UPN `
        -EmailAddress $Email `
        -Department $Department `
        -Company $Company `
        -Path $TargetOU `
        -AccountPassword $SecurePassword `
        -Enabled $true `
        -ChangePasswordAtLogon $true

    $AccountCreated = $true

    # Save the initial credential in the restricted directory
    [PSCustomObject]@{
        Username          = $Username
        TemporaryPassword = $TemporaryPassword
    } | Export-Csv -Path $CredentialFile -NoTypeInformation -Encoding UTF8

    # Add employee to the department security group
    Add-ADGroupMember -Identity $TargetGroup -Members $Username

    # Verify the resulting account and group membership
    $VerifiedUser = Get-ADUser -Identity $Username -Properties Department, Enabled, MemberOf

    $ExpectedGroupDN = (Get-ADGroup -Identity $TargetGroup).DistinguishedName

    if (-not $VerifiedUser.Enabled) {
        throw "Verification failed: the new account is not enabled."
    }

    if ($VerifiedUser.Department -ne $Department) {
        throw "Verification failed: department does not match."
    }

    if ($VerifiedUser.DistinguishedName -notlike "*$TargetOU") {
        throw "Verification failed: account is not in the expected OU."
    }

    if ($VerifiedUser.MemberOf -notcontains $ExpectedGroupDN) {
        throw "Verification failed: department group membership is missing."
    }

    # Record success only after verification
    Write-NorthstarAudit `
        -Username $Username `
        -Action "JOINER" `
        -PreviousDepartment "" `
        -NewDepartment $Department `
        -Result "SUCCESS" `
        -Details "Employee account created, verified, and added to $TargetGroup."

    $ProvisioningCompleted = $true

    Write-Host ""
    Write-Host "JOINER AUTOMATION SUCCESSFUL" -ForegroundColor Green
    Write-Host "Employee: $Username"
    Write-Host "Department: $Department"
    Write-Host "Target OU: $TargetOU"
    Write-Host "Security Group: $TargetGroup"
    Write-Host "Credential File: $CredentialFile"
    Write-Host "Password Change Required: Yes"
}
catch {
    $FailureMessage = $_.Exception.Message

    # Safety rollback: disable an account if provisioning did not complete
    if ($AccountCreated -and -not $ProvisioningCompleted) {
        try {
            $CurrentUser = Get-ADUser -Identity $Username -Properties MemberOf

            # Remove department group membership if it was partially assigned
            if ($TargetGroup) {
                $ExpectedGroup = Get-ADGroup -Identity $TargetGroup -ErrorAction SilentlyContinue

                if ($ExpectedGroup -and $CurrentUser.MemberOf -contains $ExpectedGroup.DistinguishedName) {
                    Remove-ADGroupMember -Identity $TargetGroup -Members $Username -Confirm:$false
                }
            }

            Disable-ADAccount -Identity $Username

            Write-Warning "Safety rollback: the incomplete account was disabled."
        }
        catch {
            Write-Warning "Rollback could not be completed automatically: $($_.Exception.Message)"
        }
    }

    # Record failure in the audit log
    try {
        Write-NorthstarAudit `
            -Username $Username `
            -Action "JOINER" `
            -PreviousDepartment "" `
            -NewDepartment $Department `
            -Result "FAILED" `
            -Details $FailureMessage
    }
    catch {
        Write-Warning "Failure audit could not be written: $($_.Exception.Message)"
    }

    Write-Host ""
    Write-Host "JOINER AUTOMATION FAILED" -ForegroundColor Red
    Write-Host "Reason: $FailureMessage"

    throw
}