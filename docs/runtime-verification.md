# Runtime verification

FLC is a Service Well Open Source initiative. Keep examples, tests, workflows, documentation and packages organization-neutral. Keep assignments and delivery records in separate private project documentation.

Build the CLI with the .NET 10 SDK. Use a serviced .NET 10 runtime, at least 10.0.16. The Engine library targets net8.0 for existing consumers and net10.0 for current hosts. The compatibility asset does not extend .NET 8 support. Rebuild consumers and compare their output before switching targets.

## Release candidates

Use 1.0.0-rc.1 for both Servicewell.Fhir.Liquid.Converter and Servicewell.Fhir.Liquid.Converter.Tool. The proposed first stable version is 1.0.0 for each. The CLI breaks the 0.9 preview contract by removing six verbs, replacing the contentFiles layout and raising the runtime floor. See [migration](CLI-migration.md). Existing library users can retain net8.0 while testing net10.0, with the same package ID and assembly namespace.

Run each gate from the repository root in PowerShell 7.4+ with the .NET 10 SDK. Use a short checkout path. The CLI consumer check also needs the .NET 8 runtime.

| Command | Scope |
| --- | --- |
| `./build/Test-Gate.ps1 Engine` | All unit tests outside the profile class and stateless package tests |
| `./build/Test-Gate.ps1 CLI` | Fresh checkout, public audit, synthetic JSON/XML and batch, removed verbs, package contents, two consumer targets and tool installation |
| `./build/Test-Gate.ps1 FHIR` | All profile validator cases including rejection, missing profiles and concurrent calls, with R4 core 4.0.1 |
| `./build/Test-Gate.ps1 Reference` | Entire functional suite, directory and collection providers, including known failures |
| `./build/Test-Gate.ps1 Adapters` | Optional adapter unit and functional projects, requiring ORAS and a disposable registry at localhost:5000. Use `./build/Test-Adapters.ps1` on an isolated Windows host to start a temporary registry. |

Run `dotnet restore --configfile nuget.config` and `dotnet test -c Release --no-restore` for the combined suite with the same prerequisites. CI runs independent jobs with fail-fast disabled and leaves red results visible. The reference suite builds the optional adapter to exercise the collection provider. Its dependency warnings are separate from the shipping graph.

The CLI gate writes local packages to `bin/feed`. For an isolated installation, use a NuGet configuration with only that directory as a package source. Run `dotnet tool install Servicewell.Fhir.Liquid.Converter.Tool --version 1.0.0-rc.1 --tool-path ./tools --configfile local.config` then `./tools/flc --help`.

## Reference quality

The C-CDA and HL7v2 trees match Microsoft revision 066edf0818c490e2737bc68466a1e2af5b796c0f, including all partials. The 28 outstanding combinations involve CCD, ConsultationNote, DischargeSummary, HistoryandPhysical, ProcedureNote, ProgressNote, ReferralNote, TransferSummary, ADT_A01, ADT_A31, ORU_R01, OUL_R24 and VXU_V04. Neither directory ships in the library or CLI. The optional template adapter embeds both. Separate template archives carry their own release risk.

The two providers agree. The R4 parser rejects generated resources independently of golden result comparisons. Missing evidence includes encounter codes, authors and senders. Mapping gaps include status lookups, severity-only reactions, missing links and orphan entries. No generic execution or filter defect has been demonstrated for these cases. The unmodified reference tree also retains two separately investigated cases involving Questionnaire choice serialization and UUID identifier systems. Local corrections and related expected files remain outside this candidate. See [issue 21](https://github.com/servicewell/flc-engine/issues/21).

Release the runtime independently only after the runtime gates and rights checks pass, with the reference result disclosed. Do not distribute these mappings as validated content. A host can quarantine output, require an approved profile and local definitions, reject missing evidence and validate every resource and link before acceptance. A skipped profile or a successful CLI exit is insufficient. No validation defaults or mapping semantics change here.

## C-CDA compatibility

For the two comparison inputs, gzip bytes changed between .NET 8 and 10 (9,766 to 9,714 and 19,909 to 19,764 bytes). The decoded documents were byte-identical across runtimes, with SHA-256 values `1c0cc0369f04bba6a0e5c4afd6c8a6c67ffe969cd1fd1ac0a1ca6f5f50c4f080` and `e31284c606926865b1b715c94eb340f5e00c9ce02c9de2af372e89088b595804`. Both versions correctly hashed the bytes they carried. A consumer that signs or deduplicates compressed bytes will observe a change. Verify the attachment hash against its own bytes before comparing decoded content. Preserve existing strict comparisons pending a compatibility decision.

The PR is a review candidate. Distribution is on hold pending regression, rights, cross-platform and downstream review.
