# Repository Agent Rules — Mac-QuickShare

## Scope & Platform Target
- **Apple Silicon (`arm64`) only** on macOS 14+. `build.sh` and `package.sh` default to `MAC_QUICKSHARE_ARCH=arm64` and reject non-`arm64` targets. Do not add Intel (`x86_64`) or universal binaries unless explicitly asked.
- There is no Xcode project; SwiftPM (`Package.swift`) plus `build.sh` and `package.sh` are the canonical build and packaging entry points.
- Signing is ad-hoc (`codesign --force --deep --sign -`); apps are **not notarized**.

## Verification
- **CI-safe build & self-test:** `./build.sh --test` (builds debug `arm64` `.app`, strict-verifies ad-hoc signature, and runs `--self-test` covering protocol codecs, CryptoKit crypto, QR rendering, and localhost loopback handshake).
- **Packaging check:** `./package.sh` (builds release `arm64` `.app`, verifies `lipo -archs` == `arm64` and `codesign --verify --deep --strict`, creates `.dmg`, `.zip`, and `SHA256SUMS.txt`; set `MAC_QUICKSHARE_RELEASE_DIR` when testing locally so tracked files under `release/` are not overwritten unintentionally).
- **Physical-Mac-only checks (not run in GitHub Actions):** `--window-test` (AppKit window lifecycle, live Bonjour `NetService` discovery, `quickshare://` handoff), `--receive-test [secs]`, `--screenshot <path>`, and real Wi-Fi LAN / hotspot discovery + two-way Android Quick Share transfers.

## GitHub Actions & Release Policy
- Workflow: `.github/workflows/build-and-package.yml` (**Build and Package**).
- Trigger policy: **manual `workflow_dispatch` only** (`on: workflow_dispatch`, `permissions: contents: read`). Never add `push`, `pull_request`, `schedule`, or other automatic triggers, never publish GitHub Releases, and never use secrets or live accounts in CI.
- Standard workflow after committing and pushing to `main`: trigger **Actions → Build and Package → Run workflow** (or `gh workflow run build-and-package.yml --ref main`). See [docs/releasing.md](docs/releasing.md) for full details.
