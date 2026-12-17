# FLC CLI

An open source tool by Service Well AB for converting healthcare data to HL7 FHIR using Liquid templates, with extended support for terminology translation and FHIR Implementation Guides integration.      

This tool is a Servicewell-maintained fork of [Microsoft's FHIR Converter](https://github.com/microsoft/FHIR-Converter).

Install this package with the .NET 10 SDK. Use Microsoft.NETCore.App 10.0.16 or a later 10.0 patch. Run `flc convert --help` for file, folder and inline inputs. Provide a local template directory containing `metadata.json` with `-d` and an entry template with `-r`.

This version removes `import-package`, `list-packages`, `validate-package`, `flc-convert`, `pull` and `push`. Resolve the exact map or image version in the consuming host before invoking the CLI. See the [migration guide](https://github.com/servicewell/flc-engine/blob/public/main/docs/CLI-migration.md).
