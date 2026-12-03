# Build and Verification Report

This file records actual evidence. It is updated only with real run results.

## Current status

| Check | Status | Evidence |
|---|---|---|
| Source complete | Yes | 32 Swift source/test files; see repository |
| Local Windows compile | Not possible | No Xcode/iOS SDK on Windows; Swift 6.4.3 toolchain installed for syntax parsing only |
| GitHub Actions macOS build | Pending | First build not yet run |
| XcodeGen project generation | Pending | Runs in CI |
| Unit tests on iPad Simulator | Pending | Tests workflow not yet run |
| IPA artifact produced | Pending | Build not yet run |
| Physical iPad install | Not tested | Requires user's iPad + Apple ID signing |
| Device-tested PencilKit/PDF behaviour | Not tested | Requires physical iPad |

## Environment

- Development OS: Windows (`win32`)
- Git: 2.55.0
- GitHub CLI: 2.106.0 (authentication required)
- Node: 24.20.0 (only used for icon generation)
- No Mac, no local Xcode
- Deployment target: iPadOS 17.0
- Target device family: iPad only
- Bundle ID: `com.codenote.app`

## Pipeline evidence

When the first build runs, record:

- GitHub Actions run URL
- Commit SHA
- Runner macOS/Xcode version
- Build result
- IPA filename + size + SHA-256
- Artifact name
- Unit test count/result
- Compiler warnings/errors and fixes

## Test coverage summary (planned)

Automated unit tests:

- ZIP round-trip with binary, nested, and Thai filenames
- Unsafe ZIP path rejection
- CRC-32 known vector
- Atomic storage write/read/delete
- Storage file enumeration and sizes
- Paper geometry for all templates
- SwiftData page ordering, cascade delete, search strings
- Backup manifest Codable round-trip

Not automatable in this environment without a simulator/device:

- PencilKit stroke latency and Apple Pencil behaviour
- PDFKit page render fidelity and export
- Tab-aligned table rendering
- Photos/Files pickers
- Share sheet and free-account signing
- Split View / Stage Manager layouts

## Honesty policy

A feature is only called **device tested** after it has been exercised on a physical iPad. Simulator tests are called **simulator tested**. A green CI build proves compilation and unit tests, not touch behaviour or installation.
