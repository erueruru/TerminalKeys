#pragma once
#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
#import "Lessons.h"

// Only the named physical keys in the reference have a representation here.
// There is no input text, key history, pasteboard or shell access.
static NSString *TKStroke(CGKeyCode code, NSEventModifierFlags flags, BOOL practice, BOOL pending) {
    const NSEventModifierFlags ctrl=NSEventModifierFlagControl, alt=NSEventModifierFlagOption, shift=NSEventModifierFlagShift;
    flags &= ctrl|alt|shift|NSEventModifierFlagCommand;
    if(flags & NSEventModifierFlagCommand) return nil;
    if(flags == ctrl) {
        switch (code) {
            case kVK_ANSI_A: return @"Ctrl+A"; case kVK_ANSI_E: return @"Ctrl+E";
            case kVK_ANSI_B: return @"Ctrl+B"; case kVK_ANSI_F: return @"Ctrl+F";
            case kVK_ANSI_U: return @"Ctrl+U"; case kVK_ANSI_K: return @"Ctrl+K";
            case kVK_ANSI_W: return @"Ctrl+W"; case kVK_ANSI_Y: return @"Ctrl+Y";
            case kVK_ANSI_P: return @"Ctrl+P"; case kVK_ANSI_N: return @"Ctrl+N";
            case kVK_ANSI_R: return @"Ctrl+R"; case kVK_ANSI_L: return @"Ctrl+L";
            case kVK_ANSI_RightBracket: return pending||practice ? @"Ctrl+]" : nil;
        }
    }
    if (flags==(ctrl|shift) && code==kVK_ANSI_Minus) return @"Ctrl+_";
    if (flags==alt || (!flags && (practice || pending))) {
        NSString *t=nil;
        switch(code) {
            case kVK_ANSI_B: t=@"b"; break; case kVK_ANSI_F: t=@"f"; break;
            case kVK_ANSI_D: t=@"d"; break; case kVK_ANSI_Period: t=@"."; break;
        }
        if(t) return flags==alt ? [@"Esc " stringByAppendingString:t] : t;
    }
    if (!flags && code==kVK_Escape) return @"Esc";
    if (!flags && code==kVK_Space && (pending||practice)) return @"空格";
    if (practice) {
        if (code==kVK_ANSI_G && flags==shift) return @"G";
        if (code==kVK_ANSI_G && !flags) return @"g";
        if (code==kVK_ANSI_4 && flags==shift) return @"$";
        if (code==kVK_ANSI_0 && !flags) return @"0";
    }
    return nil;
}

static BOOL TKTerminalFront(void) {
    NSString *identifier=NSWorkspace.sharedWorkspace.frontmostApplication.bundleIdentifier;
    static NSSet *terminalIDs;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        terminalIDs=[NSSet setWithArray:@[@"com.apple.Terminal",@"com.googlecode.iterm2",
            @"com.mitchellh.ghostty",@"net.kovidgoyal.kitty",@"org.alacritty",
            @"com.github.wez.wezterm",@"dev.warp.Warp-Stable",@"cn.sshterm.free",
            @"com.lemonmojo.RoyalTSX.App"]];
    });
    return identifier && [terminalIDs containsObject:identifier];
}

@interface TKFollower : NSObject
@property (nonatomic,copy) void (^recognized)(NSString *);
@property (nonatomic,copy) void (^suggest)(NSString *);
@property (nonatomic,copy) void (^stateChanged)(void);
@property (nonatomic,readonly) BOOL active;
@property (nonatomic) BOOL zsh;
- (void)stop;
- (BOOL)start;
@end

@implementation TKFollower {
    CFMachPortRef _tap;
    CFRunLoopSourceRef _source;
    NSString *_prefix;
    double _deadline;
    CGKeyCode _direction;
    int _arrowCount;
    double _lastArrow, _suggestedAt;
}
- (BOOL)active { return _tap && CGEventTapIsEnabled(_tap); }
- (void)stop {
    _prefix=nil; _deadline=0; _arrowCount=0; _lastArrow=0;
    if (_source) {
        CFRunLoopRemoveSource(CFRunLoopGetMain(),_source,kCFRunLoopCommonModes);
        CFRelease(_source); _source=NULL;
    }
    if (_tap) {
        CGEventTapEnable(_tap,false);
        CFMachPortInvalidate(_tap); CFRelease(_tap); _tap=NULL;
    }
}
- (void)accept:(CGEventRef)e {
    double now=NSProcessInfo.processInfo.systemUptime;
    CGKeyCode code=(CGKeyCode)CGEventGetIntegerValueField(e,kCGKeyboardEventKeycode);
    NSEventModifierFlags flags=(NSEventModifierFlags)CGEventGetFlags(e);
    BOOL plain=!(flags & (NSEventModifierFlagCommand|NSEventModifierFlagOption|NSEventModifierFlagControl|NSEventModifierFlagShift));
    if (plain && (code==kVK_LeftArrow || code==kVK_RightArrow || code==kVK_Delete)) {
        _prefix=nil;
        if (_direction!=code || now-_lastArrow>.68) _arrowCount=0;
        _direction=code; _lastArrow=now;
        _arrowCount++;
        if (_arrowCount==5 && now-_suggestedAt>6 && self.suggest) {
            _suggestedAt=now;
            self.suggest(code==kVK_LeftArrow ? @"Esc b" : code==kVK_RightArrow ? @"Ctrl+E" : @"Ctrl+W");
        }
        return;
    }
    _arrowCount=0;
    if(CGEventGetIntegerValueField(e,kCGKeyboardEventAutorepeat)) return;
    if(_deadline < now) _prefix=nil;
    NSString *k=TKStroke(code,flags,NO,_prefix!=nil);
    if(!k) { _prefix=nil; return; }
    NSString *s=_prefix ? [NSString stringWithFormat:@"%@ %@",_prefix,k] : k;
    _prefix=nil;
    if ([k isEqual:@"Esc"]) { _prefix=@"Esc"; _deadline=now+1.8; return; }
    if(!_zsh && [s isEqual:@"Esc Ctrl+]"]) { _prefix=s; _deadline=now+2.0; return; }
    if(_zsh && [s isEqual:@"Esc b"]) { _prefix=s; _deadline=now+1.35; }
    if([s hasPrefix:@"Esc "] && ![s isEqual:@"Esc Ctrl+] 空格"] &&
       ![s isEqual:@"Esc b Ctrl+B"] && ![s isEqual:@"Esc b"] && ![s isEqual:@"Esc f"] &&
       ![s isEqual:@"Esc ."] && ![s isEqual:@"Esc d"]) s=k;
    if(self.recognized) self.recognized(s);
}
static CGEventRef TKTap(CGEventTapProxy proxy, CGEventType kind, CGEventRef e, void *context) {
    @autoreleasepool {
        TKFollower *f=(__bridge TKFollower *)context;
        if(kind==kCGEventTapDisabledByTimeout || kind==kCGEventTapDisabledByUserInput) {
            if(f->_tap && kind==kCGEventTapDisabledByTimeout && TKTerminalFront()) CGEventTapEnable(f->_tap,true);
            if(f.stateChanged) f.stateChanged();
        } else if(kind==kCGEventKeyDown && e && TKTerminalFront()) {
            [f accept:e];
        }
    }
    return e;
}
- (BOOL)start {
    if (self.active) return YES;
    [self stop];
    if (!TKTerminalFront() || !CGPreflightListenEventAccess()) return NO;
    _tap=CGEventTapCreate(kCGSessionEventTap,kCGTailAppendEventTap,kCGEventTapOptionListenOnly,
                          CGEventMaskBit(kCGEventKeyDown),TKTap,(__bridge void *)self);
    if(!_tap) return NO;
    _source=CFMachPortCreateRunLoopSource(kCFAllocatorDefault,_tap,0);
    if(!_source){ [self stop]; return NO; }
    CFRunLoopAddSource(CFRunLoopGetMain(),_source,kCFRunLoopCommonModes);
    CGEventTapEnable(_tap,true);
    return self.active;
}
- (void)dealloc { [self stop]; }
@end
