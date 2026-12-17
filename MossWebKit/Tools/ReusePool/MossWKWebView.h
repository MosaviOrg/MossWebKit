//
//  MSWKWebView.h
//  MossWebKit
//

#import <WebKit/WebKit.h>
#import "../WebViewExtension/WKWebViewExtension.h"
#import "MossWKWebViewPool.h"

@interface MossWKWebView : WKWebView<MossWKWebViewReuseProtocol>

@property (nonatomic, weak, readwrite) id holderObject;
@property (nonatomic, strong, readonly) NSDate *recycleDate;

+ (instancetype)webView;

+ (WKWebViewConfiguration *)defaultConfiguration;

#pragma mark - load request
- (void)moss_loadRequestURLString:(NSString *)urlString;

- (void)moss_loadRequestURL:(NSURL *)url;

- (void)moss_loadRequestURL:(NSURL *)url cookie:(NSDictionary *)params;

- (void)moss_loadRequest:(NSURLRequest *)requset;

- (void)moss_loadHTMLTemplate:(NSString *)htmlTemplate;

#pragma mark - Cache
+ (void)moss_clearAllWebCache;

#pragma mark - UserAgent
- (void)moss_syncCustomUserAgentWithType:(CustomUserAgentType)type customUserAgent:(NSString *)customUserAgent;

#pragma mark - register intercept protocol
/// Deprecated; calling it has no effect.
/// NSURLProtocol interception on WKWebView relied on WebKit private API (rejected by App Store review) and has been removed;
/// the library's internal post: / kwebkit: schemes are handled by the WKURLSchemeHandler registered in +defaultConfiguration.
+ (void)moss_registerProtocolWithHTTP:(BOOL)supportHTTP
                    customSchemeArray:(NSArray<NSString *> *)customSchemeArray
                     urlProtocolClass:(Class)urlProtocolClass
    __attribute__((deprecated("No-op. post:/kwebkit: are handled by WKURLSchemeHandler in +defaultConfiguration.")));

/// Deprecated; calling it has no effect.
+ (void)moss_unregisterProtocolWithHTTP:(BOOL)supportHTTP
                      customSchemeArray:(NSArray<NSString *> *)customSchemeArray
                       urlProtocolClass:(Class)urlProtocolClass
    __attribute__((deprecated("No-op. post:/kwebkit: are handled by WKURLSchemeHandler in +defaultConfiguration.")));

@end
