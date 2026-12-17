//
//  MossWebViewNetworkInterceptor.m
//  MossWebKitProject
//

#import "MossWebViewNetworkInterceptor.h"

@interface MossWebViewNetworkInterceptor ()
@property (nonatomic, strong) NSHashTable *delegates;
@end

@implementation MossWebViewNetworkInterceptor

+ (instancetype)sharedInstance {
    static MossWebViewNetworkInterceptor *interceptor = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        interceptor = [[MossWebViewNetworkInterceptor alloc] init];
    });
    return interceptor;
}

- (BOOL)shouldIntercept {
    BOOL shouldIntercept = NO;
    for (id<MossWebViewNetworkInterceptorDelegate> delegate in self.delegates) {
        if (delegate.shouldIntercept) {
            shouldIntercept = YES;
            break;
        }
    }
    return shouldIntercept;
}


- (void)addDelegate:(id<MossWebViewNetworkInterceptorDelegate>) delegate {
    [self.delegates addObject:delegate];
}

- (void)removeDelegate:(id<MossWebViewNetworkInterceptorDelegate>)delegate {
    [self.delegates removeObject:delegate];
}

- (void)handleInterceptorDataWithWebView:(WKWebView *)webView
         decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction
                         decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    for (id<MossWebViewNetworkInterceptorDelegate> delegate in self.delegates) {
        [delegate webViewNetworkInterceptorWithWebView:webView
                       decidePolicyForNavigationAction:navigationAction
                                       decisionHandler:decisionHandler];
    }
}

#pragma mark - getter
- (NSHashTable *)delegates {
    if (_delegates == nil) {
        self.delegates = [NSHashTable weakObjectsHashTable];
    }
    return _delegates;
}

@end
