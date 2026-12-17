//
//  MossURLSchemeHandlerTests.m
//  MossWebKitTests
//
//  SEC-173: post: requests need a one-time token, a missing oldScheme must not crash,
//  and only http/https may be restored.
//

#import <XCTest/XCTest.h>
#import <WebKit/WebKit.h>
@import MossWebKit;

@interface MossURLSchemeHandler (Testing)
- (nullable NSURLRequest *)mossForwardRequestForPostRequest:(NSURLRequest *)request;
@end

/// Fake scheme task that records the handler's callbacks.
@interface MossFakeURLSchemeTask : NSObject <WKURLSchemeTask>
@property (nonatomic, strong) NSURLRequest *request;
@property (nonatomic, strong, nullable) NSError *failError;
@property (nonatomic, assign) BOOL receivedResponse;
@property (nonatomic, assign) BOOL finished;
@end

@implementation MossFakeURLSchemeTask
- (void)didReceiveResponse:(NSURLResponse *)response { self.receivedResponse = YES; }
- (void)didReceiveData:(NSData *)data {}
- (void)didFinish { self.finished = YES; }
- (void)didFailWithError:(NSError *)error { self.failError = error; }
@end

@interface MossURLSchemeHandlerTests : XCTestCase
@end

@implementation MossURLSchemeHandlerTests

/// A post: request built the same way as -[MossWebViewController loadPostRequest:], without a token.
- (NSMutableURLRequest *)postRequestWithOldScheme:(nullable NSString *)oldScheme {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"post://example.com/path?a=1"]];
    [request setValue:@"k=v" forHTTPHeaderField:@"bodyParam"];
    if (oldScheme) {
        [request setValue:oldScheme forHTTPHeaderField:@"oldScheme"];
    }
    [request setValue:@"sid=1" forHTTPHeaderField:@"Cookie"];
    return request;
}

/// Rejected requests call -didFailWithError: synchronously on the current thread.
- (MossFakeURLSchemeTask *)startTaskWithRequest:(NSURLRequest *)request {
    MossFakeURLSchemeTask *task = [MossFakeURLSchemeTask new];
    task.request = request;
    [[MossURLSchemeHandler sharedHandler] webView:(WKWebView *)[NSNull null] startURLSchemeTask:task];
    return task;
}

#pragma mark - Valid requests

- (void)testForwardRequestRestoresHTTPSPost {
    NSURLRequest *forward = [[MossURLSchemeHandler sharedHandler] mossForwardRequestForPostRequest:[self postRequestWithOldScheme:@"https"]];
    XCTAssertNotNil(forward);
    XCTAssertEqualObjects(forward.URL.absoluteString, @"https://example.com/path?a=1");
    XCTAssertEqualObjects(forward.HTTPMethod, @"POST");
    XCTAssertEqualObjects([[NSString alloc] initWithData:forward.HTTPBody encoding:NSUTF8StringEncoding], @"k=v");
    XCTAssertEqualObjects([forward valueForHTTPHeaderField:@"Cookie"], @"sid=1");
}

- (void)testForwardRequestDoesNotForwardToken {
    NSMutableURLRequest *request = [self postRequestWithOldScheme:@"https"];
    [[MossURLSchemeHandler sharedHandler] authorizePostRequest:request];
    NSURLRequest *forward = [[MossURLSchemeHandler sharedHandler] mossForwardRequestForPostRequest:request];
    XCTAssertNotNil(forward);
    XCTAssertNil([forward valueForHTTPHeaderField:@"X-Moss-Post-Token"]);
}

- (void)testReusePageStillServed {
    MossFakeURLSchemeTask *task = [self startTaskWithRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@"kwebkit://reuse-webView"]]];
    XCTAssertNil(task.failError);
    XCTAssertTrue(task.receivedResponse);
    XCTAssertTrue(task.finished);
}

#pragma mark - Rejected requests

- (void)testRejectsMissingOldSchemeWithoutCrash {
    // The old MossWKCustomProtocol passed nil to -replaceCharactersInRange:withString: here and crashed.
    NSMutableURLRequest *request = [self postRequestWithOldScheme:nil];
    XCTAssertNil([[MossURLSchemeHandler sharedHandler] mossForwardRequestForPostRequest:request]);

    // Even with a valid token the request fails instead of being passed through.
    [[MossURLSchemeHandler sharedHandler] authorizePostRequest:request];
    MossFakeURLSchemeTask *task = [self startTaskWithRequest:request];
    XCTAssertNotNil(task.failError);
    XCTAssertFalse(task.receivedResponse);
}

- (void)testRejectsDisallowedOldScheme {
    for (NSString *scheme in @[@"file", @"ftp", @"post", @"kwebkit", @"javascript", @""]) {
        NSMutableURLRequest *request = [self postRequestWithOldScheme:scheme];
        XCTAssertNil([[MossURLSchemeHandler sharedHandler] mossForwardRequestForPostRequest:request], @"%@", scheme);

        [[MossURLSchemeHandler sharedHandler] authorizePostRequest:request];
        MossFakeURLSchemeTask *task = [self startTaskWithRequest:request];
        XCTAssertNotNil(task.failError, @"%@", scheme);
    }
}

- (void)testRejectsRequestWithoutToken {
    MossFakeURLSchemeTask *task = [self startTaskWithRequest:[self postRequestWithOldScheme:@"https"]];
    XCTAssertNotNil(task.failError);
    XCTAssertFalse(task.receivedResponse);
}

- (void)testRejectsForgedToken {
    NSMutableURLRequest *request = [self postRequestWithOldScheme:@"https"];
    [request setValue:[NSUUID UUID].UUIDString forHTTPHeaderField:@"X-Moss-Post-Token"];
    MossFakeURLSchemeTask *task = [self startTaskWithRequest:request];
    XCTAssertNotNil(task.failError);
}

- (void)testRejectsPageInitiatedPostNavigation {
    // A page navigating to post: on its own carries no custom headers.
    MossFakeURLSchemeTask *task = [self startTaskWithRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@"post://example.com/transfer"]]];
    XCTAssertNotNil(task.failError);
    XCTAssertFalse(task.receivedResponse);
}

- (void)testRejectsNonPostScheme {
    MossFakeURLSchemeTask *task = [self startTaskWithRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:@"kwebkit://other"]]];
    XCTAssertNotNil(task.failError);
}

- (void)testLegacyCustomProtocolRemoved {
    XCTAssertNil(NSClassFromString(@"MossWKCustomProtocol"));
}

@end

#pragma mark - End to end: WKWebView passes the token header to the handler

@interface MossNavigationRecorder : NSObject <WKNavigationDelegate>
@property (nonatomic, strong) XCTestExpectation *expectation;
@property (nonatomic, strong, nullable) NSError *error;
@end

@implementation MossNavigationRecorder
- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    self.error = error;
    [self.expectation fulfill];
}
- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    [self.expectation fulfill];
}
@end

@interface MossURLSchemeHandlerWebViewTests : XCTestCase
@end

@implementation MossURLSchemeHandlerWebViewTests

- (NSError *)loadInWebView:(NSURLRequest *)request {
    WKWebView *webView = [[WKWebView alloc] initWithFrame:CGRectMake(0, 0, 100, 100) configuration:[MossWKWebView defaultConfiguration]];
    MossNavigationRecorder *recorder = [MossNavigationRecorder new];
    recorder.expectation = [self expectationWithDescription:@"navigation"];
    webView.navigationDelegate = recorder;
    [webView loadRequest:request];
    [self waitForExpectations:@[recorder.expectation] timeout:20];
    return recorder.error;
}

- (NSMutableURLRequest *)localPostRequest {
    // 59999 on localhost is closed: a forwarded request fails with a network error.
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:@"post://127.0.0.1:59999/post"]];
    [request setValue:@"http" forHTTPHeaderField:@"oldScheme"];
    [request setValue:@"k=v" forHTTPHeaderField:@"bodyParam"];
    return request;
}

/// An authorized request is forwarded (the failure is a network error, not a handler rejection).
- (void)testAuthorizedRequestIsForwarded {
    NSMutableURLRequest *request = [self localPostRequest];
    [[MossURLSchemeHandler sharedHandler] authorizePostRequest:request];
    NSError *error = [self loadInWebView:request];
    XCTAssertNotNil(error);
    XCTAssertEqualObjects(error.domain, NSURLErrorDomain, @"%@", error);
}

/// A post: request without a token is rejected by the handler.
- (void)testUnauthorizedRequestRejected {
    NSError *error = [self loadInWebView:[self localPostRequest]];
    XCTAssertNotNil(error);
    XCTAssertEqualObjects(error.domain, @"MossURLSchemeHandler", @"%@", error);
}

/// An authorized request without oldScheme is rejected instead of being passed through.
- (void)testAuthorizedRequestWithoutOldSchemeRejected {
    NSMutableURLRequest *request = [self localPostRequest];
    [request setValue:nil forHTTPHeaderField:@"oldScheme"];
    [[MossURLSchemeHandler sharedHandler] authorizePostRequest:request];
    NSError *error = [self loadInWebView:request];
    XCTAssertNotNil(error);
    XCTAssertEqualObjects(error.domain, @"MossURLSchemeHandler", @"%@", error);
}

@end
