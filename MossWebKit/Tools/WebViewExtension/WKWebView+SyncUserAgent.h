//
//  WKWebView+SyncConfigUA.h
//  MossWebKit
//

#import <WebKit/WebKit.h>

typedef NS_ENUM (NSInteger, CustomUserAgentType){
    CustomUserAgentTypeReplace,     //Replace the entire UA
    CustomUserAgentTypeAppend,      //Append a string to the original UA
};


@interface WKWebView (SyncUserAgent)

/**
 *  Set the UserAgent
 *
 *  @param type            replace or append original UA
 *  @param customUserAgent    customUserAgent
 */
- (void)syncCustomUserAgentWithType:(CustomUserAgentType)type
                    customUserAgent:(NSString *)customUserAgent;

@end
