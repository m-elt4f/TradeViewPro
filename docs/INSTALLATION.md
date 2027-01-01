# Build and device installation

The XcodeGen specification targets iPhones running iOS 17 or later and uses iOS 26 glass controls when available. GitHub Actions selects the latest stable installed Xcode on a standard macOS 26 runner, generates the project, resolves dependencies, tests an iPhone 17 Pro Max simulator, archives a Release build for generic iOS, and checks the IPA layout. The workflow runs on this public repository only. See [GitHub Actions usage](https://docs.github.com/en/billing/concepts/product-billing/github-actions) and [runner image details](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-Readme.md).

A successful run provides an unsigned IPA, a build log and simulator attachments. A manual run with publish enabled also creates a prerelease after the tests and archive checks pass. Signing credentials are never sent to Actions.

## Personal installation

An unsigned IPA is a build artifact. Stock iOS requires a valid signature and provisioning profile. To install for personal testing with a free Apple Account, build the same release source in Xcode on a Mac.

Trade World retains the ApexTrade project and target names. For an upgrade, keep the same signing team and effective bundle identifier as the previous installation. Removing the earlier app can erase local data.

1. Install stable Xcode 26 or later and the open-source [XcodeGen](https://github.com/yonaskolb/XcodeGen) utility. In the checkout, run `xcodegen generate --spec project.yml` and open ApexTrade.xcodeproj.
2. Sign in to your own Apple Account in Xcode Settings. In the ApexTrade target, select automatic signing, your Personal Team and a unique bundle identifier.
3. Connect and trust the iPhone. Enable Developer Mode if prompted, select the phone as the run destination and run ApexTrade. For a release-mode install, select Release for the scheme's Run action.
4. Free Personal Team provisioning profiles expire after seven days. Rebuild and reinstall from Xcode to renew. No paid membership is required for this personal testing route.

See [Apple's account and Personal Team limits](https://developer.apple.com/support/compare-memberships/) and [running on a physical device](https://developer.apple.com/documentation/xcode/running-your-app-in-simulator-or-on-a-device). Never put Apple credentials or a provisioning profile in this repository.
