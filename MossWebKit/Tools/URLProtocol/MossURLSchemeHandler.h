//
//  MossURLSchemeHandler.h
//  MossWebKit
//

#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Custom scheme used by MossWebViewController for POST requests (the original scheme goes in the oldScheme header and the body in the bodyParam header).
FOUNDATION_EXPORT NSString * const MossURLSchemeHandlerPostScheme;

/**
 * URL protocol handler based on WKURLSchemeHandler
 * Handles the library's internal post: (native POST loading) and kwebkit: (WebView reuse page) schemes.
 * A post: request is served only if it carries a one-time token from -authorizePostRequest: and its
 * oldScheme header is http or https; anything else fails without making a network request.
 */
@interface MossURLSchemeHandler : NSObject <WKURLSchemeHandler>

/**
 * Shared instance
 */
+ (instancetype)sharedHandler;

/**
 * Marks a post: request as created by MossWebKit.
 * Adds a one-time token header to the request and keeps the token in memory; the handler only serves
 * post: requests whose token was registered here and removes the token once the request is handled.
 */
- (void)authorizePostRequest:(NSMutableURLRequest *)request;

@end

NS_ASSUME_NONNULL_END
