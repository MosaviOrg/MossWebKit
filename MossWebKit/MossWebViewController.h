//
//  MossWebViewController.h
//  MossWebKit
//

#import <UIKit/UIKit.h>
#import "Tools/ReusePool/MossWKWebView.h"
#import "Tools/WebViewExtension/WKWebViewExtension.h"
#import "Tools/Interceptor/MossWebViewNetworkInterceptor.h"
@class MossWebViewController;

#ifndef MOSS_REQUIRES_SUPER
#if __has_attribute(objc_requires_super)
#define MOSS_REQUIRES_SUPER __attribute__((objc_requires_super))
#else
#define MOSS_REQUIRES_SUPER
#endif
#endif

#pragma mark - MSWebViewControllerDelegate
@protocol MossWebViewControllerDelegate <NSObject>

@optional
- (void)webViewControllerWillGoBack:(MossWebViewController *)webViewController;
- (void)webViewControllerWillGoForward:(MossWebViewController *)webViewController;
- (void)webViewControllerWillReload:(MossWebViewController *)webViewController;
- (void)webViewControllerWillStop:(MossWebViewController *)webViewController;
- (void)webViewControllerDidStartLoad:(MossWebViewController *)webViewController;
- (void)webViewControllerDidFinishLoad:(MossWebViewController *)webViewController;
- (void)webViewController:(MossWebViewController *)webViewController didFailLoadWithError:(NSError *)error;

@end

#pragma mark - MossWebViewController

@interface MossWebViewController : UIViewController
@property (nonatomic, strong) MossWKWebView                      *webView;
@property (nonatomic, weak)   id<MossWebViewControllerDelegate>  delegate;
@property (nonatomic, strong) NSArray<NSHTTPCookie *>           *cookies;
@property (nonatomic, strong) UIColor                           *progressTintColor;
@property (nonatomic, strong) UIBarButtonItem                   *backItem;
@property (nonatomic, strong) UIBarButtonItem                   *closeItem;
@property (nonatomic, copy) NSURLRequest                        *request;
@property (nonatomic, copy) NSString                            *htmlString;
@property (nonatomic, copy) NSURL                               *fileURL;
@property (nonatomic, assign) BOOL                              showProgressView;
@property (nonatomic, assign) BOOL                              allowsBFNavigationGesture;
@property (nonatomic, assign) BOOL                              isRootController;
@property (nonatomic, readonly, getter=canGoBack)    BOOL       canGoBack;
@property (nonatomic, readonly, getter=canGoForward) BOOL       canGoForward;
@property (nonatomic, readonly, getter=isLoading)    BOOL       loading;

//Initializers
- (instancetype)initWithURLString:(NSString *)urlString;
- (instancetype)initWithURL:(NSURL *)URL;
- (instancetype)initWithURLRequest:(NSMutableURLRequest *)request;
- (instancetype)initWithHTMLString:(NSString *)htmlString;
- (instancetype)initWithFileURL:(NSURL *)fileURL;

- (void)loadRequest:(NSURLRequest *)request;
- (void)loadPostRequest:(NSURLRequest *)request;
- (void)updateNavigationTitle;
- (void)updateNavigationItems;

//When needInterceptRequest=YES, this method is used to intercept requests
- (void)interceptRequestWithNavigationAction:(WKNavigationAction *)navigationAction decisionHandler:(void(^)(WKNavigationActionPolicy))decisionHandler;

//Set the UserAgent
- (void)syncCustomUserAgentWithType:(CustomUserAgentType)type
                    customUserAgent:(NSString *)customUserAgent;

//Deprecated; calling it has no effect: NSURLProtocol interception for WKWebView relied on private API (rejected by App Store review) and has been removed.
//post: and kwebkit: are handled by the WKURLSchemeHandler registered in MossWKWebView +defaultConfiguration.
- (void)registerSupportProtocolWithHTTP:(BOOL)supportHTTP
                                schemes:(NSArray<NSString *> *)schemes
                          protocolClass:(Class)protocolClass
    __attribute__((deprecated("No-op. post:/kwebkit: are handled by WKURLSchemeHandler.")));

//Deprecated; calling it has no effect.
- (void)unregisterSupportProtocolWithHTTP:(BOOL)supportHTTP
                                  schemes:(NSArray<NSString *> *)schemes
                            protocolClass:(Class)protocolClass
    __attribute__((deprecated("No-op. post:/kwebkit: are handled by WKURLSchemeHandler.")));

//Clear all caches
+ (void)clearAllWebCache;

@end

#pragma mark - MossWebViewController (SubclassHooks)
//The following methods are for subclasses to call
@interface MossWebViewController (SubclassHooks)

//About to go back
- (void)willGoBack MOSS_REQUIRES_SUPER;

//About to go forward
- (void)willGoForward MOSS_REQUIRES_SUPER;

//About to reload
- (void)willReload MOSS_REQUIRES_SUPER;

//About to close
- (void)willStop MOSS_REQUIRES_SUPER;

//Started loading
- (void)didStartLoad MOSS_REQUIRES_SUPER;

//Finished loading
- (void)didFinishLoad MOSS_REQUIRES_SUPER;

//Loading failed
- (void)didFailLoadWithError:(NSError *)error MOSS_REQUIRES_SUPER;

@end
