# Custom URL Scheme Migration for iOS 26

## Background

The original implementation handled `post:` requests and `kwebkit:` reusable
WebView pages through `NSURLProtocol` and a private WebKit registration API. The
existing registration logic skipped custom schemes on iOS 26, so neither loading
path could keep using its original handler.

## Approach

- On all system versions (iOS 15+), `WKURLSchemeHandler` (`MossURLSchemeHandler`) is configured for `post:` and `kwebkit:` before `MossWKWebView` is created (`+[MossWKWebView defaultConfiguration]`).
- The WebView pool, request conversion, and public URL loading APIs keep their existing call patterns.

## 0.1.4: Private API Removal (App Store Review Guideline 2.5.1)

Below iOS 26, 0.1.3 still routed WKWebView through `NSURLProtocol` using the
private `registerSchemeForCustomProtocol:` / `unregisterSchemeForCustomProtocol:`
APIs of `WKBrowsingContextController`, and App Store review rejected it for
using non-public APIs. Starting with 0.1.4:

- `NSURLProtocol+WebKitSupport` (where the private API was called) is removed.
- Below iOS 26, `MossURLSchemeHandler` is also used, matching iOS 26 behavior.
- The following public methods remain as **no-op** implementations marked deprecated, for source compatibility only:
  - `+[WKWebView registerSupportProtocolWithHTTP:customSchemeArray:]` / `unregister…`
  - `+[MossWKWebView moss_registerProtocolWithHTTP:customSchemeArray:urlProtocolClass:]` / `moss_unregister…`
  - `-[MossWebViewController registerSupportProtocolWithHTTP:schemes:protocolClass:]` / `unregister…`
- Intercepting WKWebView http/https requests through `NSURLProtocol` is no longer supported (`WKURLSchemeHandler` cannot register http/https).
- Callers that create their own `WKWebViewConfiguration` must start from `+[MossWKWebView defaultConfiguration]`; otherwise `post:` / `kwebkit:` cannot load.

Callers do not need to change how they create `MossWebViewController`:

```objective-c
MossWebViewController *webVC = [[MossWebViewController alloc] initWithURLString:@"https://example.com"];
[self.navigationController pushViewController:webVC animated:YES];
```

This change only covers the `post:` and `kwebkit:` schemes used inside the
library; it does not provide a general-purpose custom scheme handler.

## 0.2.0: JavaScript Bridge Removal and Navigation Hardening

- The JavaScript bridge is removed: `MOSSJSBridge.js` is no longer injected,
  the `WKNativeMethodMessage` script message handler is no longer registered,
  and the following types are deleted:
  - `WKMessageHandlerDispatch` (including `+registerTargetClass:forTargetName:`
    and `-performTarget:action:params:shouldCacheTarget:`)
  - `WKCallNativeMethodMessageHandler`
  - `WKMessageHandlerProtocol`
  - `WKMessageHandlerHelper`

  Pages loaded in `MossWKWebView` can no longer call native code through
  `window.MOSSJSBridge`. Hosts that need a bridge must register their own
  `WKScriptMessageHandler` on the configuration.
- `MossWebViewController` asks the user to confirm before opening `mailto:`,
  `tel:`, `telprompt:`, and other non-web URL schemes in another app.
- `https://itunes.apple.com/` links are no longer cancelled silently; they load
  like any other HTTPS link.
- The `post:` scheme handler only serves requests created by
  `MossWebViewController`'s POST loading path. Each request carries a one-time
  token issued by `-[MossURLSchemeHandler authorizePostRequest:]`, so pages
  cannot trigger `post:` requests themselves and a reloaded POST page is not
  submitted again.
- Diagnostic `NSLog` output is limited to DEBUG builds.

## 0.2.1: Legacy URL Protocol Removal (SEC-173)

- `MossWKCustomProtocol` (`.h` / `.m`) is deleted. It forwarded `post:`
  requests without any token check and crashed when the `oldScheme` header was
  missing; it has not been used since 0.1.4. Remove any remaining references to
  it (registering it had no effect anyway).
- `MossURLSchemeHandler` now rejects a `post:` request whose `oldScheme` header
  is missing or is not `http` / `https`, even if it carries a valid token. The
  request fails without making a network request instead of being passed through
  unchanged.
- `MossWebViewController` only loads POST requests whose URL scheme is `http`
  or `https`.
