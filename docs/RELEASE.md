# Release signing and notarization keys

The release workflow reads these GitHub Actions repository secrets.

| Secret | Required | Description |
| --- | --- | --- |
| `MACOS_CERTIFICATE` | For signed/notarized builds | Base64-encoded Developer ID Application `.p12` export |
| `MACOS_CERTIFICATE_PASSWORD` | With certificate | Password chosen when exporting the `.p12` |
| `APPLE_ID` | For notarization | Apple Developer account email |
| `APPLE_TEAM_ID` | For notarization | Apple Developer Team ID (10 characters) |
| `APPLE_APP_PASSWORD` | For notarization | App-specific password for `notarytool` |

Without the certificate and Apple values the workflow still builds an ad-hoc signed draft release. Signing and notarization are skipped.

The app uses no entitlements file, so the workflow signs with Hardened Runtime only (`codesign --options runtime`).

## 1. Developer ID Application certificate

1. Open Xcode > Settings > Accounts.
2. Select the Apple Developer team.
3. Open Manage Certificates.
4. Create a Developer ID Application certificate.
5. Open Keychain Access > My Certificates.
6. Right-click the certificate and export it as a `.p12` file with a strong password.
7. Encode it:

```bash
base64 -i DeveloperIDApplication.p12 | pbcopy
```

8. Add the clipboard value as `MACOS_CERTIFICATE`.
9. Add the export password as `MACOS_CERTIFICATE_PASSWORD`.

The certificate must include its private key. A certificate without a private key cannot sign builds.

## 2. Team ID

Find the Team ID at developer.apple.com > Membership, or in the certificate's Organizational Unit.

Add it as `APPLE_TEAM_ID`.

## 3. App-specific password

1. Open appleid.apple.com.
2. Sign in with the Apple Developer account.
3. Open Sign-In and Security > App-Specific Passwords.
4. Generate a password named `FourGesture notarytool`.
5. Add it as `APPLE_APP_PASSWORD`.

Do not use the main Apple ID password.

## 4. Add secrets to GitHub

Repository > Settings > Secrets and variables > Actions > New repository secret.

Add each secret with the exact name above.

Optionally add a repository variable `MACOS_RUNNER` if the default runner label `xcode-27` is not available. Use `self-hosted` or another valid runner label.

## 5. Verify

Run the release workflow manually with `workflow_dispatch` and pick `patch`, `minor`, or `major`. The first release is `0.1.0`. Versions and build numbers never contain the digit `4` (see [VERSIONING.md](VERSIONING.md), Korean). The workflow runs the version check, the package tests, and the app tests, then builds, signs, notarizes, and creates a draft release with `FourGesture-<version>.zip` and its `.sha256`.

If `docs/release-notes/v<version>.md` exists, it becomes the whole release body. Otherwise the body is generated from the git log. The notes file is read from the checked-out commit, so it cannot contain the signing state or the ZIP checksum. Before publishing, edit the draft body: replace the signing state and the SHA256 placeholder in Artifacts with the real values (the generated body fills them in itself). Check:

- The app is signed with Developer ID.
- `codesign --verify --deep --strict` passes.
- The notarization status is `Accepted`.
- `stapler validate` passes.
- The ZIP SHA256 matches.

Publish the draft release only after testing on another Mac.
