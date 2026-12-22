#Requires -Version 7.4
param([Parameter(Mandatory)][ValidateSet('engine','cli')][string] $Product,
      [Parameter(Mandatory)][string] $Archive)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

function Assert-Inventory([string] $Name, [string[]] $Actual) {
    [Array]::Sort($Actual, [StringComparer]::Ordinal)
    $expected = Get-Content -LiteralPath "$PSScriptRoot/$Name"
    if ($Actual.Count -ne $expected.Count) { throw "Unexpected inventory size for $Name" }
    for ($i = 0; $i -lt $Actual.Count; $i++) {
        if (![StringComparer]::Ordinal.Equals($Actual[$i], $expected[$i])) {
            throw "Unexpected inventory for $Name at index $i"
        }
    }
}

function Assert-Graph([string] $Name, [string] $Assets) {
    $graph = Get-Content -LiteralPath $Assets -Raw | ConvertFrom-Json -AsHashtable
    $libs = $graph.libraries
    $cache = $graph.project.restore.packagesPath
    $packages = foreach ($key in $libs.Keys) {
        $lib = $libs[$key]
        if ($lib.type -ne 'package') { continue }
        $source = Get-Content -Raw -LiteralPath "$cache/$($lib.path)/.nupkg.metadata" | ConvertFrom-Json
        if ($source.source -cne 'https://api.nuget.org/v3/index.json' -or $source.contentHash -cne $lib.sha512) {
            throw "Unexpected NuGet source or hash for $key"
        }
        "$key $($lib.sha512)"
    }
    Assert-Inventory "$Name.sha512" $packages
}

function Read-Entry([string] $Name) {
    $reader = [IO.StreamReader]::new($zip.GetEntry($Name).Open())
    try { $reader.ReadToEnd() } finally { $reader.Dispose() }
}

function Assert-Bytes([string] $Name, [string] $Source) {
    $stream = $zip.GetEntry($Name).Open()
    try {
        if ((Get-FileHash -InputStream $stream).Hash -cne (Get-FileHash -LiteralPath $Source).Hash) {
            throw "Attribution or payload mismatch for $Name"
        }
    } finally { $stream.Dispose() }
}

# Exact archive inventories also exclude loose templates and optional adapters.
# Check the managed binaries themselves without loading or executing package code.
function Assert-AssemblyBoundary([string] $Path, [string[]] $AllowedResources) {
    $stream = [IO.MemoryStream]::new()
    try {
        $entry = $zip.GetEntry($Path).Open()
        try { $entry.CopyTo($stream) } finally { $entry.Dispose() }
        $stream.Position = 0
        $pe = [System.Reflection.PortableExecutable.PEReader]::new($stream)
        try {
            $reader = [System.Reflection.Metadata.PEReaderExtensions]::GetMetadataReader($pe)
            $definition = $reader.GetAssemblyDefinition()
            if ($reader.GetString($definition.Name) -cne [IO.Path]::GetFileNameWithoutExtension($Path) -or
                $definition.Version -ne [version]'1.0.0.0') {
                throw "Unexpected assembly identity in $Path"
            }
            $resources = foreach ($handle in $reader.ManifestResources) {
                $reader.GetString($reader.GetManifestResource($handle).Name)
            }
            if ($resources.Count -ne $AllowedResources.Count -or
                ($resources | Where-Object { $_ -cnotin $AllowedResources })) {
                throw "Unexpected embedded resources in $Path"
            }
            foreach ($handle in $reader.AssemblyReferences) {
                $name = $reader.GetString($reader.GetAssemblyReference($handle).Name)
                if ($name -match '^(FLC\.PackageManagement|Microsoft\.Health\.Fhir\.TemplateManagement|Azure\.|Microsoft\.Data\.Sql|SQLitePCLRaw)') {
                    throw "Unexpected adapter reference $name in $Path"
                }
            }
        } finally { $pe.Dispose() }
    } finally { $stream.Dispose() }
}

$version = '1.0.0'
$repository = 'https://github.com/servicewell/flc-engine'
$library = 'Microsoft.Health.Fhir.Liquid.Converter'
$assembly = "$library.Tool"
$id = if ($Product -eq 'cli') { 'Servicewell.FLC.Cli' } else { 'Servicewell.FLC.Engine' }
Assert-Graph engine "src/$library/obj/project.assets.json"
Assert-Graph cli "src/$assembly/obj/project.assets.json"
$zip = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $Archive).Path)
try {
    if ($zip.Entries.FullName -match '(^|/)(Templates|SampleData|Ccda|Hl7v2|Stu3ToR4)/|\.liquid$|/(FLC\.PackageManagement|Microsoft\.Health\.Fhir\.TemplateManagement)\.') {
        throw 'Reference mappings or optional adapters are outside the distribution'
    }
    Assert-Inventory "$Product.files" $zip.Entries.FullName
    $resources = @("$library.Resources.resources", "$library.meta-schema.json")
    foreach ($entry in $zip.Entries) {
        if (($entry.ExternalAttributes -band 0xF0000000) -eq 0xA0000000) { throw 'Unexpected symbolic link' }
    }
    $meta = ([xml](Read-Entry "$id.nuspec")).package.metadata
    if ($meta.id -cne $id -or $meta.version -cne $version -or
        $meta.license.type -cne 'expression' -or $meta.license.InnerText -cne 'Apache-2.0' -or
        $meta.repository.url -cne $repository -or $meta.repository.commit -cne (git rev-parse HEAD)) {
        throw 'Package identity, license or source revision mismatch'
    }
    Assert-Bytes NOTICE NOTICE
    if ($Product -eq 'engine') {
        foreach ($file in 'README.md','LICENSE','LICENSE-MICROSOFT.txt','THIRD-PARTY-NOTICES.txt') {
            Assert-Bytes $file $file
        }
        $groups = $meta.dependencies.group
        if (($groups.targetFramework | Sort-Object) -join ',' -cne 'net10.0,net8.0') { throw 'Unexpected target frameworks' }
        $notices = Get-Content THIRD-PARTY-NOTICES.txt
        $expected = @($notices | Where-Object { $_ -cmatch '^\S+/[0-9.]+  ' } | ForEach-Object { $_.Split(' ')[0] })
        foreach ($group in $groups) {
            $actual = @($group.dependency | ForEach-Object { "$($_.id)/$($_.version)" })
            if ($expected.Count -ne 11 -or (Compare-Object $actual $expected -CaseSensitive)) {
                throw 'Direct dependencies differ from the license inventory'
            }
            $tfm = $group.targetFramework
            Assert-AssemblyBoundary "lib/$tfm/$library.dll" $resources
            foreach ($ext in 'dll','pdb','xml') {
                Assert-Bytes "lib/$tfm/$library.$ext" "src/$library/bin/Release/$tfm/$library.$ext"
            }
        }
    } else {
        $verb = 'flc'
        $prefix = 'tools/net10.0/any/'
        Assert-AssemblyBoundary "$prefix$library.dll" $resources
        Assert-AssemblyBoundary "$prefix$assembly.dll" @()
        $command = ([xml](Read-Entry "${prefix}DotnetToolSettings.xml")).DotNetCliTool.Commands.Command
        $deps = (Read-Entry "$prefix$assembly.deps.json" | ConvertFrom-Json -AsHashtable).libraries
        if ($meta.packageTypes.packageType.name -cne 'DotnetTool' -or $command.Name -cne $verb -or
            $command.EntryPoint -cne "$assembly.dll" -or $command.Runner -cne 'dotnet' -or
            !$deps.Contains("$assembly/$version") -or !$deps.Contains('Servicewell.FLC.Engine/1.0.0')) {
            throw 'Unexpected tool or embedded Engine'
        }
        foreach ($file in 'LICENSE','NOTICE','LICENSE-MICROSOFT.txt') { Assert-Bytes "$prefix$file" $file }
        Assert-Bytes "${prefix}THIRD-PARTY-NOTICES.txt" "src/$assembly/THIRD-PARTY-NOTICES.txt"
        Assert-Bytes "$prefix$library.dll" "src/$library/bin/Release/net10.0/$library.dll"
        Assert-Bytes 'Readme.md' "src/$assembly/Readme.md"
        & ./build/Test-RuntimePackage.ps1 -Archive $Archive -Assets "src/$assembly/obj/project.assets.json" -Prefix $prefix -Name $assembly -Published bin/publish
    }
} finally { $zip.Dispose() }
