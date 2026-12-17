//
//  MSWebViewController.m
//  MossWebKit
//

#import <objc/runtime.h>
#import "MossWebViewController.h"
#import "UIProgressView+WKWebView.h"
#import "MossURLSchemeHandler.h"

typedef enum : NSUInteger {
    MossWebViewLoadTypeNetRequest,    //Network request
    MossWebViewLoadTypeHTMLString,    //HTML template
    MossWebViewLoadTypeFile,          //File path
} MossWebViewLoadType;

static NSString *POSTRequest = @"POST";

@interface MossWebViewController ()<WKNavigationDelegate, WKUIDelegate>
@property (nonatomic, strong) UIView                 *containerView;
@property (nonatomic, strong) UIProgressView         *progressView;
@property (nonatomic, assign) BOOL                   checkUrlCanOpen;
@property (nonatomic, assign) BOOL                   terminate;
@property (nonatomic, assign) BOOL                   appeared;
@property (nonatomic, assign) MossWebViewLoadType     loadType;
@end

@implementation MossWebViewController

#pragma mark - Init
- (instancetype)initWithURLString:(NSString *)urlString {
    return [self initWithURL:[NSURL URLWithString:urlString]];
}

- (instancetype)initWithURL:(NSURL *)URL {
    return [self initWithURLRequest:[NSMutableURLRequest requestWithURL:URL]];
}

- (instancetype)initWithURLRequest:(NSMutableURLRequest *)request {
    if (self = [self init]) {
        _request = request;
        _loadType = MossWebViewLoadTypeNetRequest;
    }
    return self;
}

- (instancetype)initWithHTMLString:(NSString *)htmlString {
    if (self = [self init]) {
        _htmlString = htmlString;
        _loadType = MossWebViewLoadTypeHTMLString;
    }
    return self;
}

- (instancetype)initWithFileURL:(NSURL *)fileURL {
    if (self = [self init]) {
        _fileURL = fileURL;
        _loadType = MossWebViewLoadTypeFile;
    }
    return self;
}

- (instancetype)init {
    if (self = [super init]) {
        _allowsBFNavigationGesture  = NO;
        _showProgressView           = YES;
        _terminate                  = NO;
        _webView = [[MossWKWebViewPool sharedInstance] getReusedWebViewForHolder:self];
        [_webView useExternalNavigationDelegate];
        [_webView setMainNavigationDelegate:self];
        _webView.allowsBackForwardNavigationGestures = _allowsBFNavigationGesture;
        _webView.UIDelegate = self;
    }
    return self;
}

#pragma mark - View Life Cycle
- (void)viewDidLoad {
    [super viewDidLoad];
    [self sutupUI];
    [self fetchData];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat topInset = self.view.safeAreaInsets.top;
    CGFloat webViewY = topInset;
    CGFloat webViewHeight = self.view.frame.size.height - topInset;
    _webView.frame = CGRectMake(0, webViewY, self.view.frame.size.width, webViewHeight);
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (self.navigationController) {
        [_progressView removeFromSuperview];
    }
}

#pragma mark - UI & Fetch Data
- (void)sutupUI {
    _appeared = YES;
    self.navigationItem.leftBarButtonItem = _isRootController ? nil : self.backItem;
    if (_showProgressView) [_webView addObserver:self forKeyPath:@"estimatedProgress" options:NSKeyValueObservingOptionNew context:nil];
    [_webView addObserver:self forKeyPath:@"title" options:NSKeyValueObservingOptionNew context:NULL];
    self.view.backgroundColor = [UIColor whiteColor];
    [self.view addSubview:_webView];
    // post: and kwebkit: are handled by the MossURLSchemeHandler registered in MossWKWebView +defaultConfiguration; no NSURLProtocol registration is needed.
}

- (void)fetchData {
    if(!_request) return;
    [self.webView writeCookie:self.cookies completion:^{
        if (self.loadType == MossWebViewLoadTypeNetRequest) {
            if(self.request) [self loadRequest:self.request];
        } else if (self.loadType == MossWebViewLoadTypeHTMLString) {
            if (self.htmlString) [self.webView loadHTMLString:self.htmlString baseURL:nil];
        } else if (self.loadType == MossWebViewLoadTypeFile) {
            if (self.fileURL) {
                if (@available(iOS 9.0, *)) {
                    [self.webView loadFileURL:self.fileURL allowingReadAccessToURL:nil];
                }
            }
        }
    }];
}

#pragma mark- KVO
- (void)observeValueForKeyPath:(nullable NSString *)keyPath ofObject:(nullable id)object change:(nullable NSDictionary<NSKeyValueChangeKey, id> *)change context:(nullable void *)context{
    if ([keyPath isEqualToString:@"estimatedProgress"]) {
        if (self.navigationController && self.progressView.superview != self.navigationController.navigationBar && self.showProgressView) {
            [self _updateFrameOfProgressView];
            if (![self.navigationController isNavigationBarHidden]) {
                [self.navigationController.navigationBar addSubview:self.progressView];
            }else{
                [_webView addSubview:self.progressView];
            }
        }
        float progress = [[change objectForKey:NSKeyValueChangeNewKey] floatValue];
        if (progress >= _progressView.progress) {
            [_progressView setProgress:progress animated:YES];
        } else {
            [_progressView setProgress:progress animated:NO];
        }
    }else if ([keyPath isEqualToString:@"title"]) {
        [self updateNavigationTitle];
        [self updateNavigationItems];
    } else {
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
    }
}

#pragma mark - LoadRequest
- (void)loadRequest:(NSURLRequest *)request {
    if ([request.HTTPMethod isEqualToString:POSTRequest]) {
        [_webView clearBrowseHistory];
        [self loadPostRequest:request.mutableCopy];
    }else{
        [_webView clearBrowseHistory];
        [_webView moss_loadRequest:request];
    }
}

- (void)loadPostRequest:(NSMutableURLRequest *)request {
    NSString *scheme = request.URL.scheme.lowercaseString;
    // MossURLSchemeHandler only restores http/https POST requests; do not issue a token for anything else.
    if (!([scheme isEqualToString:@"https"] || [scheme isEqualToString:@"http"])) {
#if DEBUG
        NSLog(@"MossWebViewController: unsupported POST request scheme: %@", request.URL.scheme);
#endif
        return;
    }
    NSURLComponents *components = [NSURLComponents componentsWithURL:request.URL resolvingAgainstBaseURL:NO];
    components.scheme = MossURLSchemeHandlerPostScheme;
    if (!components.URL) {
        return;
    }
    NSMutableURLRequest *newRequest = [NSMutableURLRequest requestWithURL:components.URL];
    NSString *bodyStr = request.HTTPBody ? [[NSString alloc] initWithData:request.HTTPBody encoding:NSUTF8StringEncoding] : nil;
    if (bodyStr) {
        [newRequest setValue:bodyStr forHTTPHeaderField:@"bodyParam"];
    }
    [newRequest setValue:scheme forHTTPHeaderField:@"oldScheme"];
    NSString *cookie = [request valueForHTTPHeaderField:@"Cookie"];
    if (cookie) {
        [newRequest setValue:cookie forHTTPHeaderField:@"Cookie"];
    }
    [[MossURLSchemeHandler sharedHandler] authorizePostRequest:newRequest];
    [_webView moss_loadRequest:newRequest.copy];
}

#pragma mark - NavigationBar
- (void)_updateFrameOfProgressView {
    BOOL barHide = [self.navigationController isNavigationBarHidden];
    CGFloat progressBarHeight = 2.0f;
    CGRect navigationBarBounds = self.navigationController.navigationBar.bounds;
    CGFloat screenHeight = [UIScreen mainScreen].bounds.size.height;
    CGFloat isX = (screenHeight == 812.f || screenHeight == 896.f) ? YES : NO;
    CGFloat barFrameYOnX = isX ? 44.f : 0 ;
    CGRect barFrame = barHide ? CGRectMake(0, barFrameYOnX, navigationBarBounds.size.width, progressBarHeight) : CGRectMake(0, navigationBarBounds.size.height, navigationBarBounds.size.width, progressBarHeight);
    _progressView.frame = barFrame;
}

//Update the page title
- (void)updateNavigationTitle {
    NSString *title = self.title;
    title = title.length > 0 ? title : [self.webView title];
    self.navigationItem.title = title;
}

//Update leftNavItems
- (void)updateNavigationItems {
    if (self.webView.canGoBack) {
        if (_isRootController) {
            self.navigationItem.leftBarButtonItems = @[self.backItem];
        } else {
            self.navigationItem.leftBarButtonItems = @[self.backItem, self.closeItem];
        }
    } else {
        if (_isRootController) {
            self.navigationItem.leftBarButtonItems = nil;
        } else {
            self.navigationItem.leftBarButtonItems = @[self.backItem];
        }
    }
}

//Back item
- (UIBarButtonItem *)backItem {
    if (_backItem) return _backItem;
    UIImage *backImage = [self _readImageWithName:@"webView_back"];
    _backItem = [[UIBarButtonItem alloc] initWithImage:backImage
                                                 style:UIBarButtonItemStylePlain
                                                target:self
                                                action:@selector(backItemClick:)];
    return _backItem;
}

//Close item
- (UIBarButtonItem *)closeItem {
    if (_closeItem) return _closeItem;
    UIImage *closeImage = [self _readImageWithName:@"webView_close"];
    _closeItem = [[UIBarButtonItem alloc] initWithImage:closeImage
                                                  style:UIBarButtonItemStylePlain
                                                 target:self
                                                 action:@selector(closeItemClick:)];
    return _closeItem;
}

/// Reads UIKit's localized button title so web dialogs follow the system language.
- (NSString *)_systemLocalizedString:(NSString *)key {
    return [[NSBundle bundleForClass:[UIApplication class]] localizedStringForKey:key value:key table:nil];
}

- (UIImage *)_readImageWithName:(NSString *)imageNamed {
    Class resourceLocator = NSClassFromString(@"MossWebKitResourceLocator");
    NSBundle *bundle = [resourceLocator respondsToSelector:@selector(bundle)]
        ? [resourceLocator performSelector:@selector(bundle)]
        : [NSBundle bundleForClass:[MossWebViewController class]];
    return [UIImage imageNamed:imageNamed inBundle:bundle compatibleWithTraitCollection:nil];
}

- (void)backItemClick:(UIBarButtonItem *)sender {
    if ([self.webView canGoBack]) {
        [self goBack];
        return;
    }
    
    [self handleNavigation];
}

- (void)closeItemClick:(UIBarButtonItem *)sender {
    [self handleNavigation];
}

- (void)handleNavigation {
    if (self.navigationController.presentingViewController && self.navigationController.childViewControllers.count == 1) {
        [self.navigationController dismissViewControllerAnimated:YES completion:nil];
    } else {
        [self.navigationController popViewControllerAnimated:YES];
    }
}

#pragma mark - WKNavigationDelegate
//Decide whether to navigate before sending the request
- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)navigationAction decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    NSURLComponents *components = [[NSURLComponents alloc] initWithString:navigationAction.request.URL.absoluteString];
    
    if ([[NSPredicate predicateWithFormat:@"SELF BEGINSWITH[cd] 'mailto:' OR SELF BEGINSWITH[cd] 'tel:' OR SELF BEGINSWITH[cd] 'telprompt:'"] evaluateWithObject:components.URL.absoluteString]) {
        if ([[UIApplication sharedApplication] canOpenURL:components.URL]) {
            [self confirmOpenExternalURL:components.URL];
        }
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    } else if (![[NSPredicate predicateWithFormat:@"SELF MATCHES[cd] 'https' OR SELF MATCHES[cd] 'http' OR SELF MATCHES[cd] 'file' OR SELF MATCHES[cd] 'about' OR SELF MATCHES[cd] 'post'"] evaluateWithObject:components.scheme]) {
        if (!self.checkUrlCanOpen || [[UIApplication sharedApplication] canOpenURL:components.URL]) {
            [self confirmOpenExternalURL:components.URL];
        }
        decisionHandler(WKNavigationActionPolicyCancel);
        return;
    }
    
    [self updateNavigationItems];
    
    //Whether interception is needed
    if ([MossWebViewNetworkInterceptor sharedInstance].shouldIntercept) {
        [[MossWebViewNetworkInterceptor sharedInstance] handleInterceptorDataWithWebView:webView
                                                        decidePolicyForNavigationAction:navigationAction
                                                                        decisionHandler:decisionHandler];
    } else {
        decisionHandler(WKNavigationActionPolicyAllow);
    }
}

/// Asks the user before handing a non-web URL to another app, so pages cannot open other apps silently.
- (void)confirmOpenExternalURL:(NSURL *)URL {
    UIViewController *vc = [self viewController];
    if (!URL || !vc || !vc.isViewLoaded || !_webView || ![_webView superview]) {
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:nil message:URL.absoluteString preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:[self _systemLocalizedString:@"Cancel"] style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:[self _systemLocalizedString:@"OK"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        [UIApplication.sharedApplication openURL:URL options:@{} completionHandler:NULL];
    }]];
    [vc presentViewController:alert animated:YES completion:NULL];
}

- (void)interceptRequestWithNavigationAction:(WKNavigationAction *)navigationAction
                             decisionHandler:(void (^)(WKNavigationActionPolicy))decisionHandler {
    decisionHandler(WKNavigationActionPolicyCancel);
}

//Decide whether to navigate after receiving the response (when the client receives the server's response headers, it can decide from the response whether this navigation may proceed.)
- (void)webView:(WKWebView *)webView decidePolicyForNavigationResponse:(WKNavigationResponse *)navigationResponse decisionHandler:(void (^)(WKNavigationResponsePolicy))decisionHandler {
    decisionHandler(WKNavigationResponsePolicyAllow);
}

//Called when the page starts loading
- (void)webView:(WKWebView *)webView didStartProvisionalNavigation:(null_unspecified WKNavigation *)navigation {
    [self didStartLoad];
}

//Called after receiving a server redirect
- (void)webView:(WKWebView *)webView didReceiveServerRedirectForProvisionalNavigation:(null_unspecified WKNavigation *)navigation {
    //...
}

//Called when loading fails (an error occurs while loading content)
- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(null_unspecified WKNavigation *)navigation withError:(NSError *)error {
    if (error.code == NSURLErrorCancelled) {
        // [webView reloadFromOrigin];
        return;
    }
    [self didFailLoadWithError:error];
}

//Called when content starts arriving
- (void)webView:(WKWebView *)webView didCommitNavigation:(null_unspecified WKNavigation *)navigation {
    //...
}

//Called after the page finishes loading
- (void)webView:(WKWebView *)webView didFinishNavigation:(null_unspecified WKNavigation *)navigation {
    [self didFinishLoad];
}

//Called when an error occurs during navigation
- (void)webView:(WKWebView *)webView didFailNavigation: (null_unspecified WKNavigation *)navigation withError:(NSError *)error {
    [self didFailLoadWithError:error];
}

//Called on abnormal termination (iOS 9.0+)
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView{
    _terminate = YES;
    [webView reload];
}

#pragma mark - WKNavigationDelegate - WKWebViewDelegate methods for subclasses; always call super when overriding!
- (void)willGoBack{
    if (_delegate && [_delegate respondsToSelector:@selector(webViewControllerWillGoBack:)]) {
        [_delegate webViewControllerWillGoBack:self];
    }
}

- (void)willGoForward{
    if (_delegate && [_delegate respondsToSelector:@selector(webViewControllerWillGoForward:)]) {
        [_delegate webViewControllerWillGoForward:self];
    }
}

- (void)willReload{
    if (_delegate && [_delegate respondsToSelector:@selector(webViewControllerWillReload:)]) {
        [_delegate webViewControllerWillReload:self];
    }
}

- (void)willStop{
    if (_delegate && [_delegate respondsToSelector:@selector(webViewControllerWillStop:)]) {
        [_delegate webViewControllerWillStop:self];
    }
}

- (void)didStartLoad{
    [self updateNavigationItems];
    if (_delegate && [_delegate respondsToSelector:@selector(webViewControllerDidStartLoad:)]) {
        [_delegate webViewControllerDidStartLoad:self];
    }
}

- (void)didFinishLoad{
    [self updateNavigationTitle];
    [self updateNavigationItems];
    if (_delegate && [_delegate respondsToSelector:@selector(webViewControllerDidFinishLoad:)]) {
        [_delegate webViewControllerDidFinishLoad:self];
    }
}

- (void)didFailLoadWithError:(NSError *)error{
    [self updateNavigationTitle];
    [self updateNavigationItems];
    if (_delegate && [_delegate respondsToSelector:@selector(webViewController:didFailLoadWithError:)]) {
        [_delegate webViewController:self didFailLoadWithError:error];
    }
    [_progressView setProgress:0.9 animated:YES];
}

#pragma mark - WKWebViewUIDelegate
// Alert
- (void)webView:(WKWebView *)webView runJavaScriptAlertPanelWithMessage:(NSString *)message initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(void))completionHandler {
    UIViewController *vc = [self viewController];
    if (vc && vc.isViewLoaded && _webView && [_webView superview]){
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:nil message:message ? message : @"" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:[self _systemLocalizedString:@"OK"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            completionHandler();
        }]];
        [vc presentViewController:alert animated:YES completion:NULL];
    }else{
        completionHandler();
    }
}

// Confirm dialog
- (void)webView:(WKWebView *)webView runJavaScriptConfirmPanelWithMessage:(NSString *)message initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(BOOL result))completionHandler {
    UIViewController *vc = [self viewController];
    if (vc && vc.isViewLoaded && _webView && [_webView superview]){
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:nil message:message ? message : @"" preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:[self _systemLocalizedString:@"OK"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            completionHandler(YES);
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[self _systemLocalizedString:@"Cancel"] style:UIAlertActionStyleCancel handler:^(UIAlertAction * _Nonnull action) {
            completionHandler(NO);
        }]];
        [vc presentViewController:alert animated:YES completion:NULL];
    }else{
        completionHandler(NO);
    }
}

// Prompt dialog
- (void)webView:(WKWebView *)webView runJavaScriptTextInputPanelWithPrompt:(NSString *)prompt defaultText:(nullable NSString *)defaultText initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(NSString * __nullable result))completionHandler {
    UIViewController *vc = [self viewController];
    if (vc && vc.isViewLoaded && _webView && [_webView superview]){
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:nil message:prompt ? prompt : @"" preferredStyle:UIAlertControllerStyleAlert];
        [alert addTextFieldWithConfigurationHandler:^(UITextField * _Nonnull textField) {
            textField.textColor = [UIColor blackColor];
            textField.placeholder = defaultText ? defaultText : @"";
        }];
        [alert addAction:[UIAlertAction actionWithTitle:[self _systemLocalizedString:@"OK"] style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            completionHandler([[alert.textFields lastObject] text]);
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:[self _systemLocalizedString:@"Cancel"] style:UIAlertActionStyleCancel handler:^(UIAlertAction * _Nonnull action) {
            completionHandler(nil);
        }]];
        [vc presentViewController:alert animated:YES completion:NULL];
    }else{
        completionHandler(nil);
    }
}

- (UIViewController*)viewController{
    for (UIView* next = [_webView superview]; next; next = next.superview){
        UIResponder* nextResponder = [next nextResponder];
        if ([nextResponder isKindOfClass:[UIViewController class]]) {
            return (UIViewController*)nextResponder;
        }
    }
    return nil;
}

#pragma mark - goBack & goForward
- (BOOL)isLoading{
    return _webView.isLoading;
}

- (BOOL)canGoBack{
    return _webView.canGoBack;
}

- (BOOL)canGoForward{
    return _webView.canGoForward;
}

- (void)goBack {
    [self willGoBack];
    [_webView goBack];
}

- (void)reload {
    [self willReload];
    [_webView reload];
}

- (void)forward {
    [self willGoForward];
    [_webView goForward];
}

- (void)stopLoading {
    [self willStop];
    [_webView stopLoading];
}

#pragma mark - setter
- (void)setAllowsBFNavigationGesture:(BOOL)allowsBFNavigationGesture {
    _allowsBFNavigationGesture = allowsBFNavigationGesture;
    _webView.allowsBackForwardNavigationGestures = allowsBFNavigationGesture;
}

#pragma mark - getter
- (UIProgressView *)progressView {
    if (_progressView) return _progressView;
    CGFloat progressBarHeight = 2.0f;
    CGRect navigationBarBounds = self.navigationController.navigationBar.bounds;
    CGRect barFrame = CGRectMake(0, navigationBarBounds.size.height - progressBarHeight, navigationBarBounds.size.width, progressBarHeight);
    _progressView = [[UIProgressView alloc] initWithFrame:barFrame];
    _progressView.trackTintColor = [UIColor clearColor];
    _progressView.progressTintColor = _progressTintColor ? _progressTintColor : [UIColor orangeColor];
    _progressView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin;
    _progressView.hiddenWhenWebDidLoad = YES;
    __weak typeof(self) weakSelf = self;
    _progressView.webViewController = weakSelf;
    return _progressView;
}

#pragma mark - Ohter Method
- (void)didReceiveMemoryWarning {
    [super didReceiveMemoryWarning];
}

- (void)dealloc {
    if (_appeared) {
        if (_showProgressView) [_webView removeObserver:self forKeyPath:@"estimatedProgress"];
        [_webView removeObserver:self forKeyPath:@"title"];
    }
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    if (!_terminate) {
        [[MossWKWebViewPool sharedInstance] recycleReusedWebView:_webView];
    }
}

+ (void)clearAllWebCache {
    [MossWKWebView moss_clearAllWebCache];
}

// Deprecated no-op kept only for source compatibility; see the header for details.
- (void)registerSupportProtocolWithHTTP:(BOOL)supportHTTP
                                schemes:(NSArray<NSString *> *)schemes
                          protocolClass:(Class)protocolClass {
}

- (void)unregisterSupportProtocolWithHTTP:(BOOL)supportHTTP
                                  schemes:(NSArray<NSString *> *)schemes
                            protocolClass:(Class)protocolClass {
}

- (void)syncCustomUserAgentWithType:(CustomUserAgentType)type customUserAgent:(NSString *)customUserAgent {
    [_webView moss_syncCustomUserAgentWithType:type customUserAgent:customUserAgent];
}

- (void)loadHTMLTemplate:(NSString *)htmlTemplate {
    [_webView moss_loadHTMLTemplate:htmlTemplate];
}

@end
