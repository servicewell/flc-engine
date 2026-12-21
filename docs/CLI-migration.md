# Moving to the file-based CLI

The standard CLI runs `convert`. The host selects a template directory and entry point. The Engine resolves Liquid includes and performs conversion, serialization, terminology processing and optional FHIR validation as before. No store is created on startup. A validation cache supplied with `-k` contains FHIR definitions and terminology. It has no role in selecting deployed maps.

## Upgrading an integration

1. Before replacing the old tool, inventory the exact versioned map or image references used by scripts, including working directories and environment settings. Keep the approved previous tool and data available for rollback. Installing this version leaves existing databases and extracted files untouched.
2. Have the deploying application resolve each approved map version to its Library and entry template. Verify the archive and extract the complete reviewed template tree, including `metadata.json`, schemas, terminology files and partials. Keep versions in separate directories. Fail on missing or ambiguous versions. Never substitute the newest version.
3. Pass the selected directory and entry name directly. For a map that selected `reading.liquid` under `./templates`, use the following command with an existing results directory.

```sh
flc convert -d ./templates -r reading -n ./input.json -f ./results/reading.json --RawOutputOnly true
```

For batch conversion replace `-n` and `-f` with `-i ./inputs -o ./results`. Keep the existing flags for XML (`-s xml`), profile validation (`-u true -k ./r4-cache`), trace, verbosity and errors. When using `--ContinueOnError true`, check individual results and error files. Compare parsed resources and rejection cases before retiring the previous workflow.

## Removed commands

All six verbs are removed from the standard CLI. Existing invocations fail with a nonzero exit code. Check `--help` for availability when supporting mixed installations.

| Previous verb | Migration |
| --- | --- |
| `import-package` | Give the archive to the application's package administrator or prepare a reviewed directory during deployment. The CLI no longer creates, overwrites or indexes installations. |
| `list-packages` | Use the host's inventory of installed IGs, Libraries and StructureMaps. |
| `validate-package` | Check the canonical, requested version and Library binding in the host. This command checked presence. FHIR output validation remains available separately with `convert -u true`. |
| `flc-convert` | Resolve `-m URL\|version` in the host, then use `convert -d DIRECTORY -r ENTRY` with the same input and output flags. |
| `pull` | Resolve the approved OCI digest and layer order with external deployment tooling. Supply the resulting template directory. |
| `push` | Build and publish template images in a separate authenticated deployment workflow. |

## Compatibility boundary

- Replace the `Servicewell.Fhir.Liquid.Converter` package reference with `Servicewell.FLC.Engine` version 1.0.0 when upgrading. Update central versions, source mappings and lock files together. Keep only one Engine package in the dependency graph. Existing projects can stay on their original feed and version. The assembly and namespaces still start with `Microsoft.Health.Fhir.Liquid.Converter`. No processor, template provider, settings, filter, tag or validator interfaces changed.
- Keep `Servicewell.Fhir.Liquid.Converter.Tool` previews for workflows that still require their .NET 8 layout or removed commands. The 1.0.0 package is a new .NET 10 tool. Install it separately with `dotnet tool install Servicewell.FLC.Cli --version 1.0.0 --tool-path ./tools` from a feed containing the candidate. Replace scripts copying `contentFiles/any/net8.0` with `./tools/flc convert` after testing. Updating the old package will not select the new ID. Embedding hosts must extract the reviewed runtime from `tools/net10.0/any/` and omit DotnetToolSettings.xml. It is a breaking CLI upgrade for registry users. The removed verbs' option types and the CLI's implicit database defaults are gone. Use the library for in-process transformations.
- The separate persistence assembly, SQL providers, schema scripts, repository interfaces, `IPackageService`, `IPersistenceService` and their implementations are removed. A host owns storage, policy and package selection. No database or catalog migration runs here. Existing source users of the separate archive helpers can still read packages and unpack Library files. `AddPackageManagement` now registers only those two helpers. Neither helper ships in the CLI.
- The existing optional template project remains available in source for hosts and test fixtures. Azure identity, Blob storage, Container Registry clients, ORAS, layer handling and credential management belong in an optional adapter. They are outside the CLI project graph. Building the entire test solution still builds that project and fetches ORAS. The standard pack excludes both auxiliary projects.

## Verify the distribution

Publish to a **new empty directory** so files left by older builds cannot enter the package. Run these commands from the repository root in PowerShell 7.

```powershell
$publish = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString())
dotnet publish src/Microsoft.Health.Fhir.Liquid.Converter.Tool -c Release -o $publish
./build/Test-StandardCli.ps1 -PublishDirectory $publish
```

The check inspects the runtime manifest and files, rejects removed verbs, and runs single JSON, XML and batch transformations from an empty workspace. Use `./build/Test-Shipping.ps1` for the actual .NET tool, audited graph, payload comparison and isolated consumer.
