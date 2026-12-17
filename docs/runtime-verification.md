# Runtime verification

FLC is a Service Well Open Source initiative. Keep examples, tests, workflows, documentation and packages organization-neutral. Keep assignments and delivery records in separate private project documentation.

Build the CLI with the .NET 10 SDK. Use a serviced .NET 10 runtime, at least 10.0.16. The Engine library targets net8.0 for existing consumers and net10.0 for current hosts. The compatibility asset does not extend .NET 8 support. Rebuild consumers and compare their output before switching targets.

From a fresh checkout with PowerShell 7.4 or newer, run `./build/Test-Shipping.ps1`. This restores the shipping graph from NuGet.org and treats audit failures and advisories as errors. It runs JSON, XML, batch and removed-command checks and compares all CLI package files with the publish directory. The standard CLI payload is under `contentFiles/any/net10.0/`. Hosts need to update the old path. The optional template adapter is outside this payload.

Run `dotnet restore --configfile nuget.config` and `dotnet test -c Release --no-restore` for the whole solution. The optional OCI tests require a disposable localhost:5000 registry and a supported ORAS host. Use a short Windows checkout path. The CI matrix runs the Engine unit and functional projects including both template providers. It does not publish artifacts or provision the OCI service.

## C-CDA compatibility

For the two comparison inputs, gzip bytes changed between .NET 8 and 10 (9,766 to 9,714 and 19,909 to 19,764 bytes). The decoded documents were byte-identical across runtimes, with SHA-256 values `1c0cc0369f04bba6a0e5c4afd6c8a6c67ffe969cd1fd1ac0a1ca6f5f50c4f080` and `e31284c606926865b1b715c94eb340f5e00c9ce02c9de2af372e89088b595804`. Both versions correctly hashed the bytes they carried. A consumer that signs or deduplicates compressed bytes will observe a change. Verify the attachment hash against its own bytes before comparing decoded content. Preserve existing strict comparisons pending a compatibility decision.

The PR is a review candidate. Distribution is on hold pending regression, rights, cross-platform and downstream review.
