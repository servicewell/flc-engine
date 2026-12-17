# Run against a fresh framework-dependent Release publish directory.
[CmdletBinding()]
param([Parameter(Mandatory)] [string] $PublishDirectory)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$root = (Resolve-Path -LiteralPath $PublishDirectory).Path
$name = 'Microsoft.Health.Fhir.Liquid.Converter.Tool'
$tool = Join-Path $root "$name.dll"
$manifest = Get-Content -Raw -LiteralPath (Join-Path $root "$name.deps.json") | ConvertFrom-Json
$forbidden = '(^|[\\/])((Microsoft\.)?(Data\.Sql(Client|ite)|SqlServer|Azure)|Dapper|SQLitePCLRaw|(?:lib)?e_sqlite3|FLC\.PackageManagement|Microsoft\.Health\.Fhir\.TemplateManagement|oras[._-])|\.sql$'
$files = Get-ChildItem -LiteralPath $root -Recurse -File
$unexpected = (@($manifest.libraries.PSObject.Properties.Name) + @($files.Name)) -match $forbidden
if ($unexpected) { throw "Unexpected runtime assets: $unexpected" }

$parent = (Get-Item -LiteralPath ([IO.Path]::GetTempPath())).FullName
$work = New-Item -ItemType Directory -Path (Join-Path $parent ([Guid]::NewGuid().ToString()))
Push-Location -LiteralPath $work.FullName
try {
    $help = (& dotnet $tool --help 2>&1 | Out-String)
    if ($LASTEXITCODE -ne 0 -or $help -notmatch '\bconvert\b') { throw $help }
    foreach ($verb in 'import-package','list-packages','validate-package','flc-convert','pull','push') {
        if ($help -match "\b$verb\b") { throw "Still advertised: $verb" }
        $errorText = (& dotnet $tool $verb 2>&1 | Out-String)
        if ($LASTEXITCODE -eq 0 -or $errorText -notmatch 'not recognized') { throw "Unexpected response for $verb. $errorText" }
    }

    $null = New-Item -ItemType Directory -Path templates,inputs,results
    '{"type":"json"}' | Set-Content templates/metadata.json -Encoding ascii
    '{"resourceType":"Patient","id":"{{ msg.key }}","active":false}' | Set-Content templates/patient.liquid -Encoding ascii
    '{"key":"synthetic"}' | Set-Content inputs/example.json -Encoding ascii
    & dotnet $tool convert -d templates -r patient -n inputs/example.json -f results/one.json --RawOutputOnly true
    if ($LASTEXITCODE -ne 0) { throw 'Single conversion failed' }
    $patient = Get-Content -Raw results/one.json | ConvertFrom-Json
    if ($patient.id -ne 'synthetic' -or $patient.active -ne $false) { throw 'Unexpected Patient' }
    & dotnet $tool convert -d templates -r patient -n inputs/example.json -f results/one.xml -s xml --RawOutputOnly true
    if ($LASTEXITCODE -ne 0 -or ([xml](Get-Content -Raw results/one.xml)).Patient.id.value -ne 'synthetic') {
        throw 'XML conversion failed'
    }
    & dotnet $tool convert -d templates -r patient -i inputs -o results/batch --RawOutputOnly true
    $batch = @(Get-ChildItem results/batch -File)
    if ($LASTEXITCODE -ne 0 -or $batch.Count -ne 1 -or (Get-Content -Raw $batch[0].FullName | ConvertFrom-Json).id -ne 'synthetic') {
        throw 'Batch conversion failed'
    }
    $extra = Get-ChildItem -Force | Where-Object Name -NotIn 'templates','inputs','results'
    if ($extra) { throw "Unexpected state created: $extra" }
    Write-Output 'PASS standard CLI runtime, removed verbs, single JSON/XML and batch conversion'
}
finally {
    Pop-Location
    # Delete only the unique directory allocated by this invocation.
    if ($work.Parent.FullName -eq [IO.Path]::TrimEndingDirectorySeparator($parent)) {
        Remove-Item -LiteralPath $work.FullName -Recurse -Force
    }
}
