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
    # Actual xUnit IDs for the CCD parser theory with the long Patient-and-Provider-Organization
    # path ending in CDAR2.1.ccda vs CDAR2.2.ccda. Only the hidden suffix differs.
    if ($IsWindows) {
        $original = 'a2e28768-531a-44a8-42bf-5c34d712e04b'
        $changed = '6e175098-a556-2a00-6544-ad8a3333c928'
    } else {
        $original = '44418bfb-ce0d-723d-5099-86d714b4913e'
        $changed = 'd30d9562-4f9a-e68a-8110-2b7b03786958'
    }
    if ($cases.testId -cnotcontains $original -or $cases.testId -ccontains $changed) {
        throw 'Unexpected long-argument fixture'
    }
    Assert-Rejection 'Changed reference case identity' ($raw.Replace($original, $changed))
    # The same set of IDs is insufficient if an ID moves to a different case.
    $swapped = $raw.Replace($original, '__swap__').Replace($passed[0].testId, $original).Replace('__swap__', $passed[0].testId)
    Assert-Rejection 'Changed reference case identity' $swapped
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
