# Releasing & GitHub Actions — Mac-QuickShare

Mac-QuickShare targets **Apple Silicon (`arm64`) only** on macOS 14 or later. Packaged builds are **ad-hoc signed** (`codesign --force --deep --sign -`) and **not notarized**.

## Manual GitHub Actions Workflow

- **Workflow name:** `Build and Package`
- **Workflow file:** `.github/workflows/build-and-package.yml`
- **Trigger:** Manual `workflow_dispatch` only (`permissions: contents: read`). There are no automatic `push`, `pull_request`, or `schedule` triggers, no secrets or live accounts, and no automatic GitHub Release publishing.
- **Runner:** `macos-15` (`arm64`) with `DEVELOPER_DIR=/Applications/Xcode_16.4.app/Contents/Developer`.

### Triggering a Build

After committing and pushing changes to `main`:

1. In GitHub: open **Actions → Build and Package → Run workflow**, ensure **Use workflow from** is `Branch: main`, and click **Run workflow**.
2. Or via the GitHub CLI:
   ```bash
   gh workflow run build-and-package.yml --ref main
   gh run watch --exit-status
   ```

### What Runs on GitHub

1. Checks out the repository (`actions/checkout`, `persist-credentials: false`).
2. Verifies the runner is `arm64` and logs `xcodebuild -version` and `swift --version`.
3. Runs `./build.sh --test` (debug `arm64` build, ad-hoc sign + strict codesign check, and `--self-test` covering wire codecs, CryptoKit ECDH/HKDF/AES-GCM, QR image generation, and a full localhost `NWListener` + `NWConnection` multi-file loopback transfer).
4. Runs `./package.sh` into a temporary release directory to build the release `arm64` `.app`, verifies `lipo -archs` returns `arm64` only, runs `codesign --verify --deep --strict`, executes `--self-test` on the release binary, and produces `Mac-QuickShare-<version>.dmg`, `Mac-QuickShare-<version>.zip`, and `SHA256SUMS.txt`.
5. Verifies `shasum -a 256 -c SHA256SUMS.txt`, extracts the `.zip` to verify the bundled `.app` (`lipo -archs` and `codesign --verify --deep --strict`), and runs `hdiutil verify` on the `.dmg`.
6. Uploads the `Mac-QuickShare-macos-arm64` artifact with `retention-days: 7`.

## Downloading and Installing the Artifact

Prebuilt installers are published on [GitHub Releases](https://github.com/manikpruthi/Mac-QuickShare/releases/latest). To download a fresh build from a manual Actions run instead:

1. Open the finished **Build and Package** workflow run in GitHub Actions and download **`Mac-QuickShare-macos-arm64`** (expires after 7 days), or download via CLI:
   ```bash
   gh run download <run-id> -n Mac-QuickShare-macos-arm64 -D ./Mac-QuickShare-artifact
   cd ./Mac-QuickShare-artifact
   shasum -a 256 -c SHA256SUMS.txt
   ```
2. Install either from `Mac-QuickShare-<version>.dmg` (mount and drag `Mac-QuickShare.app` to `Applications`) or by unzipping `Mac-QuickShare-<version>.zip` and moving `Mac-QuickShare.app` to `Applications`.
3. **First launch (ad-hoc signed / not notarized):** macOS Gatekeeper blocks a plain double-click because the app is ad-hoc signed and not notarized. Right-click **Mac-QuickShare.app → Open** and confirm **Open** (or use **System Settings → Privacy & Security → Open Anyway**).
4. Grant **Local Network** permission when prompted so Bonjour/mDNS discovery and receiving work.

## Local Packaging

To build and package locally on an Apple Silicon Mac:

```bash
./build.sh --test
./package.sh
```

By default `package.sh` outputs `Mac-QuickShare-<version>.dmg`, `Mac-QuickShare-<version>.zip`, and `SHA256SUMS.txt` under `release/` (gitignored). Set `MAC_QUICKSHARE_RELEASE_DIR` to write to another directory.

## What Still Needs a Physical Mac

Headless CI runners cannot test live local-network hardware or interactive Android interop. Run these checks locally on a physical Mac:

- `./build.sh` followed by `"$HOME/Library/Caches/MacQuickShareBuild/Mac-QuickShare.app/Contents/MacOS/Mac-QuickShare" --window-test` (AppKit Send window lifecycle, Bonjour `NetService` advertisement/discovery, `quickshare://` handoff).
- `--receive-test [secs]` and `--screenshot <path>`.
- Live `_FC9F5ED42C8A._tcp` mDNS discovery (`dns-sd -B _FC9F5ED42C8A._tcp local`), Local Network TCC prompt, QR-code wake, PIN confirmation UI, and two-way file/text transfers with a real Android phone over Wi-Fi LAN or hotspot.
