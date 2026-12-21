# FLC CLI

**FLC — Open Source Data Transformation Engine**

*Develop with AI. Execute anywhere.*

An Open Source initiative by Service Well.

This tool is a Servicewell-maintained fork of [Microsoft's FHIR Converter](https://github.com/microsoft/FHIR-Converter).

Install `Servicewell.FLC.Cli` with the .NET 10 SDK. The command remains `flc`. The package includes FLC Engine, so no separate library installation is required. Use Microsoft.NETCore.App 10.0.16 or a later 10.0 patch. Run `flc convert --help` for file, folder and inline inputs. Provide a local template directory containing `metadata.json` with `-d` and an entry template with `-r`.

This version removes `import-package`, `list-packages`, `validate-package`, `flc-convert`, `pull` and `push`. Resolve the exact map or image version in the consuming host before invoking the CLI. See the [migration guide](https://github.com/servicewell/flc-engine/blob/public/main/docs/CLI-migration.md).
