//
//  TablePlusHack.m
//  dylib_dobby_hook
//
//  Created by artemis on 2024/1/15.
//

#import <Foundation/Foundation.h>
#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>
#import "Constant.h"
#import "HackProtocolDefault.h"

static NSString *const kTablePlusLicenseKey = @"TP-12345678-1234-1234-1234-123456789012";
// 更新有效期，可按需改成任意 yyyy-MM-dd 日期
static NSString *const kTablePlusUpdatesAvailableUntil = @"2099-12-31";

static NSDateFormatter *TPDateFormatter(void) {
    static NSDateFormatter *formatter = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        formatter = [[NSDateFormatter alloc] init];
        formatter.dateFormat = @"yyyy-MM-dd";
        formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    });
    return formatter;
}

static NSString *TPDateString(NSDate *date) {
    return [TPDateFormatter() stringFromDate:date];
}

static NSInteger TPDaysUntil(NSString *dateString) {
    NSDate *targetDate = [TPDateFormatter() dateFromString:dateString];
    if (!targetDate) {
        return 0;
    }
    NSCalendar *calendar = [NSCalendar currentCalendar];
    NSDate *today = [calendar startOfDayForDate:[NSDate date]];
    NSDate *target = [calendar startOfDayForDate:targetDate];
    NSInteger days = [calendar components:NSCalendarUnitDay fromDate:today toDate:target options:0].day;
    return MAX(0, days);
}

static NSString *TPUpdatesAvailableUntil(void) {
    return kTablePlusUpdatesAvailableUntil;
}

static BOOL TPHasLicenseFile(void) {
    NSArray<NSString *> *paths = @[
        [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/com.tinyapp.TablePlus/.licensemac"],
        @"/Users/Shared/.licensemac"
    ];
    for (NSString *path in paths) {
        if ([[NSFileManager defaultManager] fileExistsAtPath:path]) {
            return YES;
        }
    }
    return NO;
}

@interface TablePlusURLProtocol : NSURLProtocol
@end

@interface TablePlusURLProtocol ()
@property (nonatomic, strong) NSDictionary *jsonBody;
@property (nonatomic, assign) BOOL jsonParsed;
@end

@implementation TablePlusURLProtocol

+ (BOOL)canInitWithRequest:(NSURLRequest *)request {
    NSString *url = request.URL.absoluteString;
    if (![url containsString:@"tableplus.com"]) {
        return NO;
    }
    return [url containsString:@"/v1/apps/osx/tableplus"] ||
           [url containsString:@"/v1/licenses/register"] ||
           [url containsString:@"/v1/licenses/devices"];
}

+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request {
    return request;
}

- (NSDictionary *)requestJSON {
    if (self.jsonParsed) {
        return self.jsonBody;
    }
    self.jsonParsed = YES;
    NSData *body = self.request.HTTPBody;
    if (!body && self.request.HTTPBodyStream) {
        NSInputStream *stream = self.request.HTTPBodyStream;
        NSMutableData *data = [NSMutableData data];
        [stream open];
        uint8_t buffer[1024];
        NSInteger length;
        while ((length = [stream read:buffer maxLength:sizeof(buffer)]) > 0) {
            [data appendBytes:buffer length:length];
        }
        [stream close];
        body = data;
    }
    if (body.length == 0) {
        return nil;
    }
    id json = [NSJSONSerialization JSONObjectWithData:body options:0 error:nil];
    self.jsonBody = [json isKindOfClass:[NSDictionary class]] ? json : nil;
    return self.jsonBody;
}

- (NSString *)deviceID {
    NSURLComponents *components = [NSURLComponents componentsWithURL:self.request.URL resolvingAgainstBaseURL:NO];
    for (NSURLQueryItem *item in components.queryItems) {
        if ([item.name isEqualToString:@"deviceID"] && item.value.length > 0) {
            return item.value;
        }
    }
    id value = [self requestJSON][@"deviceID"];
    return [value isKindOfClass:[NSString class]] ? value : @"";
}

- (NSString *)licenseKey {
    id value = [self requestJSON][@"licenseKey"];
    return [value isKindOfClass:[NSString class]] && [value length] > 0 ? value : kTablePlusLicenseKey;
}

- (NSData *)fakeResponseData {
    NSString *url = self.request.URL.absoluteString;
    NSString *email = [Constant G_EMAIL_ADDRESS_FMT];
    NSString *licenseKey = [self licenseKey];
    NSString *updatesUntil = TPUpdatesAvailableUntil();
    NSDictionary *payload = nil;

    if ([url containsString:@"/v1/licenses/register"]) {
        payload = @{
            @"Code": @200,
            @"Message": @"Ok",
            @"Data": @{
                @"sign": @"12345678901234567890123456789012345678901234567890",
                @"email": email,
                @"deviceID": [self deviceID],
                @"licenseKey": licenseKey,
                @"purchasedAt": TPDateString([NSDate date]),
                @"updatesAvailableUntil": updatesUntil
            }
        };
    } else if ([url containsString:@"/v1/licenses/devices"]) {
        payload = @{
            @"Code": @200,
            @"Message": @"Ok",
            @"Data": @{
                @"DeviceID": [self deviceID],
                @"UpdatesAvailableUntilString": updatesUntil
            }
        };
    } else {
        payload = @{
            @"Code": @200,
            @"Message": @"Ok",
            @"Data": @{
                @"Build": [Constant getCurrentAppCFBundleVersion] ?: @"",
                @"DayBeforeExpiration": @(TPDaysUntil(updatesUntil)),
                @"LicenseKey": licenseKey,
                @"NeedToUpdate": @NO,
                @"NumOfUpdates": @0,
                @"PushLocalNoti": @NO,
                @"Tittle": email,
                @"IsBlocked": @NO
            }
        };
    }
    return [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
}

- (void)startLoading {
    NSData *data = [self fakeResponseData];
    NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:self.request.URL
                                                              statusCode:200
                                                             HTTPVersion:@"HTTP/1.1"
                                                            headerFields:@{@"Content-Type": @"application/json"}];
    NSLogger(@"[TablePlusHack] Intercept %@ %@", self.request.HTTPMethod, self.request.URL.absoluteString);
    [self.client URLProtocol:self didReceiveResponse:response cacheStoragePolicy:NSURLCacheStorageNotAllowed];
    [self.client URLProtocol:self didLoadData:data];
    [self.client URLProtocolDidFinishLoading:self];
}

- (void)stopLoading {
}

@end

static void TPInjectProtocol(NSURLSessionConfiguration *configuration) {
    if (!configuration) {
        return;
    }
    NSMutableArray<Class> *protocols = [configuration.protocolClasses mutableCopy] ?: [NSMutableArray array];
    if (![protocols containsObject:[TablePlusURLProtocol class]]) {
        [protocols insertObject:[TablePlusURLProtocol class] atIndex:0];
        configuration.protocolClasses = protocols;
    }
}

static void TPSwizzleClassMethod(Class cls, SEL originalSelector, SEL swizzledSelector) {
    Method originalMethod = class_getClassMethod(cls, originalSelector);
    Method swizzledMethod = class_getClassMethod(cls, swizzledSelector);
    if (originalMethod && swizzledMethod) {
        method_exchangeImplementations(originalMethod, swizzledMethod);
    }
}

@implementation NSURLSessionConfiguration (TablePlusHook)
+ (NSURLSessionConfiguration *)tp_defaultSessionConfiguration {
    NSURLSessionConfiguration *configuration = [self tp_defaultSessionConfiguration];
    TPInjectProtocol(configuration);
    return configuration;
}
+ (NSURLSessionConfiguration *)tp_ephemeralSessionConfiguration {
    NSURLSessionConfiguration *configuration = [self tp_ephemeralSessionConfiguration];
    TPInjectProtocol(configuration);
    return configuration;
}
@end

@implementation NSURLSession (TablePlusHook)
+ (NSURLSession *)tp_sessionWithConfiguration:(NSURLSessionConfiguration *)configuration {
    TPInjectProtocol(configuration);
    return [self tp_sessionWithConfiguration:configuration];
}
+ (NSURLSession *)tp_sessionWithConfiguration:(NSURLSessionConfiguration *)configuration
                                     delegate:(id)delegate
                                delegateQueue:(NSOperationQueue *)queue {
    TPInjectProtocol(configuration);
    return [self tp_sessionWithConfiguration:configuration delegate:delegate delegateQueue:queue];
}
@end

@interface TablePlusHack : HackProtocolDefault

@end

@implementation TablePlusHack

+ (NSString *)getAppName {
    return @"com.tinyapp.TablePlus";
}

+ (NSString *)getSupportAppVersion {
    return @"27.";
}

- (void)firstLaunch {
}

- (BOOL)hack {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        [NSURLProtocol registerClass:[TablePlusURLProtocol class]];
        TPSwizzleClassMethod([NSURLSessionConfiguration class],
                             @selector(defaultSessionConfiguration),
                             @selector(tp_defaultSessionConfiguration));
        TPSwizzleClassMethod([NSURLSessionConfiguration class],
                             @selector(ephemeralSessionConfiguration),
                             @selector(tp_ephemeralSessionConfiguration));
        TPSwizzleClassMethod([NSURLSession class],
                             @selector(sessionWithConfiguration:),
                             @selector(tp_sessionWithConfiguration:));
        TPSwizzleClassMethod([NSURLSession class],
                             @selector(sessionWithConfiguration:delegate:delegateQueue:),
                             @selector(tp_sessionWithConfiguration:delegate:delegateQueue:));
    });

    if (!TPHasLicenseFile()) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (TPHasLicenseFile()) {
                return;
            }
            NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"tableplus://license/activate?key=%@", kTablePlusLicenseKey]];
            NSLogger(@"[TablePlusHack] Auto activate license");
            [[NSWorkspace sharedWorkspace] openURL:url];
        });
    }
    return YES;
}

@end
