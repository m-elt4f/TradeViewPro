# Installation, GitHub Setup & Signing Guide

## 1. Push to Your Private GitHub Repository

From the unzipped `ApexTrade/` folder:

```bash
git remote add origin https://github.com/<your-username>/ApexTrade.git
git branch -M main
git push -u origin main
```

GitHub Actions (`.github/workflows/ios-build-and-release.yml`) will immediately run on `macos-15`, generate `ApexTrade.xcodeproj` via XcodeGen, compile the app, and execute all XCTest unit tests.

## 2. Configure GitHub Secrets for Signed IPA Export

To export an **installable** signed `.ipa` from GitHub Actions, add these Secrets under **Settings → Secrets and variables → Actions**:

| Secret Name | Purpose |
|---|---|
| `APPLE_CERTIFICATE_P12_BASE64` | Base64-encoded `.p12` distribution/development certificate (`base64 -i cert.p12 \| tr -d '\n'`) |
| `APPLE_CERTIFICATE_PASSWORD` | Password used when exporting the `.p12` |
| `APPLE_PROVISIONING_PROFILE_BASE64` | Base64-encoded `.mobileprovision` matching `com.apextrade.personal.app` |
| `KEYCHAIN_PASSWORD` | Temporary keychain password created inside the CI runner |
| `APPLE_TEAM_ID` | Your 10-character Apple Developer Team ID |
| `TWELVEDATA_API_KEY` | *(Optional)* Build-time Twelve Data API key |
| `FINNHUB_API_KEY` | *(Optional)* Build-time Finnhub API key |
| `POLYGON_API_KEY` | *(Optional)* Build-time Polygon.io API key |

> **Important:** Without the 5 Apple signing secrets, CI still compiles, tests, and uploads an **unsigned** `.xcarchive` (`ApexTrade-Unsigned-Archive-NOT-Installable`). Unsigned archives cannot be installed directly on an iPhone.

## 3. Installing on Your Personal iPhone

- **Option A — Xcode (Free Apple ID or Paid Developer Account)**: Open `ApexTrade.xcodeproj` on macOS, select your Team under *Signing & Capabilities*, connect your iPhone, and press **Run**.
- **Option B — Signed Ad-Hoc IPA**: Tag a release (`git tag v1.0.0 && git push origin v1.0.0`) after setting GitHub Secrets. Download `ApexTrade-Signed-IPA` from the Actions artifact or GitHub Release and install via Apple Configurator 2, Xcode Devices window, or Finder.
- **Option C — Sideloading**: Free Apple ID signing expires every 7 days unless renewed automatically via tools such as AltStore/SideStore.
