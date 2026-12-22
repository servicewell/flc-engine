# FLC CLI

**FLC — Open Source Data Transformation Engine**

**Develop with AI. Execute anywhere.**

**An open source initiative by Service Well.**

Run a Liquid mapping on a local file or folder. The `flc` tool includes [FLC Engine](https://github.com/servicewell/flc-engine). Run reviewed templates only. A template can initiate network requests.

## Install a reviewed candidate

Use the .NET 10 SDK and a serviced Microsoft.NETCore.App 10.0 runtime at least 10.0.16. Place the reviewed tool package in an empty `feed` directory. Save this as `local.config` next to it.

```xml
<configuration><packageSources><clear/><add key="reviewed" value="./feed"/></packageSources></configuration>
```

```sh
dotnet tool install Servicewell.FLC.Cli --version 1.0.0 --tool-path ./tools --configfile local.config
./tools/flc convert --help
```

## Convert one file

Create empty `templates`, `inputs` and `results` directories. Use synthetic data.

| File | Contents |
| --- | --- |
| `templates/metadata.json` | `{"type":"json"}` |
| `inputs/example.json` | `{"key":"DEMO-1"}` |

Save this template as `templates/Patient.liquid`.

```liquid
{"resourceType":"Patient","id":{{ msg.key | downcase | to_json_string }},"active":false}
```

```sh
./tools/flc convert -d templates -r Patient -n inputs/example.json -f results/patient.json --RawOutputOnly true
```

Check for an ID of `demo-1` and Boolean `false`. Use `-s xml` with an XML output file for FHIR XML. For a folder, replace `-n` and `-f` with `-i inputs -o results/batch`. Use `-c` only with synthetic inline content. Arguments and diagnostics can expose values.

## Validate and upgrade

Use `-u true` to validate declared R4 profiles with local definitions and dependencies. Use `-k` for a custom cache. Review skipped profiles. The diagnostic option `-a true` can return invalid output.

Existing tools using `Servicewell.Fhir.Liquid.Converter.Tool` can stay on their original version. The new ID requires an explicit installation. Check your executable path before switching. The .NET 8 content layout and the commands `import-package`, `list-packages`, `validate-package`, `flc-convert`, `pull` and `push` are unavailable in the standard 1.0.0 tool. Resolve package and template versions in the consuming host. Read the [migration guide](https://github.com/servicewell/flc-engine/blob/9277dd873db891f520b647ab6191ab5a44d065e7/docs/CLI-migration.md).

## Liquid Language Reference

Use the [shared FLC Engine 1.0.0 reference](https://github.com/servicewell/flc-engine/blob/d027467d687b339fbea992429db2a2746a031c1d/docs/Liquid-Language-Reference.md) and its [machine-readable index](https://raw.githubusercontent.com/servicewell/flc-engine/d027467d687b339fbea992429db2a2746a031c1d/docs/liquid-reference.json) for tested examples and limitations.

- [Standard Liquid](https://shopify.github.io/liquid/) covers variables, conditions, loops and filters. Check compatibility with DotLiquid 2.2.580.
- [Microsoft FHIR Converter](https://github.com/microsoft/FHIR-Converter/blob/066edf0818c490e2737bc68466a1e2af5b796c0f/docs/Filters-and-Tags.md) adds converter filters and tags, including JSON escaping and snippet evaluation.
- [Service Well extensions](https://github.com/servicewell/flc-engine/blob/39e1063af07a0a9efa3510d8830ec4d44988de0b/src/Microsoft.Health.Fhir.Liquid.Converter/Filters/LiquidBindings.cs) include `is_nan` for nonnumeric values and `fhir_terminology_client` for [FHIR Terminology Services](https://github.com/servicewell/flc-engine/blob/d027467d687b339fbea992429db2a2746a031c1d/docs/FHIR-Terminology-Services.md). Use a trusted base and a supported relative GET request with up to two pre-encoded values. FLC MCP blocks these network calls. The historical `is_na_n` spelling retains its original parsing behavior.

## Contributions and security

[Report a CLI bug](https://github.com/servicewell/flc-engine/issues) with a minimal synthetic example. See the [contribution guide](https://github.com/servicewell/flc-engine/blob/public/main/CONTRIBUTING.md) for tests and pull requests. Report vulnerabilities privately to **security@servicewell.se**.

Service Well AB maintains this tool with components from [Microsoft FHIR Converter](https://github.com/microsoft/FHIR-Converter). Retain the included Apache-2.0, Microsoft MIT and third-party notices. Use the [private reporting guidance](https://github.com/servicewell/flc-engine/blob/9277dd873db891f520b647ab6191ab5a44d065e7/SECURITY.md) for security concerns.
