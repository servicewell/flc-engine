# Contributing to FLC Engine and CLI

## Report a problem or suggest a change

[Open an issue](https://github.com/servicewell/flc-engine/issues) before starting work. Name the product and version, operating system, runtime, steps to reproduce, expected result and actual result. Use a minimal synthetic example. Remove clinical data, credentials, private URLs and identifying logs.

- Use this tracker for Engine and CLI bugs. Community members can also submit FLC MCP and Agent Skills bug reports and improvement proposals here. Prefix the title with the product name. Changes to the MCP and Skills sources require access to their repository.
- Report editor and extension installation issues in [FLC for VS Code](https://github.com/servicewell/flc-vscode/issues).
- Report suspected vulnerabilities privately to **security@servicewell.se**. Follow the [security policy](SECURITY.md). Keep security details out of issues and pull requests.

## Propose a change

1. Fork the repository and create a branch from `public/main`.
2. Keep the change focused. Include tests for changed behavior and document compatibility effects. For terminology mappings, document the required content and how the host supplies it.
3. With PowerShell 7.4+ and the .NET 10 SDK, run `./build/Test-Gate.ps1 -Gate Engine` from the repository root. For CLI changes also run `./build/Test-Gate.ps1 -Gate CLI` with the .NET 8 and 10 runtimes installed. Leave reference baselines and release checks intact.
4. Open a pull request against `public/main`. Link the issue, summarize the change and include test results and limitations. Wait for independent review.

By participating you agree to respect the project license and code of conduct.

## License Headers

### 🆕 **New Files (Authored in this Project)**

All new files must include the following license header:

```csharp
// -------------------------------------------------------------------------------------------------
// Copyright (c) Service Well AB. All rights reserved.
// Licensed under the Apache License, Version 2.0. See LICENSE in the repo root for license information.
// -------------------------------------------------------------------------------------------------
```

---

### 🔁 **Modifications to Microsoft-originated Code**

If you modify existing files originally authored by Microsoft (MIT license),  
you must retain the MIT license notice and add the following line for your modifications:

```csharp
// -------------------------------------------------------------------------------------------------
// Modifications Copyright (c) Service Well AB.
// Modifications licensed under the Apache License, Version 2.0. See LICENSE in the repo root.
// -------------------------------------------------------------------------------------------------
```

---

## Code of Conduct

Please review and follow our [Code of Conduct](CODE_OF_CONDUCT.md).

---

## Need Help?

If you have questions, feel free to open an issue or contact the maintainers.