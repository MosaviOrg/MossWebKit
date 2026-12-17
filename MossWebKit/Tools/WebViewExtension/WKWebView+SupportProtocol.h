//
//  WKWebView+SupportProtocol.h
//  MossWebKit
//

#import <WebKit/WebKit.h>

@interface WKWebView (SupportProtocol)

/**
 Deprecated; calling it has no effect.

 The original implementation used WebKit private API to route WKWebView requests through NSURLProtocol, which App Store review rejects under
 Guideline 2.5.1 (non-public API); it has been removed. To handle custom schemes, before creating the WKWebView use
 -[WKWebViewConfiguration setURLSchemeHandler:forURLScheme:] (http/https not supported).
 */
+ (void)registerSupportProtocolWithHTTP:(BOOL)supportHTTP customSchemeArray:(NSArray<NSString *> *)customSchemeArray
    __attribute__((deprecated("No-op. Use -[WKWebViewConfiguration setURLSchemeHandler:forURLScheme:] instead.")));

/**
 Deprecated; calling it has no effect.
 */
+ (void)unregisterSupportProtocolWithHTTP:(BOOL)supportHTTP customSchemeArray:(NSArray<NSString *> *)customSchemeArray
    __attribute__((deprecated("No-op. Use -[WKWebViewConfiguration setURLSchemeHandler:forURLScheme:] instead.")));

@end
