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

Use the [shared FLC Engine 1.0.0 reference](https://github.com/servicewell/flc-engine/blob/4ad9288ed68e95af1654bc9ea82950e163264681/docs/Liquid-Language-Reference.md) and its [machine-readable index](https://raw.githubusercontent.com/servicewell/flc-engine/4ad9288ed68e95af1654bc9ea82950e163264681/docs/liquid-reference.json) for tested examples and limitations.

- [Standard Liquid](https://shopify.github.io/liquid/) covers variables, conditions, loops and filters. Check compatibility with DotLiquid 2.2.580.
- [Microsoft FHIR Converter](https://github.com/microsoft/FHIR-Converter/blob/066edf0818c490e2737bc68466a1e2af5b796c0f/docs/Filters-and-Tags.md) adds converter filters and tags, including JSON escaping and snippet evaluation.
- [Service Well extensions](https://github.com/servicewell/flc-engine/blob/9277dd873db891f520b647ab6191ab5a44d065e7/src/Microsoft.Health.Fhir.Liquid.Converter/Filters/FhirTerminologyServiceFilters.cs) include a FHIR GET filter. Use only a reviewed base URL and a fixed relative request. The 1.0.0 CLI failed to bind extra positional strings. FLC MCP disables network terminology.

## Credits and security

Service Well AB maintains this tool with components from [Microsoft FHIR Converter](https://github.com/microsoft/FHIR-Converter). Retain the included Apache-2.0, Microsoft MIT and third-party notices. Use the [private reporting guidance](https://github.com/servicewell/flc-engine/blob/9277dd873db891f520b647ab6191ab5a44d065e7/SECURITY.md) for security concerns.
