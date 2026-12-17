//
//  MSWKWebView.m
//  MossWebKit
//

#import "MossWKWebView.h"
#import "MossURLSchemeHandler.h"

@implementation MossWKWebView

#pragma mark - Life Cycle
- (instancetype)initWithFrame:(CGRect)frame
                configuration:(WKWebViewConfiguration *)configuration {
    if (self = [super initWithFrame:frame configuration:configuration]) {
        // nil means this instance has only been prewarmed and has not hosted an actual page yet.
        _recycleDate = nil;
        [self config];
    }
    return self;
}

#pragma mark - override
- (BOOL)canGoBack {
    if ([self.backForwardList.backItem.URL.absoluteString caseInsensitiveCompare:kWKWebViewReuseUrlString] == NSOrderedSame ||
        [self.URL.absoluteString isEqualToString:kWKWebViewReuseUrlString]) {
        return NO;
    }
    return [super canGoBack];
}

- (BOOL)canGoForward {
    if ([self.backForwardList.forwardItem.URL.absoluteString caseInsensitiveCompare:kWKWebViewReuseUrlString] == NSOrderedSame ||
        [self.URL.absoluteString isEqualToString:kWKWebViewReuseUrlString]) {
        return NO;
    }
    return [super canGoForward];
}

- (void)dealloc{
    //Remove user scripts
    [self.configuration.userContentController removeAllUserScripts];
    //Stop loading
    [self stopLoading];
    //Clear the dispatcher
    [self unUseExternalNavigationDelegate];
    //Clear related delegates
    [super setUIDelegate:nil];
    [super setNavigationDelegate:nil];
    //Set the holder to nil
    _holderObject = nil;
#if DEBUG
    NSLog(@"MSWKWebView dealloc");
#endif
}

#pragma mark - Configuration
- (void)config {
    self.backgroundColor = [UIColor clearColor];
    self.scrollView.backgroundColor = [UIColor clearColor];
}

#pragma mark - MSWKWebViewReuseProtocol
//About to be reused
- (void)webViewWillReuse{
    _recycleDate = nil;
    [self useExternalNavigationDelegate];
}

//Recycled
- (void)webViewEndReuse{
    _recycleDate = NSDate.new;
    _holderObject = nil;
    self.scrollView.delegate = nil;
    [self stopLoading];
    [self unUseExternalNavigationDelegate];
    [super setUIDelegate:nil];
    [super clearBrowseHistory];
    [self loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:kWKWebViewReuseUrlString]]];
}

#pragma mark - public method
- (void)moss_loadRequestURLString:(NSString *)urlString {
    [self moss_loadRequestURL:[NSURL URLWithString:urlString]];
}

- (void)moss_loadRequestURL:(NSURL *)url {
    [self moss_loadRequestURL:url cookie:nil];
}

- (void)moss_loadRequestURL:(NSURL *)url cookie:(NSDictionary *)params {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    __block NSMutableString *cookieStr = [NSMutableString string];
    if (params) {
        [params enumerateKeysAndObjectsUsingBlock:^(NSString* _Nonnull key, NSString* _Nonnull value, BOOL * _Nonnull stop) {
             [cookieStr appendString:[NSString stringWithFormat:@"%@ = %@;", key, value]];
        }];
    }
    if (cookieStr.length > 1) [cookieStr deleteCharactersInRange:NSMakeRange(cookieStr.length - 1, 1)];
    [request addValue:cookieStr forHTTPHeaderField:@"Cookie"];
    [self moss_loadRequest:request.copy];
}

- (void)moss_loadRequest:(NSURLRequest *)requset {
    [super loadRequest:requset];
}

- (void)moss_loadHTMLTemplate:(NSString *)htmlTemplate {
    [super loadHTMLString:htmlTemplate baseURL:nil];
}

#pragma mark - Cache
+ (void)moss_clearAllWebCache {
    [super clearAllWebCache];
}

#pragma mark - UserAgent
- (void)moss_syncCustomUserAgentWithType:(CustomUserAgentType)type customUserAgent:(NSString *)customUserAgent {
    [super syncCustomUserAgentWithType:type customUserAgent:customUserAgent];
}

#pragma mark - register intercept protocol
// Deprecated: NSURLProtocol interception for WKWebView relied on private API and has been removed.
// post: and kwebkit: are handled by the MossURLSchemeHandler registered in +defaultConfiguration; this no-op is kept for compatibility with existing callers.
+ (void)moss_registerProtocolWithHTTP:(BOOL)supportHTTP
                    customSchemeArray:(NSArray<NSString *> *)customSchemeArray
                     urlProtocolClass:(Class)urlProtocolClass {
}

+ (void)moss_unregisterProtocolWithHTTP:(BOOL)supportHTTP
                      customSchemeArray:(NSArray<NSString *> *)customSchemeArray
                       urlProtocolClass:(Class)urlProtocolClass {
}


+ (instancetype)webView {
    MossWKWebView *webView = [[MossWKWebView alloc] initWithFrame:CGRectZero
                                                    configuration:[self defaultConfiguration]];
    return webView;
}


+ (WKWebViewConfiguration *)defaultConfiguration {
    WKWebViewConfiguration *configuration = [[WKWebViewConfiguration alloc] init];
    // On all OS versions, the library's internal post: and kwebkit: schemes are handled with the public WKURLSchemeHandler API.
    // The private WKBrowsingContextController registration API previously used below iOS 26 causes App Store rejection (Guideline 2.5.1).
    MossURLSchemeHandler *handler = [MossURLSchemeHandler sharedHandler];
    [configuration setURLSchemeHandler:handler forURLScheme:MossURLSchemeHandlerPostScheme];
    [configuration setURLSchemeHandler:handler forURLScheme:kWKWebViewReuseScheme];
    if ([configuration respondsToSelector:@selector(setAllowsInlineMediaPlayback:)]) {
        [configuration setAllowsInlineMediaPlayback:YES];
    }
    if (@available(iOS 10.0, *)) {
        if ([configuration respondsToSelector:@selector(setMediaTypesRequiringUserActionForPlayback:)]){
            [configuration setMediaTypesRequiringUserActionForPlayback:WKAudiovisualMediaTypeNone];
        }
    } else if (@available(iOS 9.0, *)) {
        if ([configuration respondsToSelector:@selector(setRequiresUserActionForMediaPlayback:)]) {
            [configuration setRequiresUserActionForMediaPlayback:NO];
        }
    } else {
        if ([configuration respondsToSelector:@selector(setMediaPlaybackRequiresUserAction:)]) {
            [configuration setMediaPlaybackRequiresUserAction:NO];
        }
    }
    return configuration;
}

@end
