# Engine and CLI release checklist

**Publication is on hold for both products.** The [redistribution decision](https://github.com/servicewell/flc-engine/issues/27#issuecomment-7914103099) covers unchanged licensed sources. Verify the new inventories, attribution, revision and checksums. Previous package approvals cannot authorize renamed artifacts.

**Proposed policy pending explicit approval.** [Full verification](../workflows/verify.yml) remains unchanged, including Windows Adapters and three red Reference jobs. Keep all existing required checks and investigate mapping failures separately. [Release verification](../workflows/release-verify.yml) runs Engine, CLI (including both package builds and consumer tests), FHIR and the complete unfiltered Reference project on Linux, Windows and macOS. Publication requires all 12 successful jobs in the latest manual release run on the exact protected tip. A PR run, packaging alone or a green full workflow cannot authorize it.

### Evidence for the proposed baseline

[PR #28](https://github.com/servicewell/flc-engine/actions/runs/50020342741) and [PR #30](https://github.com/servicewell/flc-engine/actions/runs/50056785768) each reported the same 60 failures on every OS. [The baseline](reference-baseline.json) lists full theory names with arguments and diagnostic evidence. The 44 C-CDA and 14 HL7v2 failures are FHIR deserialization errors. Two STU3 Questionnaire conversions fail JSON postprocessing. These results remain failures. No mapping or clinical correction is proposed.

The comparison requires exit 1, a complete failed TRX, 2,405 distinct test IDs, 2,345 passes, zero skips or runner errors and exact agreement between the xUnit failure log and results. The inventory digest covers all ordinal-sorted display names joined with LF, including repeated Windows names. The full theory paths render differently under xUnit on Windows and Unix. Each failing name is unique on both. Diagnostics retain parser details while sorting simultaneous errors and excluding the generated JSON payload after a tokenizer error. Inspect the raw TRX and job summaries. A fix, additional failure, changed diagnostic, inventory change or baseline edit blocks the gate until separately investigated, reviewed and repinned. Never regenerate from a candidate failure to unblock release.

A second SHA-256 binds all 2,405 cases to their xUnit test IDs, outcomes and display names. Each row is `testId outcome testName`, sorted ordinally and joined with LF without a final newline, encoded as UTF-8. [The original #30 reports](https://github.com/servicewell/flc-engine/actions/runs/50063309765) and [the #34 reports before this change](https://github.com/servicewell/flc-engine/actions/runs/50094129003) agree on the Windows digest and on the shared Linux and macOS digest. The pinned baseline file is unchanged. Review any change in the runner, serialization or case identities before updating either digest.

The runner uses complete serialized arguments for the ID even when it shortens the displayed path. The regression check uses IDs from xUnit 2.4.1 with the Visual Studio adapter 2.4.3 for the CCD parser theory. Changing only the file suffix from `CDAR2.1.ccda` to `CDAR2.2.ccda` gives the same visible name and a different ID. The guard rejects that substitution and a swap of two existing IDs on disposable TRX copies.

Both archive checks enforce exact file inventories and inspect assembly resources and references. The only allowed Engine resources are its messages and JSON meta-schema. No C-CDA, HL7v2 or STU3-to-R4 mapping trees or optional package and template adapters belong in either distribution. Full verification continues to exercise those sources.

## Administrator settings

1. Preserve existing rules and review changes to the workflow and release tooling. Keep the Trusted Publishing policy bound to `servicewell/flc-engine`, `publish.yml` and `nuget-production`. Confirm the [NuGet.org policy](https://learn.microsoft.com/en-us/nuget/nuget-org/trusted-publishing) for owner `servicewell` and the exact package IDs `Servicewell.FLC.Engine` and `Servicewell.FLC.Cli`. Confirm that the policy permits creation of both new IDs. Keep this policy scoped to these two products.
2. In **Settings → Environments → nuget-production**, require independent human reviewers, enable **Prevent self-review** and disable administrator bypass. Select only the exact protected branch `public/main` with one branch rule and no tags. The workflow checks these settings before staging and again after approval.
3. In **Settings → Secrets and variables → Actions → Variables**, use repository variables only. Leave `FLC_RELEASE` unset until the rights holder and release authority have approved distribution, including access to the staged Actions artifact. Set `NUGET_USER` to the NuGet profile name of the policy creator who represents `servicewell`. Confirm current membership and use the profile name instead of an email address. No environment variables or publishing secrets need manual configuration. GitHub supplies the job token and OIDC runtime values.

## Release record

Approve each target separately at its exact revision. The CLI embeds the Engine. It can ship without a public Engine package. Symbols are excluded from publication. Record a distinct review decision for the pinned reference baseline in each request.

Set `FLC_RELEASE` to **one** JSON object for the selected target. Replace every placeholder. Use lowercase hexadecimal for SHA values. Record IDs must be 3–100 characters, begin with a letter or digit and use only ASCII letters, digits, dot, underscore, slash or hyphen. Use distinct `rights` and `release` IDs. Keep records private and confirm the underlying approvals independently. The workflow checks the references only.

### Target `engine`

```json
{
  "owner": "servicewell",
  "file": "Servicewell.FLC.Engine.1.0.0.nupkg",
  "sha": "<approved 40-character commit SHA>",
  "rights": "<rights record ID>",
  "release": "<release record ID>",
  "baselineReview": "<baseline review record ID>",
  "baselineSha256": "dc6021c3b29eb8e6c463d5d1cd14a2013a03c9dd2ea0dcc6638785399cc92ee5",
  "components": {
    "engineNet10": "<net10.0 Engine DLL SHA-256>",
    "engineNet8": "<net8.0 Engine DLL SHA-256>"
  }
}
```

### Target `cli`

```json
{
  "owner": "servicewell",
  "file": "Servicewell.FLC.Cli.1.0.0.nupkg",
  "sha": "<approved 40-character commit SHA>",
  "rights": "<rights record ID>",
  "release": "<release record ID>",
  "baselineReview": "<baseline review record ID>",
  "baselineSha256": "dc6021c3b29eb8e6c463d5d1cd14a2013a03c9dd2ea0dcc6638785399cc92ee5",
  "components": {
    "engineNet10": "<net10.0 Engine DLL SHA-256>",
    "cli": "<CLI payload SHA-256>"
  }
}
```

## Release procedure

Use the verification-only summary and [Test-Components.ps1](Test-Components.ps1) to independently reproduce each approved digest. The Engine values hash the raw framework-specific DLLs. The CLI digest covers the 56 installed runtime files, including its Engine, excluding NuGet’s launcher metadata. For each tree, sort relative archive paths by ordinal value and hash the UTF-8 lines `<lowercase SHA-256>  <relative path>` joined by LF without a final newline. Record reviewed values for this build. Never copy values from another build on version alone. The workflow compares the actual components before staging and again on the checksum-approved download before authentication.

1. Run [release-verify.yml](../workflows/release-verify.yml) manually on the approved `public/main` tip. Require full success. Use [publish.yml](../workflows/publish.yml) with the default `target=verify` to inspect packaging and checksums without uploading artifacts or requesting OIDC. Review dependency hashes, file lists and licenses.
2. Only after authorization, set the record and dispatch `publish.yml` on that same tip with the selected target. A separate [deployment reviewer](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/review-deployments) must inspect the staged file, compute its SHA-256, check both approvals and submit the exact comment `approve <filename> <lowercase-sha256>`. Reject any mismatch.
3. The publishing job checks the reviewed bytes again and publishes without rebuilding. Start a fresh dispatch if a run fails or the three-day artifact expires. Verify the registry identity and contents, record the run, revision and checksums, and clear `FLC_RELEASE` after the release.

Offline checks use `node --test .github/release/gate.test.mjs` and `actionlint .github/workflows/publish.yml`.
