$ErrorActionPreference = "Stop"

$AuditFile = "C:\Northstar\Audit\Northstar-IAM-Audit.csv"
$ReportFile = "C:\Northstar\Audit\Northstar-IAM-Summary-Report.csv"

try {
    # Verify audit file exists
    if (-not (Test-Path $AuditFile)) {
        throw "Audit log file not found."
    }

    # Import audit records
    $AuditData = Import-Csv $AuditFile

    # Generate summary
    $Summary = $AuditData |
        Group-Object Action |
        ForEach-Object {
            [PSCustomObject]@{
                Action = $_.Name
                TotalEvents = $_.Count
                SuccessfulEvents = @($_.Group | Where-Object { $_.Result -eq "SUCCESS" }).Count
                FailedEvents = @($_.Group | Where-Object { $_.Result -eq "FAILED" }).Count
            }
        }

    # Export report
    $Summary | Export-Csv $ReportFile -NoTypeInformation

    Write-Host "NORTHSTAR IAM AUDIT REPORT GENERATED" -ForegroundColor Green
    $Summary | Format-Table -AutoSize
    Write-Host "Report saved to: $ReportFile"
}
catch {
    Write-Host "AUDIT REPORT GENERATION FAILED" -ForegroundColor Red
    Write-Host $_.Exception.Message
}