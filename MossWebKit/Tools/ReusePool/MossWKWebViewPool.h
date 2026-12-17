//
//  MSWKWebViewPool.h
//  MossWebKit
//

#import <Foundation/Foundation.h>
@class MossWKWebView;

#define kWKWebViewReuseUrlString @"kwebkit://reuse-webView"
#define kWKWebViewReuseScheme    @"kwebkit"

@protocol MossWKWebViewReuseProtocol
- (void)webViewWillReuse;
- (void)webViewEndReuse;
@end

@interface MossWKWebViewPool : NSObject

/**
 Whether to prepare a reusable WebView in advance at app launch. Defaults to YES.
 When prepare=YES, WKWebView's first launch time is significantly improved.
 When prepare=NO, no reusable WebView is initialized in advance.
 */
@property(nonatomic, assign) BOOL prepare;

+ (instancetype)sharedInstance;

- (__kindof MossWKWebView *)getReusedWebViewForHolder:(id)holder;

- (void)recycleReusedWebView:(__kindof MossWKWebView *)webView;

- (void)cleanReusableViews;

@end
