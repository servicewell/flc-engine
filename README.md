# FLC Engine

**FLC — Open Source Data Transformation Engine**

**Develop with AI. Execute anywhere.**

**An open source initiative by Service Well.**

Transform healthcare data using Liquid templates in a .NET application or a repeatable file workflow. Start with JSON, XML, HL7v2, C-CDA or FHIR data. Compare the output and validate the declared R4 profiles before relying on a mapping.

## Choose a starting point

- **Develop in an editor.** [FLC for VS Code](https://github.com/servicewell/flc-vscode) bundles the CLI, Engine and optional FLC Agent Skills. A separate local FLC MCP process can expose synthetic tools to an AI client. No AI service is required for conversion.
- **Run files.** Use [FLC CLI](https://github.com/servicewell/flc-engine/blob/9277dd873db891f520b647ab6191ab5a44d065e7/docs/CLI-migration.md) and the `flc convert` command with a local directory containing `metadata.json`. Follow the [worked example](https://github.com/servicewell/flc-engine/blob/d027467d687b339fbea992429db2a2746a031c1d/docs/Liquid-Language-Reference.md#try-a-local-transformation) using only synthetic data.
- **Embed the Engine.** In an existing .NET project, use an approved feed containing the 1.0.0 candidate and its dependencies. Add this to an `ItemGroup`, restore and test your mapping against expected results.

```xml
<PackageReference Include="Servicewell.FLC.Engine" Version="1.0.0" />
```

The library supplies .NET 8 compatibility and .NET 10 assets. Keep one Engine package in the dependency graph. Existing projects can remain on `Servicewell.Fhir.Liquid.Converter`. The new package keeps the assembly and namespaces beginning with `Microsoft.Health.Fhir.Liquid.Converter`. The separate `Servicewell.FLC.Cli` 1.0.0 tool requires .NET 10. Read [upgrade guidance](https://github.com/servicewell/flc-engine/blob/9277dd873db891f520b647ab6191ab5a44d065e7/docs/CLI-migration.md) before changing a project.

## Liquid Language Reference

Use the [shared FLC Engine 1.0.0 reference](https://github.com/servicewell/flc-engine/blob/d027467d687b339fbea992429db2a2746a031c1d/docs/Liquid-Language-Reference.md) and its [machine-readable index](https://raw.githubusercontent.com/servicewell/flc-engine/d027467d687b339fbea992429db2a2746a031c1d/docs/liquid-reference.json) for tested examples and limitations.

- [Standard Liquid](https://shopify.github.io/liquid/) covers variables, conditions, loops and filters. Check compatibility with DotLiquid 2.2.580.
- [Microsoft FHIR Converter](https://github.com/microsoft/FHIR-Converter/blob/066edf0818c490e2737bc68466a1e2af5b796c0f/docs/Filters-and-Tags.md) adds converter filters and tags, including JSON escaping and snippet evaluation.
- [Service Well extensions](https://github.com/servicewell/flc-engine/blob/39e1063af07a0a9efa3510d8830ec4d44988de0b/src/Microsoft.Health.Fhir.Liquid.Converter/Filters/LiquidBindings.cs) include `is_nan` for nonnumeric values and `fhir_terminology_client` for [FHIR Terminology Services](https://github.com/servicewell/flc-engine/blob/d027467d687b339fbea992429db2a2746a031c1d/docs/FHIR-Terminology-Services.md). Use a trusted base and a supported relative GET request with up to two pre-encoded values. FLC MCP blocks these network calls. The historical `is_na_n` spelling retains its original parsing behavior.

## Input and output

Choose one input processor per template root using `type` in `metadata.json`. Supported names are `Json`, `Hl7v2`, `Ccda`, `Fhir`, `XmlLeafing` and `XmlAlwaysArray`. The XML choices differ in how they expose repeated children. Use suitable mappings for each source and render FHIR JSON. A host can serialize the result as FHIR XML.

## FHIR Terminology Services

Use local mapping tables for code lookups. Check unresolved values because `get_property` may return the input code. For remote lookups, choose a [compatible FHIR terminology server](https://github.com/servicewell/flc-engine/blob/d027467d687b339fbea992429db2a2746a031c1d/docs/FHIR-Terminology-Services.md) that supports your operation, HTTP method and content version. SNOMED CT is a terminology served by such a system. The host owns provisioning, authentication, package resolution and network policy. Never expose real records or credentials through templates, diagnostics or AI prompts.

## Validation and release scope

Supply the profiles named in `meta.profile` and their dependencies in the local FHIR cache. Enable profile validation explicitly. Check for skipped or failed validation even after a successful conversion. Inspect clinical correctness separately.

[Historical reference mappings](https://github.com/servicewell/flc-engine/tree/9277dd873db891f520b647ab6191ab5a44d065e7/data/Templates) have known R4 failures. The 1.0.0 reference baseline is 2,405 cases per platform, 2,345 passing and 60 documented failures. No new or changed failures are accepted. These mappings and optional registry adapters are excluded from the runtime packages. See [runtime verification and C-CDA compatibility](https://github.com/servicewell/flc-engine/blob/9277dd873db891f520b647ab6191ab5a44d065e7/docs/runtime-verification.md).

Report vulnerabilities privately using the [security policy](https://github.com/servicewell/flc-engine/blob/9277dd873db891f520b647ab6191ab5a44d065e7/SECURITY.md). Use [GitHub Issues](https://github.com/servicewell/flc-engine/issues) for bugs and proposals. See the [contribution guide](https://github.com/servicewell/flc-engine/blob/public/main/CONTRIBUTING.md) for pull requests and testing. Use synthetic examples only.

## License

This project is licensed under the Apache License, Version 2.0.
See the [LICENSE](https://github.com/servicewell/flc-engine/blob/9277dd873db891f520b647ab6191ab5a44d065e7/LICENSE) file for full license text.

**Third-party components:**
Portions of this project include source code from Microsoft Corporation,
which is licensed under the MIT License.

The original Microsoft source files retain their copyright
and license headers. These headers may refer to a `LICENSE` file in the repo root,
but in this project, the MIT License text is provided in [`LICENSE-MICROSOFT.txt`](https://github.com/servicewell/flc-engine/blob/9277dd873db891f520b647ab6191ab5a44d065e7/LICENSE-MICROSOFT.txt).

For clarity:
- The overall project license is **Apache License 2.0**.
- The MIT license applies only to the specific files originating from Microsoft.
