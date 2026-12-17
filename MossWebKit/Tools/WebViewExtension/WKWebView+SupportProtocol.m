//
//  WKWebView+SupportProtocol.m
//  MossWebKit
//

#import "WKWebView+SupportProtocol.h"

@implementation WKWebView (SupportProtocol)

// No-op kept only for source compatibility; see the header for details.
+ (void)registerSupportProtocolWithHTTP:(BOOL)supportHTTP customSchemeArray:(NSArray<NSString *> *)customSchemeArray {
}

+ (void)unregisterSupportProtocolWithHTTP:(BOOL)supportHTTP customSchemeArray:(NSArray<NSString *> *)customSchemeArray {
}

@end
