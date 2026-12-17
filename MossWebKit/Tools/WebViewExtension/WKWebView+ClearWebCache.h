//
//  WKWebView+ClearWebCache.h
//  MossWebKit
//

#import <WebKit/WebKit.h>

@interface WKWebView (ClearWebCache)

+ (void)clearAllWebCache;

- (void)clearBrowseHistory;

@end
