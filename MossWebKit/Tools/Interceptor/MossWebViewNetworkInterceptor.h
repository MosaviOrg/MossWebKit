//
//  MossWebViewNetworkInterceptor.h
//  MossWebKitProject
//

#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>

@protocol MossWebViewNetworkInterceptorDelegate <NSObject>

- (BOOL)shouldIntercept;

- (void)webViewNetworkInterceptorWithWebView:(WKWebView *)webView
             decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction
                             decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler;

@end


@interface MossWebViewNetworkInterceptor : NSObject

@property (nonatomic, assign, readonly) BOOL shouldIntercept;

+ (instancetype)sharedInstance;

- (void)addDelegate:(id<MossWebViewNetworkInterceptorDelegate>)delegate;
- (void)removeDelegate:(id<MossWebViewNetworkInterceptorDelegate>)delegate;
- (void)handleInterceptorDataWithWebView:(WKWebView *)webView
         decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction
                         decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler;

@end
