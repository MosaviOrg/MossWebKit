//
//  MossURLSchemeHandler.m
//  MossWebKit
//

#import "MossURLSchemeHandler.h"
#import "MossWKWebViewPool.h"

NSString * const MossURLSchemeHandlerPostScheme = @"post";

/// Header carrying the one-time token issued by -authorizePostRequest:.
static NSString * const MossURLSchemeHandlerPostTokenHeader = @"X-Moss-Post-Token";

@interface MossURLSchemeHandler ()
/**
 * Active network tasks, used to support cancellation
 */
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSURLSessionDataTask *> *activeTasks;
/**
 * One-time tokens of post: requests created by MossWebKit that have not been handled yet
 */
@property (nonatomic, strong) NSMutableSet<NSString *> *pendingPostTokens;
@end

@implementation MossURLSchemeHandler

+ (instancetype)sharedHandler {
    static MossURLSchemeHandler *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[MossURLSchemeHandler alloc] init];
        instance.activeTasks = [[NSMutableDictionary alloc] init];
        instance.pendingPostTokens = [[NSMutableSet alloc] init];
    });
    return instance;
}

- (void)authorizePostRequest:(NSMutableURLRequest *)request {
    NSString *token = [NSUUID UUID].UUIDString;
    @synchronized (self.pendingPostTokens) {
        [self.pendingPostTokens addObject:token];
    }
    [request setValue:token forHTTPHeaderField:MossURLSchemeHandlerPostTokenHeader];
}

#pragma mark - WKURLSchemeHandler

- (void)webView:(WKWebView *)webView startURLSchemeTask:(id<WKURLSchemeTask>)urlSchemeTask {
    NSURLRequest *request = urlSchemeTask.request;

    // Determine whether this request can be handled
    if (![self mossCanHandleRequest:request]) {
        NSError *error = [NSError errorWithDomain:@"MossURLSchemeHandler"
                                             code:-1
                                         userInfo:@{NSLocalizedDescriptionKey: @"Cannot handle this request"}];
        [urlSchemeTask didFailWithError:error];
        return;
    }

    // Handle the special URL for WebView reuse
    if ([request.URL.absoluteString caseInsensitiveCompare:kWKWebViewReuseUrlString] == NSOrderedSame) {
        [self mossHandleWebViewReuseTask:urlSchemeTask];
        return;
    }

    // Convert the post: request back into the real http/https POST; reject it if that is not possible
    NSURLRequest *forwardRequest = [self mossForwardRequestForPostRequest:request];
    if (!forwardRequest) {
        NSError *error = [NSError errorWithDomain:@"MossURLSchemeHandler"
                                             code:-1
                                         userInfo:@{NSLocalizedDescriptionKey: @"Cannot handle this request"}];
        [urlSchemeTask didFailWithError:error];
        return;
    }

    // Handle the network request
    [self mossPerformNetworkRequest:urlSchemeTask withRequest:forwardRequest];
}

- (void)webView:(WKWebView *)webView stopURLSchemeTask:(id<WKURLSchemeTask>)urlSchemeTask {
    NSString *taskKey = [NSString stringWithFormat:@"%p", urlSchemeTask];
    NSURLSessionDataTask *dataTask = self.activeTasks[taskKey];
    if (dataTask) {
        // Remove the task first so the completion callback triggered by cancellation does not report to the stopped scheme task.
        [self.activeTasks removeObjectForKey:taskKey];
        [dataTask cancel];
    }
}

#pragma mark - Private Methods

/**
 * Determines whether this request can be handled
 */
- (BOOL)mossCanHandleRequest:(NSURLRequest *)request {
    if ([request.URL.scheme isEqualToString:MossURLSchemeHandlerPostScheme]) {
        return [self mossConsumePostTokenOfRequest:request];
    }

    if ([request.URL.absoluteString caseInsensitiveCompare:kWKWebViewReuseUrlString] == NSOrderedSame) {
        return YES;
    }

    return NO;
}

/**
 * Only serves post: requests created by -authorizePostRequest:; each token can be used once
 */
- (BOOL)mossConsumePostTokenOfRequest:(NSURLRequest *)request {
    NSString *token = [request valueForHTTPHeaderField:MossURLSchemeHandlerPostTokenHeader];
    if (token.length == 0) {
        return NO;
    }
    @synchronized (self.pendingPostTokens) {
        if (![self.pendingPostTokens containsObject:token]) {
            return NO;
        }
        [self.pendingPostTokens removeObject:token];
    }
    return YES;
}

/**
 * Only http and https may be restored from a post: request
 */
- (BOOL)mossIsAllowedOriginScheme:(nullable NSString *)scheme {
    if (![scheme isKindOfClass:[NSString class]]) {
        return NO;
    }
    NSString *lower = scheme.lowercaseString;
    return [lower isEqualToString:@"https"] || [lower isEqualToString:@"http"];
}

/**
 * Converts a post: request back into the http/https POST request that is actually sent.
 * Returns nil (the caller must reject the request) when the scheme is not post:, the oldScheme
 * header is missing or is not http/https, or the resulting URL has no host.
 */
- (nullable NSURLRequest *)mossForwardRequestForPostRequest:(NSURLRequest *)request {
    if (![request.URL.scheme isEqualToString:MossURLSchemeHandlerPostScheme]) {
        return nil;
    }
    NSString *originScheme = [request valueForHTTPHeaderField:@"oldScheme"];
    if (![self mossIsAllowedOriginScheme:originScheme]) {
#if DEBUG
        NSLog(@"Warning: Missing or unsupported oldScheme header in post request");
#endif
        return nil;
    }

    NSURLComponents *components = [NSURLComponents componentsWithURL:request.URL resolvingAgainstBaseURL:NO];
    components.scheme = originScheme.lowercaseString;
    NSURL *url = components.URL;
    if (!url || url.host.length == 0) {
        return nil;
    }

    NSMutableURLRequest *newRequest = [NSMutableURLRequest requestWithURL:url];
    newRequest.HTTPMethod = @"POST";
    NSString *bodyParam = [request valueForHTTPHeaderField:@"bodyParam"];
    newRequest.HTTPBody = [bodyParam dataUsingEncoding:NSUTF8StringEncoding];

    NSString *cookie = [request valueForHTTPHeaderField:@"Cookie"];
    if (cookie) {
        [newRequest setValue:cookie forHTTPHeaderField:@"Cookie"];
    }
    // The one-time token stays between MossWebKit and this handler; it is not forwarded to the server.
    return newRequest.copy;
}

/**
 * Handles the WebView reuse task
 */
- (void)mossHandleWebViewReuseTask:(id<WKURLSchemeTask>)urlSchemeTask {
    NSString *htmlContent = [self mossWebViewReuseLoadString];
    NSData *responseData = [htmlContent dataUsingEncoding:NSUTF8StringEncoding];

    NSURLResponse *response = [[NSURLResponse alloc] initWithURL:urlSchemeTask.request.URL
                                                        MIMEType:@"text/html"
                                           expectedContentLength:responseData.length
                                                textEncodingName:@"UTF-8"];

    [urlSchemeTask didReceiveResponse:response];
    [urlSchemeTask didReceiveData:responseData];
    [urlSchemeTask didFinish];
}

/**
 * Performs the network request
 */
- (void)mossPerformNetworkRequest:(id<WKURLSchemeTask>)urlSchemeTask withRequest:(NSURLRequest *)request {
    NSString *taskKey = [NSString stringWithFormat:@"%p", urlSchemeTask];

    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:request
                                                                 completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            // After WebKit stops a task its callbacks must not be called; network callbacks caused by cancellation must also be skipped.
            if (!self.activeTasks[taskKey]) {
                return;
            }
            [self.activeTasks removeObjectForKey:taskKey];

            if (error) {
                [urlSchemeTask didFailWithError:error];
            } else {
                [urlSchemeTask didReceiveResponse:response];
                if (data) {
                    [urlSchemeTask didReceiveData:data];
                }
                [urlSchemeTask didFinish];
            }
        });
    }];

    // Keep a task reference for cancellation
    self.activeTasks[taskKey] = task;
    [task resume];
}

/**
 * Gets the HTML content of the WebView reuse page
 */
- (NSString *)mossWebViewReuseLoadString {
    return @"<html><head><meta name=\"viewport\" " @"content=\"initial-scale=1.0,width=device-width,user-scalable=no\"/><title>MossWebKit-Reuse</title></head><body></body></html>";
}

@end
