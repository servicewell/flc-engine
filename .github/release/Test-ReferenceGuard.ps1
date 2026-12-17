#Requires -Version 7.4
# Exercise rejection paths on copies only. Never edit the original TRX.
param([Parameter(Mandatory)][string] $Trx)
$ErrorActionPreference = 'Stop'
$raw = [IO.File]::ReadAllText((Resolve-Path -LiteralPath $Trx).Path)
[xml] $report = $raw
$cases = $report.TestRun.Results.UnitTestResult
$passed = @($cases | Where-Object outcome -CEQ Passed)
$copy = [IO.Path]::GetTempFileName()
$summary = $env:GITHUB_STEP_SUMMARY
function Assert-Rejection([string] $Reason, [string] $Modified, [int] $Code = 1) {
    if ($Code -eq 1 -and $raw -ceq $Modified) { throw "Mutation did not apply for $Reason" }
    [IO.File]::WriteAllText($copy, $Modified)
    try { & "$PSScriptRoot/Test-Reference.ps1" -Trx $copy -ExitCode $Code | Out-Null }
    catch {
        if ($_.Exception.Message -notlike "$Reason*") { throw }
        Write-Output "Rejected $Reason"
        return
    }
    throw "Accepted $Reason"
}
try {
    $env:GITHUB_STEP_SUMMARY = $null
    Assert-Rejection 'Unexpected runner result' $raw 0
    Assert-Rejection 'Unexpected runner result' $raw 2
    Assert-Rejection 'Reference coverage' ($raw.Replace('total="2405"', 'total="2404"'))
    Assert-Rejection 'Reference coverage' ($raw.Replace('outcome="Passed"', 'outcome="NotExecuted"'))
    Assert-Rejection 'Missing or duplicate' ($raw.Replace($passed[0].testId, $passed[1].testId))
    $passed[0].testName = 'replacement'
    Assert-Rejection 'Changed reference inventory' $report.OuterXml
    [xml] $report = $raw
    Assert-Rejection 'Changed failure diagnostic' ($raw.Replace('Assert.Null() Failure', 'Unrelated failure'))
    # Swap a failing and a passing test in the report, including the xUnit log, with identical totals.
    $cases = $report.TestRun.Results.UnitTestResult
    $first = ($cases | Where-Object outcome -CEQ Failed)[0]
    $other = ($cases | Where-Object outcome -CEQ Passed | Where-Object { $_.testName -notlike '*...*' })[0]
    $name = $first.testName
    $first.testName = $other.testName
    $other.testName = $name
    foreach ($info in $report.TestRun.ResultSummary.RunInfos.RunInfo) {
        $info.Text = $info.Text.Replace($name, $first.testName)
    }
    Assert-Rejection 'Unexpected failure' $report.OuterXml
} finally {
    $env:GITHUB_STEP_SUMMARY = $summary
    [IO.File]::Delete($copy)
}
