
$ErrorActionPreference = "Stop"

Import-Module ActiveDirectory

$Domain = "DC=adlab,DC=local"
$AuditFile = "C:\Northstar\Audit\Northstar-IAM-Audit.csv"

$Passed = 0
$Failed = 0

function Test-Check {
    param(
        [string]$Description,
        [bool]$Condition
    )

    if ($Condition) {
        Write-Host "[PASS] $Description" -ForegroundColor Green
        $script:Passed++
    }
    else {
        Write-Host "[FAIL] $Description" -ForegroundColor Red
        $script:Failed++
    }
}

Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host " NORTHSTAR IAM ENVIRONMENT VALIDATION" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

# 1. Validate original employee population
$OriginalUsers = Get-ADUser -SearchBase "OU=Departments,OU=IAM,$Domain" -Filter *
Test-Check "119 original department employees exist" ($OriginalUsers.Count -eq 119)

# 2. Validate Taylor's final Leaver state
$Taylor = Get-ADUser -Identity "taylor.morgan" -Properties Enabled,Department,DistinguishedName
Test-Check "Taylor account is disabled" ($Taylor.Enabled -eq $false)
Test-Check "Taylor is in Leavers OU" ($Taylor.DistinguishedName -like "*,OU=Leavers,OU=IAM,*")
Test-Check "Taylor Department attribute is HR" ($Taylor.Department -eq "HR")

$TaylorGroups = @(Get-ADPrincipalGroupMembership "taylor.morgan" | Select-Object -ExpandProperty Name)
Test-Check "Taylor has only Domain Users membership" (
    $TaylorGroups.Count -eq 1 -and $TaylorGroups[0] -eq "Domain Users"
)

# 3. Validate Jordan's final Leaver state
$Jordan = Get-ADUser -Identity "jordan.reed" -Properties Enabled,DistinguishedName
Test-Check "Jordan account is disabled" ($Jordan.Enabled -eq $false)
Test-Check "Jordan is in Leavers OU" ($Jordan.DistinguishedName -like "*,OU=Leavers,OU=IAM,*")

$JordanGroups = @(Get-ADPrincipalGroupMembership "jordan.reed" | Select-Object -ExpandProperty Name)
Test-Check "Jordan has only Domain Users membership" (
    $JordanGroups.Count -eq 1 -and $JordanGroups[0] -eq "Domain Users"
)

# 4. Validate department security groups exist
$RequiredGroups = @(
    "GG_Admins_Users",
    "GG_Management_Users",
    "GG_Marketing_Users",
    "GG_IT_Users",
    "GG_HR_Users",
    "GG_Finance_Users",
    "GG_Sales_Users",
    "GG_Security_Users"
)

foreach ($GroupName in $RequiredGroups) {
    $GroupExists = Get-ADGroup -Filter "Name -eq '$GroupName'" -ErrorAction SilentlyContinue
    Test-Check "Security group exists: $GroupName" ($null -ne $GroupExists)
}

# 5. Validate Taylor's audit trail
if (Test-Path $AuditFile) {
    $AuditData = Import-Csv $AuditFile
    $TaylorAudit = @($AuditData | Where-Object { $_.Username -eq "taylor.morgan" })

    foreach ($Action in @("JOINER", "MOVER", "LEAVER")) {
        $SuccessfulEvent = @(
            $TaylorAudit | Where-Object {
                $_.Action -eq $Action -and $_.Result -eq "SUCCESS"
            }
        ).Count -gt 0

        Test-Check "Taylor successful $Action audit event exists" $SuccessfulEvent
    }
}
else {
    Test-Check "Audit log file exists" $false
}

# 6. Final results
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host " VALIDATION SUMMARY" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan

Write-Host "Passed: $Passed" -ForegroundColor Green
Write-Host "Failed: $Failed" -ForegroundColor Red

if ($Failed -eq 0) {
    Write-Host "`nNORTHSTAR ENVIRONMENT VALIDATION PASSED" -ForegroundColor Green
}
else {
    Write-Host "`nNORTHSTAR ENVIRONMENT VALIDATION NEEDS REVIEW" -ForegroundColor Red
}
