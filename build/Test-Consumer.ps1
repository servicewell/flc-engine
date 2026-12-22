#Requires -Version 7.4
param([Parameter(Mandatory)] [string] $Feed, [string] $Version = '1.0.0')
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$source = [Security.SecurityElement]::Escape((Resolve-Path -LiteralPath $Feed).Path)
$dir = [IO.Directory]::CreateTempSubdirectory('flc-consumer-').FullName
$previous = $env:NUGET_PACKAGES
Push-Location $dir
try {
    $env:NUGET_PACKAGES = Join-Path $dir 'packages'
    @"
<configuration>
  <packageSources><clear/><add key="local" value="$source"/><add key="public" value="https://api.nuget.org/v3/index.json"/></packageSources>
  <packageSourceMapping>
    <packageSource key="local"><package pattern="Servicewell.FLC.Engine"/><package pattern="Servicewell.FLC.Cli"/></packageSource>
    <packageSource key="public"><package pattern="*"/></packageSource>
  </packageSourceMapping>
  <auditSources><clear/><add key="public" value="https://api.nuget.org/v3/index.json"/></auditSources>
</configuration>
"@ | Set-Content nuget.config
    @"
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup><TargetFrameworks>net8.0;net10.0</TargetFrameworks><OutputType>Exe</OutputType></PropertyGroup>
  <ItemGroup><PackageReference Include="Servicewell.FLC.Engine" Version="[$Version]"/></ItemGroup>
</Project>
"@ | Set-Content Probe.csproj
    @'
using System;
using Microsoft.Health.Fhir.Liquid.Converter.Models;
using Microsoft.Health.Fhir.Liquid.Converter.Processors;
using Microsoft.Extensions.Logging.Abstractions;
var processor = new JsonProcessor(new ProcessorSettings(), NullLogger<JsonProcessor>.Instance);
Console.WriteLine($"{processor.GetType().Assembly.FullName} on {Environment.Version}");
'@ | Set-Content Program.cs
    dotnet restore --configfile nuget.config -p:NuGetAuditMode=all '-warnaserror:NU1900;NU1901;NU1902;NU1903;NU1904;NU1905'
    $assets = (Get-Content obj/project.assets.json -Raw | ConvertFrom-Json -AsHashtable).targets
    foreach ($tfm in 'net8.0','net10.0') {
        $asset = $assets[$tfm]["Servicewell.FLC.Engine/$Version"].runtime
        if (!$asset.Contains("lib/$tfm/Microsoft.Health.Fhir.Liquid.Converter.dll")) { throw "Wrong asset for $tfm" }
        dotnet run --no-restore -f $tfm
    }
    dotnet tool install Servicewell.FLC.Cli --version $Version --tool-path tools --configfile nuget.config
    & ./tools/flc --help
    & ./tools/flc convert --help
    dotnet tool uninstall Servicewell.FLC.Cli --tool-path tools
} finally {
    $env:NUGET_PACKAGES = $previous
    Pop-Location
}
