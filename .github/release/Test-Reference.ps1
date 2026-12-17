#Requires -Version 7.4
param([Parameter(Mandatory)][string] $Trx, [Parameter(Mandatory)][int] $ExitCode)
$ErrorActionPreference = 'Stop'

# xUnit 2.4 escapes Windows separators before truncating string arguments.
# The reviewed list uses full paths. Compare the platform's exact rendered names.
function Get-DisplayName([string] $Test) {
    [regex]::Replace($Test, '"([^"]*)"', {
        param($match)
        $value = $match.Groups[1].Value
        if ($IsWindows) { $value = $value.Replace('/', '\\') }
        if ($value.Length -gt 50) { return '"' + $value.Substring(0, 50) + '"...' }
        '"' + $value + '"'
    })
}

function Get-Diagnostic([string] $Message) {
    $lines = $Message.Trim() -split '\r?\n'
    if ($lines[0] -ceq 'Assert.Null() Failure' -and $lines[1] -ceq 'Expected: (null)' -and
        $lines[2] -cmatch '^(Actual: +Hl7\.Fhir\.Serialization\.DeserializationFailedException: One or more errors occurred\. \()(.*)\)$') {
        # The parser can report multiple errors at the same position in either order.
        $prefix = $Matches[1]
        [string[]] $errors = $Matches[2] -split '\) \('
        [Array]::Sort($errors, [StringComparer]::Ordinal)
        return $prefix + ($errors -join ') (') + ')'
    }
    # The tokenizer appends the generated payload. Retain the exception, location and reason.
    ($lines[0] -csplit ' at input ', 2)[0]
}

$path = "$PSScriptRoot/reference-baseline.json"
$hash = (Get-FileHash -LiteralPath $path).Hash.ToLowerInvariant()
if ($hash -cne 'dc6021c3b29eb8e6c463d5d1cd14a2013a03c9dd2ea0dcc6638785399cc92ee5') {
    throw 'Baseline changed. Require a separate evidence review.'
}
$baseline = Get-Content -Raw -LiteralPath $path | ConvertFrom-Json
[xml] $report = Get-Content -Raw -LiteralPath $Trx
$run = $report.TestRun
$summary = $run.ResultSummary
$counts = $summary.Counters
$cases = @($run.Results.UnitTestResult)
$failed = @($cases | Where-Object outcome -CEQ Failed)
$passed = @($cases | Where-Object outcome -CEQ Passed)
Write-Output "Reference test exit $ExitCode, $($failed.Count) failed and $($passed.Count) passed"
if ($env:GITHUB_STEP_SUMMARY) {
    $message = "### Reference results — $($failed.Count) failed, $($passed.Count) passed"
    $message += "`n`nRaw TRX attached. Baseline SHA-256 $hash`n`n"
    $message += ($failed.testName | ForEach-Object { "    $_" }) -join "`n"
    Add-Content -LiteralPath $env:GITHUB_STEP_SUMMARY -Value $message
}
if ($ExitCode -ne 1 -or $summary.outcome -cne 'Failed') { throw 'Unexpected runner result' }
$ids = [Collections.Generic.HashSet[guid]]::new()
foreach ($case in $cases) {
    if (!$case.testId -or !$ids.Add([guid]$case.testId)) { throw 'Missing or duplicate reference identity' }
}
$reported = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($info in $summary.RunInfos.RunInfo) {
    if ($info.outcome -cne 'Error' -or
        $info.Text -cnotmatch '^\[xUnit\.net [\d:.]+\]\s+(.+) \[FAIL\]$' -or
        !$reported.Add($Matches[1])) { throw 'Unexpected test runner diagnostic' }
}
if (!$reported.SetEquals([string[]]$failed.testName)) { throw 'Incomplete runner failure log' }
if ($counts.total -cne '2405' -or $counts.executed -cne '2405' -or $counts.passed -cne '2345' -or
    $counts.failed -cne '60' -or $cases.Count -ne $baseline.total -or $passed.Count -ne $baseline.passed -or
    $failed.Count -ne $baseline.failures.Count -or $baseline.failures.Count -ne 60) {
    throw 'Reference coverage or failure count changed'
}
foreach ($attr in $counts.Attributes) {
    if ($attr.Name -notin 'total','executed','passed','failed' -and $attr.Value -cne '0') {
        throw "Unexpected TRX counter $($attr.Name)"
    }
}

# Keep multiplicity. Distinct theory rows can have identical truncated Windows display names.
[string[]] $names = $cases.testName
[Array]::Sort($names, [StringComparer]::Ordinal)
$bytes = [Text.Encoding]::UTF8.GetBytes($names -join "`n")
$digest = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()
$platform = if ($IsWindows) { 'windows' } else { 'unix' }
if ($digest -cne $baseline.inventorySha256.$platform) { throw "Changed reference inventory $digest" }

$expected = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::Ordinal)
foreach ($item in $baseline.failures) { $expected.Add((Get-DisplayName $item.test), $item.diagnostic) }
foreach ($case in $failed) {
    $name = $case.testName
    if (!$expected.ContainsKey($name)) { throw "Unexpected failure $name" }
    if ((Get-Diagnostic $case.Output.ErrorInfo.Message) -cne $expected[$name]) {
        throw "Changed failure diagnostic $name"
    }
    $null = $expected.Remove($name)
}
if ($expected.Count) { throw 'Missing reviewed failures' }

# xUnit's TRX testId includes the full theory arguments, even past the display-name cutoff.
# Bind each ID to its name and outcome. Pin the pre-change #30 reports independently
# of the original baseline file. Windows path separators affect argument serialization.
$identitySha256 = @{
    unix    = 'e55662e89de5b455e67d2ac5c5af977e8d1389bf4719ea9b0aafa9a2575961fc'
    windows = '475debcf7f9f5d621bc49686be8b55b170f4ccbb36734bb3ada5ca4801ca0a22'
}
[string[]] $rows = foreach ($case in $cases) { "$($case.testId) $($case.outcome) $($case.testName)" }
[Array]::Sort($rows, [StringComparer]::Ordinal)
$bytes = [Text.Encoding]::UTF8.GetBytes($rows -join "`n")
$identity = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)).ToLowerInvariant()
if ($identity -cne $identitySha256.$platform) { throw "Changed reference case identity $identity" }
Write-Output "Verified $($rows.Count) reference case identities ($platform) $identity"
Write-Warning '60 inherited failures remain. Only the exact reference comparison passed.'
