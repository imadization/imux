---
name: release
description: Prepare an imux release: version bump, changelog, signed and notarized build, GitHub release draft. Use when the maintainer asks to cut a release. Stops before anything is published.
disable-model-invocation: true
---

# Release

Everything here prepares; the maintainer publishes. Ask before every step marked **(ask)**.

1. Check `main` is clean and CI is green. Run `swift test --package-path Packages/ImuxCore`.
2. Bump `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `Config/App.xcconfig`.
3. Write `CHANGELOG.md` entries from merged PRs since the last tag, in plain words for users.
4. Archive: `xcodebuild archive -project imux.xcodeproj -scheme imux -configuration Release -archivePath build/imux.xcarchive`
   (needs the maintainer's team in `Config/Local.xcconfig`).
5. Export with Developer ID, then notarize with `xcrun notarytool submit ... --wait` using a
   keychain profile the maintainer set up, and staple. **(ask)**
6. Make the DMG and checksum. Sparkle feed update comes later, when Sparkle is added.
7. Commit the version and changelog, tag `vX.Y.Z`. **(ask before pushing)**
8. Draft the GitHub release with the DMG attached, as a draft. **(ask)**
9. App Store: upload the build for TestFlight only. **Submitting for App Review is always the maintainer's step.**
