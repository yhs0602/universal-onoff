#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <dlfcn.h>

static BOOL readFlag(id object, const char *name) {
    SEL selector = sel_registerName(name);
    if (![object respondsToSelector:selector]) {
        @throw [NSException exceptionWithName:@"UnsupportedAPI" reason:@(name) userInfo:nil];
    }
    return ((BOOL (*)(id, SEL))objc_msgSend)(object, selector);
}
static NSDictionary *snapshot(id preferences) {
    return @{@"supported": @(readFlag(preferences, "isSupported")),
             @"enabled": @(readFlag(preferences, "enabled")),
             @"automation": @(readFlag(preferences, "automation")),
             @"magicEdgesEnabled": @(readFlag(preferences, "magicEdgesEnabled"))};
}
int main(int argc, const char *argv[]) { @autoreleasepool {
    if (argc != 2 || (strcmp(argv[1], "status") && strcmp(argv[1], "on") && strcmp(argv[1], "off"))) {
        fprintf(stderr, "Usage: uvc-settings-poc status|on|off\n"); return 2;
    }
    if (!dlopen("/System/Library/PrivateFrameworks/UniversalControl.framework/UniversalControl", RTLD_NOW)) {
        fprintf(stderr, "Cannot load framework: %s\n", dlerror()); return 1;
    }
    @try {
        Class cls = NSClassFromString(@"UVCPreferences");
        SEL shared = sel_registerName("sharedPreferences");
        if (!cls || ![cls respondsToSelector:shared]) {
            fprintf(stderr, "UVCPreferences API unavailable\n"); return 1;
        }
        id preferences = ((id (*)(id, SEL))objc_msgSend)(cls, shared);
        if (!preferences) return 1;
        NSDictionary *before = snapshot(preferences);
        BOOL mutation = strcmp(argv[1], "status") != 0;
        BOOL desired = strcmp(argv[1], "on") == 0;
        if (mutation) {
            SEL setter = sel_registerName("setEnabled:");
            if (![before[@"supported"] boolValue] || ![preferences respondsToSelector:setter]) {
                fprintf(stderr, "Universal Control not supported\n"); return 1;
            }
            ((void (*)(id, SEL, BOOL))objc_msgSend)(preferences, setter, desired);
            // Allow framework notifications and preference writes to settle.
            NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:2];
            while ([deadline timeIntervalSinceNow] > 0) {
                [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
            }
        }
        NSDictionary *after = snapshot(preferences);
        NSDictionary *result = @{@"command": @(argv[1]), @"before": before, @"after": after,
            @"scope": @"global-feature-setting; not per-device connection state"};
        NSData *json = [NSJSONSerialization dataWithJSONObject:result options:NSJSONWritingSortedKeys error:nil];
        puts([[NSString alloc] initWithData:json encoding:NSUTF8StringEncoding].UTF8String);
        return mutation && [after[@"enabled"] boolValue] != desired ? 3 : 0;
    } @catch (NSException *exception) {
        fprintf(stderr, "API failure: %s: %s\n", exception.name.UTF8String, exception.reason.UTF8String);
        return 1;
    }
} }
