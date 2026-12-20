# Firetrack

Deterministic Firebase Analytics / GA4 Admin API toolkit. A single YAML file
(`firetrack.yml`) is the source of truth: Firetrack validates it,
syncs missing GA4 custom definitions / key events / BigQuery links, and generates
type-safe Swift (iOS) or Kotlin (Android) event code from it.

## Architecture

Seven modules, strict one-directional dependencies. **Keep the boundaries strict.**

```
firetrack (exe) → FiretrackCLI → FiretrackOperations → {Configuration, GA4, SwiftGenerator, KotlinGenerator}
```

- `Sources/firetrack` — executable wrapper only. Bootstraps logging, then calls `FiretrackCommand.main()`.
- `FiretrackCLI` — ArgumentParser declarations only. `run()` methods build a request value and call `XXXRunner(...).run(...)`. Holds `Version.swift` (`firetrack --version`).
- `FiretrackOperations` — runners, output formatting (`logger`), dependency wiring, filesystem writes, logging setup. The `doctor` slot-machine animation is delegated to the external [SlotKit](https://github.com/Ryu0118/SlotKit) package.
- `FiretrackConfiguration` — Yams decoding, schema models, validation, naming conversion, GA4 desired-state extraction.
- `FiretrackGA4` — GA4 Admin API client, auth token providers, remote state, diff, apply.
- `FiretrackSwiftGenerator` — builds the Swift analytics contract with SwiftSyntax builders and renders it with `.formatted()`. SwiftParser is used only for `isValidSwiftIdentifier` (Swift keywords are backtick-escaped); there is no runtime parse check of the output. Tests parse it with SwiftParser and compile it with `swiftc`.
- `FiretrackKotlinGenerator` — string-based generation of the Kotlin (Android) analytics contract. Identifiers are checked while rendering and `KotlinSourceValidator` checks the finished source before it is returned. Depends only on `FiretrackConfiguration`, never on `FiretrackSwiftGenerator`; shared naming and parameter merging live in `FiretrackConfiguration`.

**Never** put Yams, URLSession, SwiftParser, GA4 endpoint strings, or diff logic in `FiretrackCLI`.

## Development

```bash
make setup      # nest bootstrap (lint tools) + git hooks + mise install
make build      # swift build
make test       # swift test
make format     # swiftformat (apply)
make lint       # swiftlint --strict
make my-swift-lint  # my-swift-linter (AST rules)
make periphery  # unused/redundant-public scan
make docsync    # doc/source sync check
make check      # format-lint + lint + my-swift-lint + test + docsync
```

The toolchain is pinned via `nestfile.yaml` and resolved into `.nest/bin/` by
`scripts/nest.sh`. `gitleaks` comes from `mise`.

## Conventions

- When documentation and the existing code disagree, follow the conventions used in the existing code, and in your final reply list every inconsistency you found between the documentation and the code.
- Swift 6.2, macOS 26 only. No Linux support.
- Follow `.swiftlint.yml` strictly — **0 violations**. `--strict` is enforced by hooks and CI.
- `swiftlint:disable` is **banned** (a PreToolUse hook blocks it). Fix the underlying issue.
- **No `print` / `fputs`.** All user-facing output goes through the package `logger` (swift-log).
  Result lines use `logger.info`; failures use `logger.error`. `FiretrackLogHandler` routes
  info/notice → stdout and warning+ → stderr so output stays pipeable.
- `package` access for cross-module internal API; `public` only for the genuine library surface
  (`FiretrackLogHandler`, `FiretrackLogging`). `public` declarations need doc comments (`missing_docs`).
- No file-scope `func` (`no-top-level-function`) — use a type/extension or a namespace `enum`.
- Prefer `URL(filePath:)` / `.path(percentEncoded: false)` over the deprecated path APIs.

## Design Rules

- YAML is the source of truth.
- Output must be deterministic (byte-stable for identical input).
- GA4 sync **creates missing resources only** — never delete, archive, or rename remote GA4 resources.
- Generated Swift must be valid Swift (built with SwiftSyntax builders; tests parse it with SwiftParser).
- Generated Kotlin must pass identifier checks and `KotlinSourceValidator` before it is written. Neither contract imports Firebase or a platform analytics SDK.
- Swift-only usage must stay byte-identical: new generator options never change Swift output.
- Auth resolves from `GOOGLE_OAUTH_ACCESS_TOKEN`, then `gcloud`; configured impersonation always exchanges that base credential through IAMCredentials.

## Hooks & Gates

- **pre-commit**: gitleaks + swiftformat + swiftlint --strict + my-swift-linter + docsync.
- **pre-push**: periphery scan (blocks on redundant public).
- **Claude / Codex** PostToolUse hooks run the same lint on every edit; PreToolUse guards architecture and skill files.

Activate locally with `make hooks` (or `make setup`).

## Testing

Swift Testing (`import Testing`, `@Test`, `#expect`). Test runners and configuration logic
directly; `CLIBoundaryTests` asserts the `FiretrackCLI` module stays free of implementation imports.
