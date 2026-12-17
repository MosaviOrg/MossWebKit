# MossWebKit

A `WKWebView` wrapper SDK used by the Mosavi iOS app.

## Requirements

- iOS 15 or later
- Swift Package Manager

## Installation

Add this Swift package in Xcode:

```text
https://github.com/MosaviOrg/MossWebKit.git
```

Then add the `MossWebKit` product to the App target.

The Mosavi iOS app wraps `MossWebViewController` with its own business layer, such as:
- WebViewController
- WebNavigationController
- WebTransitionAnimator
- ...

## Changes from upstream

- Customized parts of the UI
- Bug fixes

See [MIGRATION.md](MIGRATION.md) for the custom URL scheme migration.

## License

Copyright (C) 2026 Mosavi

MossWebKit is licensed under the GNU Affero General Public License v3.0. See
[LICENSE](LICENSE). It is derived from
[JXBWKWebView](https://github.com/xiubojin/JXBWKWebView), which remains
subject to its original MIT License; see
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Code of Conduct and Trademarks

Everyone taking part in this project is expected to follow the
[Code of Conduct](CODE_OF_CONDUCT.md). "Mosavi", the Mosavi logo, and the
Mosavi app icons are trademarks and are not licensed under the AGPL; see
[TRADEMARKS.md](TRADEMARKS.md) before publishing a fork.
