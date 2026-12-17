# Engine and CLI release checklist

**Publication is on hold for both products.** Preserve [the distribution hold in PR #28](https://github.com/servicewell/flc-engine/pull/28). Confirm inbound rights and attribution for #7, #9, #10 and manual import #16.

A red Reference job **blocks Engine and CLI publication**. [verify.yml](../workflows/verify.yml) includes Reference on all three platforms. [The previous run](https://github.com/servicewell/flc-engine/actions/runs/50020342741) failed those jobs with 60 failures per platform. [The release check](gate.mjs) requires the latest manual verification on the exact protected branch tip to conclude `success`. A successful PR run or packaging check alone cannot satisfy it. There is no waiver.

## Administrator settings

1. Preserve existing rules and review changes to the workflow and release tooling. Keep the Trusted Publishing policy bound to `servicewell/flc-engine`, `publish.yml` and `nuget-production`. Confirm the [NuGet.org policy](https://learn.microsoft.com/en-us/nuget/nuget-org/trusted-publishing) for owner `servicewell` and the exact package IDs `Servicewell.Fhir.Liquid.Converter` and `Servicewell.Fhir.Liquid.Converter.Tool`. Check that the first intended version is permitted.
2. In **Settings → Environments → nuget-production**, require independent human reviewers, enable **Prevent self-review** and disable administrator bypass. Select only the exact protected branch `public/main` with one branch rule and no tags. The workflow checks these settings before staging and again after approval.
3. In **Settings → Secrets and variables → Actions → Variables**, use repository variables only. Leave `FLC_RELEASE` unset until the rights holder and release authority have approved distribution, including access to the staged Actions artifact. Set `NUGET_USER` to the NuGet profile name of the policy creator who represents `servicewell`. Confirm current membership and use the profile name instead of an email address. No environment variables or publishing secrets need manual configuration. GitHub supplies the job token and OIDC runtime values.

## Release record

Release Engine and CLI separately. Confirm the CLI contains the cleared Engine source. For CLI, hash the reviewed Engine package downloaded from NuGet.org after signing. The workflow excludes symbols.

Set `FLC_RELEASE` to **one** JSON object for the selected target. Replace every placeholder. Use lowercase hexadecimal for SHA values. Record IDs must be 3–100 characters, begin with a letter or digit and use only ASCII letters, digits, dot, underscore, slash or hyphen. Use distinct `rights` and `release` IDs. Keep records private and confirm the underlying approvals independently. The workflow checks the references only.

### Target `engine`

```json
{
  "owner": "servicewell",
  "file": "Servicewell.Fhir.Liquid.Converter.1.0.0.nupkg",
  "sha": "<approved 40-character commit SHA>",
  "rights": "<rights record ID>",
  "release": "<release record ID>"
}
```

### Target `cli`

```json
{
  "owner": "servicewell",
  "file": "Servicewell.Fhir.Liquid.Converter.Tool.1.0.0.nupkg",
  "sha": "<approved 40-character commit SHA>",
  "rights": "<rights record ID>",
  "release": "<release record ID>",
  "engineSha256": "<signed Engine 1.0.0 download SHA-256>"
}
```

## Release procedure

Engine 1.0.0 → CLI 1.0.0 → Agent Skills 1.0.1 → MCP 0.2.0 → VS Code 1.5.0.

1. Run [verify.yml](../workflows/verify.yml) manually on the approved `public/main` tip. Require full success. Use [publish.yml](../workflows/publish.yml) with the default `target=verify` to inspect packaging and checksums without uploading artifacts or requesting OIDC. Review dependency hashes, file lists and licenses.
2. Only after authorization, set the record and dispatch `publish.yml` on that same tip with the selected target. A separate [deployment reviewer](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/review-deployments) must inspect the staged file, compute its SHA-256, check both approvals and submit the exact comment `approve <filename> <lowercase-sha256>`. Reject any mismatch.
3. The publishing job checks the reviewed bytes again and publishes without rebuilding. Start a fresh dispatch if a run fails or the three-day artifact expires. Verify the registry identity and contents, record the run, revision and checksums, and clear `FLC_RELEASE` before advancing.

Offline checks use `node --test .github/release/gate.test.mjs` and `actionlint .github/workflows/publish.yml`.
