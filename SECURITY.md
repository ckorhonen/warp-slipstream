# Security policy

## Supported versions

Security fixes are considered for the latest stable release. If you find a problem in a preview or a source build, include its tag or commit in your report.

## Verify a Mac download

Use [GitHub Releases](https://github.com/ckorhonen/warp-slipstream/releases). For the stable ZIP, download `SHA256SUMS` from the same release. Run these commands in the download folder and compare the first result with the ZIP entry in that file. Unzip the archive before running the last two checks.

```sh
shasum -a 256 "slipstream-macOS.zip"
codesign --verify --strict --verbose=2 "Slipstream.saver"
xcrun stapler validate "Slipstream.saver"
```

The last check requires Apple's developer tools. If a checksum differs or verification fails, leave the saver uninstalled and report the release tag and filename. Local builds use an ad hoc signature and have no notarization ticket.

## Reporting a vulnerability

Please do not open a public issue or pull request with vulnerability details,
proofs of concept, credentials, or personal information.

Use GitHub's private vulnerability reporting flow from the repository's
**Security** tab when it is available. This creates a private report that can
be discussed without publishing the report contents.

If private vulnerability reporting is unavailable, open a minimal public issue
asking the maintainer for a private contact channel. Do not include the
vulnerability details in that issue.

Please include the affected release or commit, the affected platform and
hardware when relevant, reproduction steps, and the impact. Allow reasonable
time for investigation and a fix before public disclosure.
