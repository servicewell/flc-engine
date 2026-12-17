#Requires -Version 7.4
# Run from a fresh repository root. Builds local packages only.
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$lib = 'Microsoft.Health.Fhir.Liquid.Converter'
$tool = "$lib.Tool"
$version = '1.0.0'
$packages = (New-Item -ItemType Directory -Force bin/feed).FullName
if (Test-Path bin/publish) { throw 'Use a fresh output directory' }
dotnet restore "src/$tool" --configfile nuget.config -p:NuGetAuditMode=all '-warnaserror:NU1900;NU1901;NU1902;NU1903;NU1904;NU1905'
dotnet publish "src/$tool" --no-restore -c Release -o bin/publish -p:UseAppHost=false
foreach ($file in 'LICENSE','NOTICE','LICENSE-MICROSOFT.txt','THIRD-PARTY-NOTICES.txt') {
    if (!(Test-Path -LiteralPath "bin/publish/$file" -PathType Leaf)) { throw "Missing CLI attribution $file" }
}
$dotLiquidCredit = 'Copyright Formosatek Ltd and contributors 2011'
if (!(Get-Content -Raw bin/publish/THIRD-PARTY-NOTICES.txt).Contains($dotLiquidCredit)) { throw 'Missing CLI DotLiquid credit' }
./build/Test-StandardCli.ps1 -PublishDirectory bin/publish
dotnet pack "src/$tool" --no-restore -c Release -o $packages "-p:Version=$version"
dotnet pack "src/$lib" --no-restore -c Release -o $packages "-p:Version=$version"
./build/Test-RuntimePackage.ps1 -Archive "$packages/Servicewell.Fhir.Liquid.Converter.Tool.$version.nupkg" -Assets "src/$tool/obj/project.assets.json" -Prefix 'tools/net10.0/any/' -Name $tool -Published bin/publish
$zip = [IO.Compression.ZipFile]::OpenRead("$packages/Servicewell.Fhir.Liquid.Converter.$version.nupkg")
try {
    foreach ($path in "lib/net8.0/$lib.dll","lib/net10.0/$lib.dll",'NOTICE','README.md','LICENSE','LICENSE-MICROSOFT.txt','THIRD-PARTY-NOTICES.txt') {
        if (!$zip.GetEntry($path)) { throw "Missing $path" }
    }
    $reader = [IO.StreamReader]::new($zip.GetEntry('THIRD-PARTY-NOTICES.txt').Open())
    try {
        if (!$reader.ReadToEnd().Contains($dotLiquidCredit)) { throw 'Missing library DotLiquid credit' }
    } finally { $reader.Dispose() }
    if ($zip.Entries.FullName -match '\.dll$' | Where-Object { $_ -notin "lib/net8.0/$lib.dll","lib/net10.0/$lib.dll" }) { throw 'Extra library assembly' }
} finally { $zip.Dispose() }
./build/Test-Consumer.ps1 -Feed $packages -Version $version
