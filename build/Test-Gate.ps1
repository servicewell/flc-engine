#Requires -Version 7.4
param([Parameter(Mandatory)][ValidateSet('Engine','CLI','FHIR','Reference','Adapters')][string] $Gate)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$lib = 'Microsoft.Health.Fhir.Liquid.Converter'
function Invoke-Suite([string] $Project, [string] $Filter) {
    $options = @()
    if ($Filter) { $options = @('--filter', $Filter) }
    dotnet restore "src/$Project" --configfile nuget.config
    dotnet test "src/$Project" --no-restore -c Release @options --logger 'console;verbosity=minimal' -- RunConfiguration.TreatNoTestsAsError=true
}
switch ($Gate) {
    Engine {
        Invoke-Suite "$lib.UnitTests" 'FullyQualifiedName!~.Validators.ProfileValidatorTests.'
        Invoke-Suite FLC.PackageManagement.UnitTests
    }
    CLI { ./build/Test-Shipping.ps1 }
    FHIR { Invoke-Suite "$lib.UnitTests" 'FullyQualifiedName~.Validators.ProfileValidatorTests.' }
    Reference { Invoke-Suite "$lib.FunctionalTests" }
    Adapters {
        $failures = @()
        foreach ($kind in 'UnitTests', 'FunctionalTests') {
            try { Invoke-Suite "Microsoft.Health.Fhir.TemplateManagement.$kind" }
            catch { $failures += $_.Exception.Message }
        }
        if ($failures) { throw ($failures -join [Environment]::NewLine) }
    }
}
