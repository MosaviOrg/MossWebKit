//
//  MSWKWebViewPool.m
//  MossWebKit
//

#import "MossWKWebViewPool.h"
#import "MossWKWebView.h"
#import "WKWebViewExtension.h"

@interface MossWKWebViewPool()
@property(nonatomic, strong, readwrite) dispatch_semaphore_t lock;
@property(nonatomic, strong, readwrite) NSMutableArray<__kindof MossWKWebView *> *visiableWebViewSet;
@property(nonatomic, strong, readwrite) NSMutableArray<__kindof MossWKWebView *> *reusableWebViewSet;
@end

@implementation MossWKWebViewPool

+ (void)load {
    __block id observer = [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil queue:nil usingBlock:^(NSNotification * _Nonnull note) {
        [self prepareWebView];
        [[NSNotificationCenter defaultCenter] removeObserver:observer];
    }];
}

+ (void)prepareWebView {
    [[MossWKWebViewPool sharedInstance] _prepareReuseWebView];
}

+ (instancetype)sharedInstance {
    static dispatch_once_t once;
    static MossWKWebViewPool *webViewPool = nil;
    dispatch_once(&once,^{
        webViewPool = [[MossWKWebViewPool alloc] init];
    });
    return webViewPool;
}

- (instancetype)init{
    if(self = [super init]){
        _prepare = YES;
        _visiableWebViewSet = [NSMutableArray array];
        _reusableWebViewSet = [NSMutableArray array];
        _lock = dispatch_semaphore_create(1);
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(_clearReusableWebViews) name:UIApplicationDidReceiveMemoryWarningNotification object:nil];
    }
    return self;
}

#pragma mark - Public Method
- (__kindof MossWKWebView *)getReusedWebViewForHolder:(id)holder{
    if (!holder) {
        return nil;
    }
    
    [self _tryCompactWeakHolders];
    
    MossWKWebView *webView = nil;
    NSMutableArray<MossWKWebView *> *discardedWebViews = [NSMutableArray array];
    
    dispatch_semaphore_wait(_lock, DISPATCH_TIME_FOREVER);
    
    for (MossWKWebView *reusableWebView in _reusableWebViewSet) {
        // A nil recycleDate means a prewarmed instance created at launch that has not hosted a page yet.
        BOOL isPreparedWebView = reusableWebView.recycleDate == nil;
        NSString *urlString = reusableWebView.URL.absoluteString;
        BOOL didFinishReset = urlString.length > 0 &&
                              !reusableWebView.isLoading &&
                              [urlString caseInsensitiveCompare:kWKWebViewReuseUrlString] == NSOrderedSame;
        if (!webView && (isPreparedWebView || didFinishReset)) {
            webView = reusableWebView;
        } else if (!isPreparedWebView && !reusableWebView.isLoading && !didFinishReset) {
            // Reset finished without reaching the placeholder page; release the instance so the old page is not reused and does not keep holding memory.
            [discardedWebViews addObject:reusableWebView];
        }
    }

    [_reusableWebViewSet removeObjectsInArray:discardedWebViews];

    if (webView) {
        [_reusableWebViewSet removeObject:webView];
        [_visiableWebViewSet addObject:webView];
        [webView webViewWillReuse];
    } else {
        webView = [MossWKWebView webView];
        [_visiableWebViewSet addObject:webView];
    }
    webView.holderObject = holder;
    
    dispatch_semaphore_signal(_lock);
    
    return webView;
}

- (void)recycleReusedWebView:(__kindof MossWKWebView *)webView{
    if (!webView) return;
    
    dispatch_semaphore_wait(_lock, DISPATCH_TIME_FOREVER);
    
    if ([_visiableWebViewSet containsObject:webView]) {
        //Reset the webView to its initial state
        [webView webViewEndReuse];
        
        [_visiableWebViewSet removeObject:webView];
        [_reusableWebViewSet addObject:webView];
    } else {
        if (![_reusableWebViewSet containsObject:webView]) {
            #if DEBUG
            NSLog(@"MSWKWebViewPool: this webView is not used anywhere");
            #endif
        }
    }
    
    dispatch_semaphore_signal(_lock);
}

- (void)cleanReusableViews{
    [self _clearReusableWebViews];
}

#pragma mark - Private Method
- (void)_tryCompactWeakHolders {
    dispatch_semaphore_wait(_lock, DISPATCH_TIME_FOREVER);
    
    NSMutableSet<MossWKWebView *> *shouldreusedWebViewSet = [NSMutableSet set];
    
    for (MossWKWebView *webView in _visiableWebViewSet) {
        if (!webView.holderObject) {
            [shouldreusedWebViewSet addObject:webView];
        }
    }
    
    for (MossWKWebView *webView in shouldreusedWebViewSet) {
        [webView webViewEndReuse];
        
        [_visiableWebViewSet removeObject:webView];
        [_reusableWebViewSet addObject:webView];
    }
    
    dispatch_semaphore_signal(_lock);
}

- (void)_clearReusableWebViews {
    [self _tryCompactWeakHolders];
    
    dispatch_semaphore_wait(_lock, DISPATCH_TIME_FOREVER);
    [_reusableWebViewSet removeAllObjects];
    dispatch_semaphore_signal(_lock);
    
    [MossWKWebView clearAllWebCache];
}

- (void)_prepareReuseWebView {
    if (!_prepare) return;
    
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        MossWKWebView *webView = [MossWKWebView webView];
        [weakSelf.reusableWebViewSet addObject:webView];
    });
}

#pragma mark - Other
- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

@end
