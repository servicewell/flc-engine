# FHIR Terminology Services

FLC can use [FHIR Terminology Services](https://hl7.org/fhir/R4/terminology-service.html) during a Liquid transformation. Choose a server by the FHIR version, operation, HTTP method and terminology content your mapping needs. [Ontoserver](https://www.ontoserver.csiro.au/site/our-solutions/ontoserver/) and [Snowstorm](https://github.com/IHTSDO/snowstorm) are examples. Other compatible implementations can be used. No particular server is required.

[SNOMED CT](https://hl7.org/fhir/R4/snomedct.html) is a clinical terminology. Its FHIR system identifier `http://snomed.info/sct` identifies the code system. Configure the approved service base separately. Check the edition, version and access rights for the content you need.

## What FLC 1.0 supports

- **Local mapping.** Use `get_property` with a converter mapping table. Check unmapped codes explicitly. These tables are separate from FHIR ConceptMap resources.
- **Remote requests.** The `fhir_terminology_client` Liquid filter delegates a relative GET to the FHIR client. Use a fixed request or one or two pre-encoded values. See the [Liquid examples](Liquid-Language-Reference.md#terminology-requests). The public .NET `FlcFilters.FhirTerminologyClient` overloads remain available to application code.
- **Local validation.** Profile validation uses local resources. Neither a profile check nor a YAML dependency declaration provisions terminology content or establishes that a remote operation is available.
- **Host restrictions.** FLC MCP disables network terminology. The CLI and the bundled VS Code runtime require an authorized endpoint for remote requests. Keep the base URL in trusted configuration. Use synthetic values in tests and keep clinical data and credentials out of templates, query strings and logs.

## Live FHIR Terminology Services interoperability testing

**Outstanding.** Controlled loopback tests verified GET paths, substitutions and error handling. They do not certify any server. Before relying on an operation, inspect the target deployment's capability statement and documentation. Verify GET support, FHIR response shape, authentication and the requested terminology edition and version. Test synthetic known, unknown and ambiguous codes and service errors. Record the server implementation and version, operation, content version and result without recording secrets. A POST-only operation is outside the Liquid filter's scope.

## Future architecture beyond 1.0

- Provide the same terminology resolution to Liquid transformations and external application callers through a shared, replaceable provider.
- Support version-aware caching. Distinguish providers, operations, request parameters and versions of the terminology, mapping and package. Keep access boundaries intact.
- Resolve local ConceptMaps distributed through versioned FHIR Implementation Guide (IG) packages. Keep package selection explicit and distinguish it from converter lookup tables.
- Keep orchestration outside the Engine. A pipeline or application can call FLC without imposing its routing framework, batch scheduler or deployment model on other callers.

These are design principles for future work. The 1.0 release does not add a provider abstraction, version-aware terminology cache or automatic IG ConceptMap resolution.
