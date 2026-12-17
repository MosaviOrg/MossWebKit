//
//  UIProgressView+WKWebView.h
//  MossWebKit
//

#import <UIKit/UIKit.h>
@class MossWebViewController;

@interface UIProgressView (WKWebView)

@property(nonatomic, assign) BOOL hiddenWhenWebDidLoad;

@property(nonatomic, strong) MossWebViewController *webViewController;

@end
