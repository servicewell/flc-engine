# Liquid Language Reference

**FLC Engine 1.0.0** · DotLiquid 2.2.580 · [Machine-readable reference](liquid-reference.json)

This is the shared reference for FLC Engine, FLC CLI, FLC for VS Code, FLC MCP and FLC Agent Skills. The corrected Engine code is pinned at `39e1063af07a0a9efa3510d8830ec4d44988de0b`. Check the host and available operations before using any example.

Build a template by combining standard Liquid with the filters registered by FLC. A recipe written for Shopify, LiquidJS or an IG Publisher narrative can behave differently here. Use the [pinned Engine implementation](https://github.com/servicewell/flc-engine/blob/39e1063af07a0a9efa3510d8830ec4d44988de0b/src/Microsoft.Health.Fhir.Liquid.Converter/Processors/BaseProcessor.cs) and the examples below to check behavior.

## Standard Liquid

Read [Liquid basics](https://shopify.github.io/liquid/), [variables](https://shopify.github.io/liquid/tags/variable/), [control flow](https://shopify.github.io/liquid/tags/control-flow/), [iteration](https://shopify.github.io/liquid/tags/iteration/), [upcase](https://shopify.github.io/liquid/filters/upcase/) and [downcase](https://shopify.github.io/liquid/filters/downcase/). These forms were exercised with the 1.0.0 CLI. Other Shopify tags and filters need their own checks.

| Task | Supported form | What to check |
| --- | --- | --- |
| Read a value | `{{ msg.key }}` | FLC binds the parsed input to `msg`. JSON fields and XML nodes have different shapes. |
| Name a value | `{% assign key = msg.key \| downcase %}` | Choose the case your target identifier requires. |
| Keep a Boolean | `{% if msg.active %}true{% else %}false{% endif %}` | This example assumes a required Boolean. Decide separately how to handle a missing field. |
| Build a string | `{% capture value %}{% for p in msg.parts %}{{ p }}{% endfor %}{% endcapture %}` | The test array `["A","B"]` produced `AB`. |
| Use a fallback | `{{ msg.missing \| default: 'fallback' }}` | Tested with an absent value. Preserve meaningful `false` values explicitly. |
| Transform text | `{{ msg.id \| upcase \| slice: 0, 3 }}` | The test value `start` produced `STA`. |
| Include a partial | `{% include 'Snippet/Id' Data: msg %}` | Liquid supplies the tag. FLC resolves `Snippet/_Id.liquid`. A trailing newline inside a quoted JSON value can invalidate the result. |

## Microsoft FHIR Converter extensions

Use the [Microsoft reference at the inherited revision](https://github.com/microsoft/FHIR-Converter/blob/066edf0818c490e2737bc68466a1e2af5b796c0f/docs/Filters-and-Tags.md) for the original grammar and the [FLC filter guide](Filters-and-Tags.md) for project examples. Microsoft’s [current guide](https://github.com/microsoft/FHIR-Converter/blob/main/docs/Filters-and-Tags.md) can change independently. None of these guides is a complete compatibility list.

| Purpose | Examples | Engine 1.0.0 evidence |
| --- | --- | --- |
| Write JSON | `{{ msg.family \| to_json_string }}` | Rendered with embedded quotation marks. The filter supplies the quotes. A null value emits no text, so guard the entire optional property. |
| Read JSON text | `{{ msg.embedded \| evaluate: 'answer' }}` | Returned `42` from a JSON string containing an answer. `get_object` selects token text and requires a present path. See [GeneralFilters.cs](https://github.com/servicewell/flc-engine/blob/39e1063af07a0a9efa3510d8830ec4d44988de0b/src/Microsoft.Health.Fhir.Liquid.Converter/Filters/GeneralFilters.cs). |
| Load local codes | `{{ msg.code \| get_property: 'CodeSystem/demo', 'code' }}` | A synthetic `CodeSystem/CodeSystem.json` using the converter’s `Mapping` structure returned the exact match, then `__default__` for another code. A missing table returned the original code. Check unresolved codes explicitly. These files are lookup tables, distinct from FHIR resources. |
| Encode text or derive an ID | `base64_encode`, `base64_decode`, `generate_uuid` | Tested a text round trip and ID generation. Define identity and privacy requirements separately. |
| Process a specific source | `get_first_segments` for HL7v2, `get_first_ccda_sections` for C-CDA | Registered in the converter filter class. Format-specific examples and unit tests exist. Their behavior depends on the selected parser. |
| Render a snippet into a variable | `{% evaluate exampleId using 'Snippet/Id' Data: msg %}` | A snippet containing `{{ Data.key \| downcase }}` returned `test` for `Test`. This tag takes a template name. The filter above takes JSON text. |
| Merge JSON | `{% mergeDiff msg %}{"id":"changed"}{% endmergeDiff %}` | Updated an ID and preserved `active: false`. Keep the capital D. |
| Check a JSON block | `{% validate "patient.schema.json" %}…{% endvalidate %}` | The [validate block](https://github.com/servicewell/flc-engine/blob/39e1063af07a0a9efa3510d8830ec4d44988de0b/src/Microsoft.Health.Fhir.Liquid.Converter/DotLiquids/Validate.cs) accepted a matching JSON object and rejected a missing required field. FHIR profile validation is a separate step. |

The three converter tags are [registered together](https://github.com/servicewell/flc-engine/blob/39e1063af07a0a9efa3510d8830ec4d44988de0b/src/Microsoft.Health.Fhir.Liquid.Converter/Utilities/TemplateUtility.cs). The inherited filter index alone does not establish support. Test each spelling in the target host.

## Service Well additions

### Numeric checks

Use `{{ msg.amount | is_nan }}` to ask whether a value is **not a finite invariant number**. FLC uses invariant floating-point parsing with an optional sign, decimal point, exponent and surrounding whitespace. It does not accept grouping separators or apply the machine's decimal convention.

| Input | `is_nan` |
| --- | --- |
| `0`, `-42`, `12.5`, `' 12.5 '`, `'+2.5e3'` | `false` |
| `'abc'`, `true`, `false`, `''`, whitespace, `nil`, missing fields | `true` |
| NaN, positive or negative infinity, overflow, `'NaN'`, `'Infinity'` | `true` |
| `'1,5'`, `'1,000.50'`, `'1 000,50'` | `true` even with a Swedish locale |

**Compatibility**. Earlier builds could pass the input through unchanged for `is_nan`. Review conditions and rendered values in templates using that spelling. The inherited `is_na_n` keeps the original .NET `Filters.IsNaN` parsing result. It returns `true` for `42` and can also accept grouping and special values. The two spellings are not logical opposites.

### Terminology requests

Use [FHIR Terminology Services](FHIR-Terminology-Services.md) through a compatible server that supports the requested FHIR operation over GET. SNOMED CT is a terminology. Keep its system identifier separate from the service base.

FLC registers [Liquid bindings](https://github.com/servicewell/flc-engine/blob/39e1063af07a0a9efa3510d8830ec4d44988de0b/src/Microsoft.Health.Fhir.Liquid.Converter/Filters/LiquidBindings.cs) alongside the inherited filters. The [existing FHIR client](https://github.com/servicewell/flc-engine/blob/39e1063af07a0a9efa3510d8830ec4d44988de0b/src/Microsoft.Health.Fhir.Liquid.Converter/Filters/FhirTerminologyServiceFilters.cs) handles the GET and the response. A fixed request, one positional value and two positional values were verified with a temporary synthetic loopback server.

```liquid
{% assign term = approved_base | fhir_terminology_client: 'CodeSystem/demo' %}
{% assign term = approved_base | fhir_terminology_client: 'CodeSystem/[p0]', 'demo' %}
{% assign term = approved_base | fhir_terminology_client: 'CodeSystem/[p0]?code=[p1]', 'demo', 42 %}
```

This illustrates the call shape. Assign `approved_base` in reviewed template configuration before use. FLC does not create that variable. **Only a trusted host may supply the approved base.** Never take an endpoint from an untrusted message. Prefer a fixed, reviewed configuration. A request can disclose data and involve credentials, logs, network policy and service availability. Use synthetic values and restrict network access. The offline example below needs no server.

- Use a trusted relative request with a fixed base. The last example requests `CodeSystem/demo?code=42`. One supplied value requires `[p0]`. Two require both `[p0]` and `[p1]`. A placeholder may repeat. The Liquid binding accepts at most two values. Use nonempty URL-encoded components or numbers. For example, `'a%2Fb'` remains encoded. Raw separators, malformed escapes and unresolved positions fail before sending. The binding does not encode values for you.
- Earlier builds could fail before sending any request for positional strings. Review possible outbound traffic when upgrading. Fixed requests and the public .NET overloads retain their existing handling. Network terminology remains blocked in FLC MCP. [Executable checks](https://github.com/servicewell/flc-engine/blob/39e1063af07a0a9efa3510d8830ec4d44988de0b/src/Microsoft.Health.Fhir.Liquid.Converter.UnitTests/Filters/LiquidCompatibilityTests.cs) cover success and error paths.
- **Live FHIR Terminology Services interoperability testing** remains outstanding. The controlled GET checks do not certify a particular deployment or its terminology content.
- The [XML processor tests](https://github.com/servicewell/flc-engine/blob/39e1063af07a0a9efa3510d8830ec4d44988de0b/src/Microsoft.Health.Fhir.Liquid.Converter.UnitTests/Processors/XmlProcessorTests.cs) cover FLC’s `XmlLeafing` and `XmlAlwaysArray` input modes. These are parser choices in `metadata.json`, outside the Liquid tag language. The [CLI migration guide](https://github.com/servicewell/flc-engine/blob/39e1063af07a0a9efa3510d8830ec4d44988de0b/docs/CLI-migration.md) covers the file-based host.

## Try a local transformation

Create empty `templates`, `inputs` and `results` directories. Use a reviewed FLC CLI 1.0.0 installation. In VS Code, choose the template folder in a transformation workspace and select the two files below.

**templates/metadata.json**

```json
{"type":"json"}
```

**inputs/example.json**

```json
{"key":"DEMO-1","active":false,"family":"A \"B\""}
```

**templates/Patient.liquid**

```liquid
{% assign key = msg.key | downcase %}
{
  "resourceType": "Patient",
  "id": {{ key | to_json_string }},
  "active": {% if msg.active %}true{% else %}false{% endif %},
  "name": [{ "family": {{ msg.family | to_json_string }} }]
}
```

**CLI**

```sh
flc convert -d templates -r Patient -n inputs/example.json -f results/patient.json --RawOutputOnly true
```

The result should parse as the following resource.

```json
{"resourceType":"Patient","id":"demo-1","active":false,"name":[{"family":"A \"B\""}]}
```

Use `-s xml` with an XML output file for FHIR XML. Both representations retained the ID, Boolean and quoted family value in the check. This fixture demonstrates escaping and data types. It carries no profile or clinical acceptance claim.

## For AI coding assistants

Read `metadata.json` and a synthetic input before generating a template. Identify each filter’s source above. Check the target runtime, review missing fields, quote escaping and false values, then compare parsed JSON or XML with expected values. Obtain explicit permission before using network services.

With FLC Agent Skills, open `flc-liquid/SKILL.md` and `flc-liquid/references/engine.md`. Use [the JSON index](liquid-reference.json) to distinguish exercised syntax from names discovered through reflection. With FLC MCP, call `flc_capabilities` first and `flc_functions` for exposed Engine filter names. The list excludes standard Liquid built-ins and tags. Network terminology is disabled. `flc_validate` checks syntax only. Use the CLI or another approved host to execute your own template.

**Source priority** — the selected package and a passing fixture, then versioned source and tests, then the upstream guides. Use the sources linked above without sending project data to a service.
