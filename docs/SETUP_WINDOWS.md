# Windows Development Setup

Codenote is developed without a Mac. Windows edits source; GitHub Actions compiles it on a macOS runner.

## 1. Prerequisites

| Tool | Purpose | Install |
|---|---|---|
| Git | Version control | `winget install Git.Git` |
| GitHub CLI | Repo creation, auth, run status | `winget install GitHub.cli` |
| VS Code (recommended) | Swift editing | `winget install Microsoft.VisualStudioCode` |
| Node.js (optional) | Regenerate app icons | `winget install OpenJS.NodeJS.LTS` |

No local Xcode or iOS SDK is required. Apple Devices / iTunes is only needed later for iPad installation.

## 2. Authenticate once

```powershell
gh auth login
```

Choose **GitHub.com → HTTPS → Login with a web browser**. Do not commit tokens.

Set a local Git identity for this repository only:

```powershell
git config user.name "Your Name"
git config user.email "you@example.com"
```

## 3. Create the repository

From the repository root:

```powershell
git init
git add .
git commit -m "Initial Codenote implementation"
gh repo create codenote --private --source . --remote origin --push
```

Use `--public` instead of `--private` only if you want the source public. Public repositories receive unmetered standard GitHub-hosted Actions minutes; private repositories use the free included minutes (macOS is charged at a 10× multiplier). Codenote's pipeline is intentionally lean.

## 4. Watch the first build

```powershell
gh run list --workflow build.yml
gh run watch
```

You can also open:

```text
https://github.com/<owner>/codenote/actions
```

The build performs:

1. `brew install xcodegen`
2. `xcodegen generate` from `project.yml`
3. `xcodebuild ... -sdk iphoneos CODE_SIGNING_ALLOWED=NO`
4. Package `Payload/Codenote.app` into a `.ipa`
5. SHA-256 + artifact upload + build summary

Build logs are attached to the artifact and, on failure, to a separate log artifact. The step summary extracts compiler errors.

## 5. Download and verify the IPA

```powershell
gh run download --name "Codenote-<version>-<run-number>"
Get-FileHash .\Codenote-<version>-<run-number>.ipa -Algorithm SHA256
Get-Content .\Codenote-<version>-<run-number>.ipa.sha256
```

The hashes must match before signing.

Then follow [Install on iPad](INSTALL_IPAD.md).

## 6. Editing the app

Everything in `Sources/` is plain Swift. `project.yml` is the only project definition; never commit a generated `.xcodeproj`.

Rules of thumb:

- Keep new files under `Sources/` and they are picked up automatically.
- Keep resources under `Resources/`.
- Do not add signing secrets to the repo. The pipeline builds unsigned.
- If you change bundle identifiers, update `project.yml` and document the new ID.
- Keep deployment target at iPadOS 17.0 unless every API is re-checked.

### Versioning

- Marketing version: `VERSION` (semantic version, current `1.0.1`).
- Build number: GitHub run number.
- Tag release: `git tag v1.0.1 && git push origin v1.0.1`.
- The release workflow verifies the tag matches `VERSION`.

### Icons

The source is `tools/icon.svg`. Regenerate all iPad icon sizes with:

```powershell
cd tools
npm install
npm run icons
```

## 7. Tests

Tests run on a macOS simulator in the **Tests** workflow on pull requests or manual dispatch:

```powershell
gh workflow run tests.yml
gh run watch
```

Unit tests cover ZIP round-tripping, storage atomic writes, paper geometry, SwiftData relationships/cascade, and backup manifest coding. UI and PencilKit behavior require a simulator or device and are not unit-tested.

## 8. GitHub Actions quota

Free GitHub plan:

- Public repositories: standard macOS runners are free/unmetered.
- Private repositories: included minutes are shared; macOS consumes them at a 10× multiplier. Each build typically takes a few minutes, but repeated builds consume quota quickly.
- Artifacts are retained for 14 days (7 days for failed logs).
- Tests are not run on every push, to conserve minutes. Run them before a release.

You can download build logs and artifacts from the Actions UI without a Mac.

## 9. Optional: local Mac

If you later get access to a Mac:

```bash
brew install xcodegen
xcodegen generate
open Codenote.xcodeproj
```

Or via CLI:

```bash
xcodebuild -project Codenote.xcodeproj -scheme Codenote \
  -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' build
```

## 10. Troubleshooting

| Symptom | Fix |
|---|---|
| `xcodegen: command not found` | The workflow installs it via Homebrew; if running locally, `brew install xcodegen`. |
| `No such module 'SwiftData'` | Check deployment target is iPadOS 17.0 and Xcode is recent. |
| Build succeeds but IPA install fails | Expected: the IPA is unsigned. Sign it with your own Apple ID. |
| Artifact missing | Check the build failed before packaging; download the failed build log artifact. |
| Actions quota exhausted | Wait for quota reset, use a public repo, or reduce manual runs. |
| Signature expired on iPad | Re-sign with Sideloadly using the same bundle ID. Do not delete the app unless you have a backup. |

Never post Apple ID passwords, 2FA codes, `.p12` files, or provisioning profiles in issues, commits, or build logs.
