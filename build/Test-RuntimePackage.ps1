#Requires -Version 7.4
# Check the actual framework-dependent package, including embedded hosts in a VSIX.
param(
    [Parameter(Mandatory)] [string] $Archive,
    [Parameter(Mandatory)] [string] $Assets,
    [Parameter(Mandatory)] [string] $Prefix,
    [Parameter(Mandatory)] [string] $Name,
    [string] $Published
)
$ErrorActionPreference = 'Stop'
$resolved = (Get-Content -Raw -LiteralPath $Assets | ConvertFrom-Json -AsHashtable).targets['net10.0']
if (!$resolved) { throw 'Expected a net10.0 restore graph' }
$zip = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $Archive).Path)
try {
    function Read-PayloadJson($file) {
        $reader = [IO.StreamReader]::new($zip.GetEntry("$Prefix$file").Open())
        try { $reader.ReadToEnd() | ConvertFrom-Json -AsHashtable } finally { $reader.Dispose() }
    }
    $entries = @($zip.Entries | Where-Object Name)
    if ($entries.FullName -match '(^/|\\|(^|/)\.\.(/|$)|(^|/)(\.env|\.git|appsettings\.Development\.json)(/|$)|\.(pfx|pem|sqlite|bak|trx|vsix|nupkg)$)') {
        throw 'Unexpected path or private file in package'
    }
    if ($entries | Group-Object FullName | Where-Object Count -gt 1) { throw 'Duplicate package entry' }
    $runtime = (Read-PayloadJson "$Name.runtimeconfig.json").runtimeOptions
    if ($runtime.tfm -ne 'net10.0' -or $runtime.framework.name -ne 'Microsoft.NETCore.App' -or
        [version]$runtime.framework.version -lt [version]'10.0.16') { throw 'Unsupported runtime floor' }
    $deps = Read-PayloadJson "$Name.deps.json"
    $packages = @($deps.libraries.Keys | Where-Object { $deps.libraries[$_].type -eq 'package' })
    if (!$packages.Count) { throw 'Empty dependency manifest' }
    foreach ($id in $packages) {
        if (!$resolved.Contains($id)) { throw "Package outside audited graph: $id" }
        if ($id -match '^System.Text.Json/(.+)$' -and [version]$Matches[1] -lt [version]'10.0.16') { throw $id }
        if ($id -match '^System.Text.RegularExpressions/(.+)$' -and [version]$Matches[1] -lt [version]'4.3.1') { throw $id }
    }
    $payload = @($entries | Where-Object { $_.FullName.StartsWith($Prefix, [StringComparison]::Ordinal) })
    if ($entries.FullName -match '/(System.Text.(Json|RegularExpressions)|Microsoft.Data.Sql.*|Azure\..*|SQLitePCLRaw.*|FLC.PackageManagement|Microsoft.Health.Fhir.TemplateManagement)\.dll$') {
        throw 'Unexpected platform or adapter DLL'
    }
    if (!$zip.GetEntry("${Prefix}Microsoft.Health.Fhir.Liquid.Converter.dll")) { throw 'Missing Engine assembly' }
    if ($Published) {
        $root = (Resolve-Path -LiteralPath $Published).Path
        $files = @(Get-ChildItem -LiteralPath $root -File -Recurse)
        $runtimeFiles = @($payload | Where-Object FullName -ne "${Prefix}DotnetToolSettings.xml")
        if ($files.Count -ne $runtimeFiles.Count) { throw "Unexpected file count in $Prefix" }
        foreach ($file in $files) {
            $relative = [IO.Path]::GetRelativePath($root, $file.FullName).Replace('\','/')
            $stream = $zip.GetEntry("$Prefix$relative").Open()
            try {
                if ((Get-FileHash -InputStream $stream).Hash -ne (Get-FileHash -LiteralPath $file.FullName).Hash) {
                    throw "Mismatched bytes for $relative"
                }
            } finally { $stream.Dispose() }
        }
    }
    Write-Output "Verified $($payload.Count) files and $($packages.Count) package identities in $Prefix"
} finally { $zip.Dispose() }
