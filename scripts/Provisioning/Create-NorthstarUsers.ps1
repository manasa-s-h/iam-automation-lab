
Import-Module ActiveDirectory
$ErrorActionPreference = "Stop"

$CsvPath = "C:\Northstar\northstar_employee_import.csv"
$SecureFolder = "C:\Northstar\Secure"
$CredentialFile = Join-Path $SecureFolder "Northstar-TemporaryCredentials.csv"
$ResultsFile = "C:\Northstar\Provisioning-Results.csv"

# Load and validate employee data
$Employees = @(Import-Csv $CsvPath)

if ($Employees.Count -ne 119) {
    throw "Expected 119 employees. Found $($Employees.Count). Stopping."
}

if (Test-Path $CredentialFile) {
    throw "Credential report already exists. Stopping."
}

$RequiredFields = @("DisplayName","username","email","UPN","OU","company","department")

foreach ($Field in $RequiredFields) {
    if ($Field -notin $Employees[0].PSObject.Properties.Name) {
        throw "Missing CSV column: $Field"
    }
}

foreach ($Employee in $Employees) {
    foreach ($Field in $RequiredFields) {
        if ([string]::IsNullOrWhiteSpace($Employee.$Field)) {
            throw "Missing $Field for $($Employee.username). Stopping."
        }
    }

    Get-ADOrganizationalUnit -Identity $Employee.OU -ErrorAction Stop | Out-Null
}

if (($Employees | Group-Object username | Where-Object Count -gt 1) -or
    ($Employees | Group-Object UPN | Where-Object Count -gt 1)) {
    throw "Duplicate usernames or UPNs found."
}

# Check for existing AD account conflicts
foreach ($Employee in $Employees) {
    $Existing = Get-ADUser -Filter "SamAccountName -eq '$($Employee.username)' -or UserPrincipalName -eq '$($Employee.UPN)'"

    if ($Existing) {
        throw "Existing account conflict: $($Employee.username)"
    }
}

# Generate cryptographically random passwords
$RNG = [System.Security.Cryptography.RandomNumberGenerator]::Create()

function Get-CryptoIndex {
    param([int]$Max)

    $Bytes = New-Object byte[] 4
    $RNG.GetBytes($Bytes)
    return ([BitConverter]::ToUInt32($Bytes, 0) % $Max)
}

function New-TemporaryPassword {
    $Upper = "ABCDEFGHJKLMNPQRSTUVWXYZ"
    $Lower = "abcdefghijkmnopqrstuvwxyz"
    $Digits = "23456789"
    $Special = "!@#$%&*?-_"
    $All = $Upper + $Lower + $Digits + $Special

    $Characters = @(
        $Upper[(Get-CryptoIndex $Upper.Length)]
        $Lower[(Get-CryptoIndex $Lower.Length)]
        $Digits[(Get-CryptoIndex $Digits.Length)]
        $Special[(Get-CryptoIndex $Special.Length)]
    )

    while ($Characters.Count -lt 16) {
        $Characters += $All[(Get-CryptoIndex $All.Length)]
    }

    for ($i = $Characters.Count - 1; $i -gt 0; $i--) {
        $j = Get-CryptoIndex ($i + 1)
        $Temp = $Characters[$i]
        $Characters[$i] = $Characters[$j]
        $Characters[$j] = $Temp
    }

    return -join $Characters
}

try {
    # Generate all credentials and enforce uniqueness
    $UsedPasswords = [System.Collections.Generic.HashSet[string]]::new()
    $Credentials = @()

    foreach ($Employee in $Employees) {
        do {
            $Password = New-TemporaryPassword
        } while (-not $UsedPasswords.Add($Password))

        $Credentials += [PSCustomObject]@{
            DisplayName = $Employee.DisplayName
            Username = $Employee.username
            TemporaryPassword = $Password
            UPN = $Employee.UPN
        }
    }

    # Save credentials before creating any accounts
    $TempCredentialFile = Join-Path $SecureFolder "Northstar-TemporaryCredentials.tmp"

    $Credentials | Export-Csv $TempCredentialFile -NoTypeInformation
    Move-Item $TempCredentialFile $CredentialFile

    Write-Host "Credential report saved successfully." -ForegroundColor Green

    # Create Active Directory accounts
    $Results = @()
    $SuccessCount = 0
    $FailureCount = 0

    foreach ($Employee in $Employees) {
        try {
            $Credential = $Credentials | Where-Object Username -eq $Employee.username
            $SecurePassword = ConvertTo-SecureString $Credential.TemporaryPassword -AsPlainText -Force

            New-ADUser `
                -Name $Employee.DisplayName `
                -DisplayName $Employee.DisplayName `
                -SamAccountName $Employee.username `
                -UserPrincipalName $Employee.UPN `
                -EmailAddress $Employee.email `
                -Department $Employee.department `
                -Company $Employee.company `
                -Path $Employee.OU `
                -AccountPassword $SecurePassword `
                -Enabled $true `
                -ChangePasswordAtLogon $true `
                -ErrorAction Stop

            $SuccessCount++

            $Results += [PSCustomObject]@{
                Username = $Employee.username
                Status = "Created"
                Details = "Account created successfully"
            }

            Write-Host "Created: $($Employee.username)" -ForegroundColor Green
        }
        catch {
            $FailureCount++

            $Results += [PSCustomObject]@{
                Username = $Employee.username
                Status = "Failed"
                Details = $_.Exception.Message
            }

            Write-Warning "Failed: $($Employee.username)"
        }
    }

    $Results | Export-Csv $ResultsFile -NoTypeInformation

    Write-Host ""
    Write-Host "Provisioning completed." -ForegroundColor Cyan
    Write-Host "Successful: $SuccessCount"
    Write-Host "Failed: $FailureCount"
    Write-Host "Credential report: $CredentialFile"
    Write-Host "Results report: $ResultsFile"
}
finally {
    $RNG.Dispose()
}
