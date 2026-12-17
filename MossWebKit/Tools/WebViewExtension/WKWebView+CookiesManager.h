//
//  WKWebView+CookiesManager.h
//  MossWebKit
//

#import <WebKit/WebKit.h>

@interface WKWebView (CookiesManager)

- (void)writeCookie:(NSArray<NSHTTPCookie *> *)cookies completion:(dispatch_block_t)completion;

@end
