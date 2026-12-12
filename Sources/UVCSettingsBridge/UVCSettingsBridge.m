#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <dlfcn.h>
#import "UVCSettingsBridge.h"

static _Thread_local char lastError[512];
static void fail(NSString *message) { snprintf(lastError, sizeof(lastError), "%s", message.UTF8String); }
const char *UVCLastError(void) { return lastError; }
static id preferences(void) {
    // Keep the framework loaded: the returned object's implementation lives in it.
    static void *handle;
    if (!handle) handle = dlopen("/System/Library/PrivateFrameworks/UniversalControl.framework/UniversalControl", RTLD_NOW);
    if (!handle) { fail(@"이 macOS에서 유니버설 컨트롤 설정 API를 불러올 수 없습니다."); return nil; }
    Class cls = NSClassFromString(@"UVCPreferences");
    SEL shared = sel_registerName("sharedPreferences");
    if (!cls || ![cls respondsToSelector:shared]) { fail(@"이 macOS에서 유니버설 컨트롤 설정 API를 지원하지 않습니다."); return nil; }
    id object = ((id (*)(id, SEL))objc_msgSend)(cls, shared);
    for (NSString *name in @[@"isSupported", @"enabled", @"setEnabled:"]) {
        if (![object respondsToSelector:NSSelectorFromString(name)]) { fail(@"유니버설 컨트롤 설정 API가 변경되었습니다."); return nil; }
    }
    if (!((BOOL (*)(id, SEL))objc_msgSend)(object, sel_registerName("isSupported"))) {
        fail(@"이 Mac은 유니버설 컨트롤을 지원하지 않습니다."); return nil;
    }
    return object;
}
int UVCReadEnabled(void) { @autoreleasepool { @try {
    lastError[0] = 0;
    id object = preferences();
    return object ? (((BOOL (*)(id, SEL))objc_msgSend)(object, sel_registerName("enabled")) ? 1 : 0) : -1;
} @catch (NSException *exception) { fail(exception.reason ?: @"설정을 읽지 못했습니다."); return -1; } } }
int UVCWriteEnabled(bool enabled) { @autoreleasepool { @try {
    lastError[0] = 0;
    id object = preferences();
    if (!object) return -1;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(object, sel_registerName("setEnabled:"), enabled);
    return ((BOOL (*)(id, SEL))objc_msgSend)(object, sel_registerName("enabled")) == enabled ? (enabled ? 1 : 0) : -1;
} @catch (NSException *exception) { fail(exception.reason ?: @"설정을 변경하지 못했습니다."); return -1; } } }
