#import "Keys.h"
#import "Graphics.h"

static const CGFloat W=346, RH=34, First=91, MiniH=48, MiniW=316;
static NSUserDefaults *Prefs(void){return NSUserDefaults.standardUserDefaults;}
static CGFloat Clamp(CGFloat x,CGFloat lo,CGFloat hi){return MIN(MAX(x,lo),MAX(lo,hi));}
static NSRect Box(CGFloat x,CGFloat y,CGFloat w,CGFloat h){return NSMakeRect(x,y,w,h);}
@class Board;
@interface KeyPanel : NSPanel
@property BOOL training;
@end
@implementation KeyPanel
- (BOOL)canBecomeKeyWindow { return _training; }
- (BOOL)canBecomeMainWindow { return NO; }
@end

@interface Board : NSView <NSWindowDelegate>
@property (weak) KeyPanel *panel;
@property (nonatomic) TKFollower *follower;
@property (nonatomic) BOOL zsh, compact, practicing, following, terminalOnly, hiddenByUser, keyAvailable;
@property (nonatomic) NSInteger tab, index, hover, correct, hits, state, step, serial;
@property (nonatomic) CGFloat intensity, phase;
@property (nonatomic,copy) NSString *message;
@property (nonatomic,copy) NSArray<NSDictionary *> *lessons;
@property (nonatomic) NSTimer *animation;
@property (nonatomic) NSTimer *rotation;
@property (nonatomic,weak) NSVisualEffectView *glass;
@property (nonatomic) NSStatusItem *statusItem;
- (void)updateVisibility;
- (void)restore;
- (void)toggleVisible;
- (void)popup:(id)sender;
- (void)resize:(BOOL)remember;
- (void)exitTraining;
- (void)buildButtons;
- (void)activate:(NSInteger)index source:(NSInteger)source;
@end

@implementation Board
- (BOOL)isFlipped {return YES;}
- (BOOL)acceptsFirstResponder { return self.practicing; }
- (BOOL)needsPanelToBecomeKey {return self.practicing;}
- (BOOL)acceptsFirstMouse:(NSEvent *)event {return YES;}
- (BOOL)mouseDownCanMoveWindow {return NO;}
- (void)mouseDown:(NSEvent *)e {
    NSPoint p=[self convertPoint:e.locationInWindow fromView:nil];
    if(p.y < 47 || self.compact) {
        if(e.clickCount==2) [self toggleCompact];
        else [self.panel performWindowDragWithEvent:e];
    }
}
- (CGFloat)detailY { return First+RH*self.lessons.count+7; }
- (CGFloat)boardHeight {return self.compact?MiniH:[self detailY]+138;}
- (CGFloat)boardWidth {return self.compact?MiniW:W;}
- (NSRect)rowRect:(NSInteger)i {return Box(11, First+i*RH+1, W-22, RH-2);}
- (NSRect)tabRect:(NSInteger)i {return Box(15+i*(W-30)/4.,50,(W-30)/4.,29);}
- (NSDictionary *)current {return self.lessons[self.index];}
- (instancetype)initWithFrame:(NSRect)frame {
    if((self=[super initWithFrame:frame])) {
        _zsh=[Prefs() boolForKey:@"zsh"];
        _compact=[Prefs() boolForKey:@"mini"];
        _intensity=[Prefs() doubleForKey:@"intensity"]?:.90;
        _terminalOnly=[Prefs() boolForKey:@"terminalOnly"];
        _following=[Prefs() boolForKey:@"follow"];
        _tab=(NSInteger)Clamp([Prefs() integerForKey:@"tab"],0,3);
        _lessons=TKLessons(_zsh,_tab);
        _index= [Prefs() objectForKey:@"item"] ? (NSInteger)Clamp([Prefs() integerForKey:@"item"],0,_lessons.count-1) : 1;
        _hover=-1; _phase=1;
        _follower=[TKFollower new]; _follower.zsh=_zsh;
        __weak Board *weak=self;
        _follower.recognized=^(NSString *key){[weak observed:key suggest:NO];};
        _follower.suggest=^(NSString *key){[weak observed:key suggest:YES];};
        _follower.stateChanged=^{weak.needsDisplay=YES;};
    } return self;
}
- (NSScreen *)desiredScreen {
    NSPoint p=NSMakePoint([Prefs() doubleForKey:@"right"],[Prefs() doubleForKey:@"top"]);
    if([Prefs() objectForKey:@"right"]) {
        for(NSScreen *s in NSScreen.screens) if(NSPointInRect(NSMakePoint(p.x-2,p.y-2),s.frame)) return s;
    }
    return NSScreen.mainScreen ?: NSScreen.screens.firstObject;
}
- (void)restore {
    NSScreen *scr=[self desiredScreen]; if (!scr) return;
    NSRect bounds=scr.visibleFrame;
    CGFloat r=[Prefs() doubleForKey:@"right"], t=[Prefs() doubleForKey:@"top"];
    if(![Prefs() objectForKey:@"right"] || !NSPointInRect(NSMakePoint(r-2,t-2),scr.frame)) {
        r=NSMaxX(bounds)-20; t=NSMaxY(bounds)-22;
    }
    [self placeAt:r top:t screen:scr];
}
- (void)placeAt:(CGFloat)right top:(CGFloat)top screen:(NSScreen *)screen {
    CGFloat w=[self boardWidth],h=[self boardHeight];
    NSRect b=screen.visibleFrame;
    CGFloat x=Clamp(right-w,NSMinX(b)+4,NSMaxX(b)-w-4);
    CGFloat y=Clamp(top-h,NSMinY(b)+4,NSMaxY(b)-h-4);
    [self.panel setFrame:Box(round(x),round(y),w,h) display:YES];
    self.frame=Box(0,0,w,h);
    self.panel.contentView.layer.cornerRadius=_compact?16:20;
    [self buildButtons]; [self.panel invalidateShadow]; self.needsDisplay=YES;
}
- (void)resize:(BOOL)remember {
    NSRect f=self.panel.frame;
    [self placeAt:NSMaxX(f) top:NSMaxY(f) screen:self.panel.screen ?: [self desiredScreen]];
    if(remember) [self saveLocation];
}
- (void)saveLocation {
    NSRect f=self.panel.frame; if(f.size.width<5) return;
    [Prefs() setDouble:NSMaxX(f) forKey:@"right"]; [Prefs() setDouble:NSMaxY(f) forKey:@"top"];
}
- (void)windowDidMove:(NSNotification *)note { [self saveLocation]; }
- (void)windowDidResignKey:(NSNotification *)note {if(self.practicing)[self exitTraining];}
- (void)resetPosition {
    [Prefs() removeObjectForKey:@"right"]; [Prefs() removeObjectForKey:@"top"];
    [self restore]; [self showNow];
}
- (void)refreshMode {
    self.follower.zsh=_zsh;
    if(self.following && self.panel.isVisible && !self.practicing && TKTerminalFront()) [self.follower start];
    else [self.follower stop];
    [self scheduleRotation];
    self.needsDisplay=YES;
}
- (void)scheduleRotation {
    [self.rotation invalidate]; self.rotation=nil;
    if(!self.compact || !self.panel.isVisible || ![Prefs() boolForKey:@"rotate"]) return;
    __weak Board *weak=self;
    self.rotation=[NSTimer scheduledTimerWithTimeInterval:30 repeats:YES block:^(NSTimer *timer) {
        Board *board=weak;
        if (!board || !board.compact) { [timer invalidate]; return; }
        if(board.state || NSPointInRect(NSEvent.mouseLocation,board.panel.frame)) return;
        [board nextHint];
    }];
    self.rotation.tolerance=2;
}
- (void)nextHint {
    NSInteger n=self.index+1,t=self.tab;
    if(n>=(NSInteger)self.lessons.count){t=(t+1)%4; n=0;}
    [self chooseTab:t index:n]; [self activate:n source:1];
}
- (void)toggleRotation {
    BOOL enable=![Prefs() boolForKey:@"rotate"];
    [Prefs() setBool:enable forKey:@"rotate"];
    if(enable && !self.compact) [self toggleCompact];
    [self scheduleRotation];
}
- (void)updateVisibility {
    BOOL visible=!_hiddenByUser && (!_terminalOnly || TKTerminalFront() || _practicing);
    if (visible) {
        if(!self.panel.isVisible) [self.panel orderFrontRegardless];
    } else { [self.panel orderOut:nil]; }
    [self refreshMode];
}
- (void)showNow {
    self.hiddenByUser=NO;
    [self.panel orderFrontRegardless]; [self refreshMode];
}
- (void)hideNow {
    self.hiddenByUser=YES; [self exitTraining]; [self updateVisibility];
}
- (void)toggleVisible {
    if (self.panel.isVisible) [self hideNow]; else [self showNow];
}
- (void)toggleCompact {
    [self exitTraining]; _compact=!_compact; [Prefs() setBool:_compact forKey:@"mini"];
    [self resize:YES]; [self refreshMode];
}
- (void)saveIndex {
    [Prefs() setInteger:_tab forKey:@"tab"]; [Prefs() setInteger:_index forKey:@"item"];
}
- (void)clearFeedback {
    self.serial++; [self.animation invalidate]; self.animation=nil;
    _state=0; _message=nil; _step=0; _phase=_practicing?0:1; self.needsDisplay=YES;
}
- (void)chooseTab:(NSInteger)n index:(NSInteger)i {
    [self clearFeedback]; _tab=n; _lessons=TKLessons(_zsh,n);
    _index=MIN(i,(NSInteger)_lessons.count-1);
    [self saveIndex]; [self resize:NO];
}
- (void)setShell:(BOOL)zsh {
    _zsh=zsh; [Prefs() setBool:zsh forKey:@"zsh"]; [_follower stop];
    [self chooseTab:_tab index:_index]; [self refreshMode];
}
- (void)observed:(NSString *)key suggest:(BOOL)suggest {
    if(!self.following || self.practicing || !self.panel.isVisible) return;
    for(NSInteger t=0;t<3;t++) {
        NSArray *arr=TKLessons(self.zsh,t);
        for(NSInteger i=0;i<(NSInteger)arr.count;i++) {
            if(![arr[i][@"keys"] isEqual:key]) continue;
            if(self.tab!=t) {
                [self clearFeedback]; self.tab=t; self.lessons=arr; self.index=i;
                [self resize:NO];
            }
            [self activate:i source:suggest?5:2];
            if(suggest) [self scheduleRotation];
            return;
        }
    }
}
- (void)after:(NSTimeInterval)secs action:(Action)action {
    NSInteger token=self.serial;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(secs*NSEC_PER_SEC)),dispatch_get_main_queue(),^{
        if(self.serial==token) action();
    });
}
- (void)animateSample {
    [self.animation invalidate];
    if(NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion) {self.phase=1; self.needsDisplay=YES; return;}
    self.phase=0; CFTimeInterval start=CACurrentMediaTime();
    __weak Board *weak=self;
    self.animation=[NSTimer scheduledTimerWithTimeInterval:1./50. repeats:YES block:^(NSTimer *timer){
        Board *b=weak;
        if(!b) {[timer invalidate]; return;}
        CGFloat t=Clamp((CACurrentMediaTime()-start-.16)/.42,0,1);
        b.phase=t*t*(3.-2.*t); b.needsDisplay=YES;
        if(t>=1){[timer invalidate]; b.animation=nil;}
    }];
    self.animation.tolerance=.004;
}
- (void)activate:(NSInteger)index source:(NSInteger)source {
    [self clearFeedback]; self.index=index;
    if(source==1 || source==3) [self saveIndex];
    if(self.practicing && source==1) {self.needsDisplay=YES; return;}
    self.state=source; [self animateSample];
    if(source==3) {
        self.correct++; self.hits++;
        [self after:1.25 action:^{
            [self clearFeedback]; self.index=(self.index+1)%self.lessons.count; [self saveIndex];
            self.needsDisplay=YES;
        }];
    } else {
        [self after:source==5?5.0:2.35 action:^{ [self clearFeedback]; }];
    }
}
- (void)startTraining {
    if(self.compact) [self toggleCompact];
    [self.follower stop]; self.practicing=YES; self.panel.training=YES; self.panel.becomesKeyOnlyIfNeeded=NO;
    self.correct=0; self.hits=0;
    [self clearFeedback]; [self.panel makeKeyAndOrderFront:nil]; [self.panel makeFirstResponder:self];
    [self buildButtons];
    if(!self.panel.isKeyWindow){ [self exitTraining]; [self flash:@"未获得焦点，请再点练习"]; }
}
- (void)exitTraining {
    if(!self.practicing) return;
    self.practicing=NO; [self clearFeedback];
    BOOL needsRelease=self.panel.isKeyWindow;
    if(needsRelease) [self.panel orderOut:nil];
    self.panel.training=NO; self.panel.becomesKeyOnlyIfNeeded=YES;
    if(needsRelease && !self.hiddenByUser) [self.panel orderFrontRegardless];
    [self buildButtons]; [self refreshMode];
}
- (void)flash:(NSString *)message {
    [self clearFeedback]; self.message=message;
    [self after:3.2 action:^{[self clearFeedback];}];
}
- (void)exercise:(NSEvent *)event {
    if(event.isARepeat || self.state==3) return;
    if(event.keyCode==kVK_Tab) {
        [self clearFeedback];
        NSInteger count=self.lessons.count;
        self.index=(self.index+(event.modifierFlags & NSEventModifierFlagShift ? count-1:1))%count;
        [self saveIndex]; return;
    }
    NSString *stroke=TKStroke(event.keyCode,event.modifierFlags,YES,self.step>0);
    NSArray *target=Parts([self current][@"keys"]);
    if([stroke isEqual:@"Esc"] && (self.step>0 || ![target.firstObject isEqual:@"Esc"])) {
        [self exitTraining]; return;
    }
    NSArray *got=stroke?Parts(stroke):@[];
    BOOL match=got.count>0 && self.step+(NSInteger)got.count<=(NSInteger)target.count;
    if(match) for (NSInteger i=0;i<(NSInteger)got.count;i++)
        if(![target[self.step+i] isEqual:got[i]]) {match=NO;break;}
    self.serial++; self.message=nil; self.state=0;
    if(match) {
        self.step+=got.count;
        if(self.step==(NSInteger)target.count) { [self activate:self.index source:3]; return; }
        self.message=[NSString stringWithFormat:@"接着按 %@",target[self.step]];
        [self after:4.0 action:^{[self clearFeedback];}];
    } else {
        self.state=4; self.step=0; self.hits++;
        self.message=[NSString stringWithFormat:@"再试一次 · %@",[self current][@"keys"]];
        [self after:1.5 action:^{[self clearFeedback];}];
    }
    self.needsDisplay=YES;
}
- (BOOL)performKeyEquivalent:(NSEvent *)event {
    if(self.practicing && event.type==NSEventTypeKeyDown && !(event.modifierFlags&NSEventModifierFlagCommand)) {
        [self exercise:event]; return YES;
    }
    return [super performKeyEquivalent:event];
}
- (void)keyDown:(NSEvent *)e {
    if(self.practicing && !(e.modifierFlags&NSEventModifierFlagCommand)) [self exercise:e];
    else [super keyDown:e];
}

- (void)add:(NSRect)frame name:(NSString *)name tip:(NSString *)tip tag:(NSInteger)tag run:(Action)block {
    TKButton *btn=[[TKButton alloc] initWithFrame:frame];
    btn.accessibilityLabel=name; btn.toolTip=tip; btn.execute=block;
    __weak Board *w=self;
    btn.hovered=^{w.hover=tag; w.needsDisplay=YES;};
    btn.left=^{if(w.hover==tag){w.hover=-1;w.needsDisplay=YES;}};
    [self addSubview:btn];
}
- (void)buildButtons {
    for(NSView *v in self.subviews.copy) [v removeFromSuperview];
    self.hover=-1;
    __weak Board *w=self;
    if(self.compact) {
        [self add:Box(8,7,32,34) name:@"展开" tip:@"展开全部快捷键" tag:80 run:^{[w toggleCompact];}];
        [self add:Box(MiniW-37,8,30,32) name:@"下一条" tip:@"换一条提示，双击中间展开" tag:81 run:^{
            [w nextHint]; [w scheduleRotation];
        }];
        return;
    }
    [self add:Box(168,9,62,31) name:@"切换 Shell" tip:@"点击切换 Bash / Zsh，按远端 Shell 选择" tag:20 run:^{[w setShell:!w.zsh];}];
    [self add:Box(236,9,31,31) name:@"设置" tip:@"显示方式、透明度和终端跟随" tag:21 run:^{[w popup:nil];}];
    [self add:Box(271,9,28,31) name:@"收起" tip:@"缩成一条提示，双击标题也可以收起" tag:22 run:^{[w toggleCompact];}];
    [self add:Box(303,9,30,31) name:@"隐藏" tip:@"暂时隐藏，从菜单栏重新打开" tag:23 run:^{[w hideNow];}];
    for(NSInteger i=0;i<4;i++) [self add:[self tabRect:i] name:Tabs()[i] tip:nil tag:30+i run:^{
        [w chooseTab:i index:0];
    }];
    for(NSInteger i=0;i<(NSInteger)self.lessons.count;i++) {
        NSDictionary *d=self.lessons[i];
        NSString *title=[NSString stringWithFormat:@"%@，%@",d[@"title"],d[@"keys"]];
        [self add:[self rowRect:i] name:title tip:d[@"hint"] tag:i run:^{[w activate:i source:1];}];
    }
    [self add:Box(13,self.detailY,W-26,87) name:@"重播演示" tip:@"仅在示例中演示，不会修改终端内容" tag:41 run:^{
        if(w.practicing){[w clearFeedback];[w animateSample];[w after:1.7 action:^{[w clearFeedback];}];}
        else [w activate:w.index source:1];
    }];
    [self add:Box(W-104,self.boardHeight-42,90,31) name:_practicing?@"结束练习":@"按键练习"
          tip:_practicing?@"退出练习后，点击终端即可继续输入":@"在示例中练习，Tab 换题，点结束退出" tag:42 run:^{
        if(w.practicing)[w exitTraining]; else [w startTraining];
    }];
    if(!self.practicing) [self add:Box(12,self.boardHeight-42,211,31) name:@"终端跟随"
          tip:@"点击可配置终端跟随。默认仅点选演示" tag:43 run:^{[w popup:nil];}];
}
- (void)rightMouseDown:(NSEvent *)event { [self popup:nil]; }
- (NSMenuItem *)menuItem:(NSMenu *)m title:(NSString *)title action:(SEL)sel checked:(BOOL)check {
    NSMenuItem *item=[[NSMenuItem alloc] initWithTitle:title action:sel keyEquivalent:@""];
    item.target=self; item.state=check?NSControlStateValueOn:NSControlStateValueOff;
    [m addItem:item]; return item;
}
- (void)changeOpacity:(NSMenuItem *)sender {
    self.intensity=sender.tag*.01; [Prefs() setDouble:self.intensity forKey:@"intensity"];
    self.glass.alphaValue=self.intensity*.50;
    self.needsDisplay=YES;
}
- (void)shellFromMenu:(NSMenuItem *)sender { [self setShell:sender.tag==1]; }
- (void)modeOnly {
    _terminalOnly=!_terminalOnly; [Prefs() setBool:_terminalOnly forKey:@"terminalOnly"];
    if(_terminalOnly) _hiddenByUser=NO;
    [self updateVisibility];
}
- (void)toggleFollow {
    if(self.following) {
        self.following=NO; [Prefs() setBool:NO forKey:@"follow"]; [self refreshMode]; return;
    }
    NSAlert *alert=[NSAlert new];
    alert.messageText=@"在终端按键时点亮快捷键？";
    alert.informativeText=@"仅在支持的终端位于前台且浮窗可见时，匹配快捷键。连续按方向键或退格会触发建议。macOS 需要“输入监控”权限。只在本机匹配键码，不保存输入，不读取终端内容。\n\n浮窗无法确认远端 Shell 是否执行。";
    [alert addButtonWithTitle:@"开启跟随"]; [alert addButtonWithTitle:@"取消"];
    [NSApp activateIgnoringOtherApps:YES];
    if([alert runModal]!=NSAlertFirstButtonReturn) return;
    self.following=YES; [Prefs() setBool:YES forKey:@"follow"];
    if(!CGPreflightListenEventAccess()) CGRequestListenEventAccess();
    [self refreshMode];
}
- (void)goToPermission {
    [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"]];
}
- (void)popup:(id)sender {
    if(self.practicing) [self exitTraining];
    NSMenu *m=[[NSMenu alloc] initWithTitle:@"终端快捷键"];
    NSString *show=self.panel.isVisible?@"隐藏浮窗":@"显示浮窗";
    if(_keyAvailable) show=[show stringByAppendingString:@"                         ⌃⌥J"];
    [self menuItem:m title:show action:@selector(toggleVisible) checked:NO];
    [self menuItem:m title:_compact?@"展开快捷键":@"收成一条提示" action:@selector(toggleCompact) checked:NO];
    [self menuItem:m title:@"小窗每 30 秒换一条" action:@selector(toggleRotation) checked:[Prefs() boolForKey:@"rotate"]];
    [self menuItem:m title:@"移到屏幕右上角" action:@selector(resetPosition) checked:NO];
    [m addItem:NSMenuItem.separatorItem];
    [self menuItem:m title:@"仅在终端置前时显示" action:@selector(modeOnly) checked:_terminalOnly];
    [self menuItem:m title:@"终端跟随" action:@selector(toggleFollow) checked:_following];
    if(_following && !CGPreflightListenEventAccess()) [self menuItem:m title:@"打开系统的输入监控设置…" action:@selector(goToPermission) checked:NO];
    NSMenu *shell=[NSMenu new];
    [self menuItem:shell title:@"Bash   ·   Emacs 键位" action:@selector(shellFromMenu:) checked:!_zsh].tag=0;
    [self menuItem:shell title:@"Zsh     ·   Emacs 键位" action:@selector(shellFromMenu:) checked:_zsh].tag=1;
    [self menuItem:m title:@"当前 Shell" action:nil checked:NO].submenu=shell;
    NSMenu *op=[NSMenu new];
    for(NSNumber *n in @[@65,@78,@90,@100]) {
        [self menuItem:op title:[NSString stringWithFormat:@"%@%%",n] action:@selector(changeOpacity:) checked:lround(_intensity*100)==n.integerValue].tag=n.integerValue;
    }
    [self menuItem:m title:@"背景不透明度" action:nil checked:NO].submenu=op;
    [m addItem:NSMenuItem.separatorItem];
    [self menuItem:m title:@"退出终端快捷键" action:@selector(quit) checked:NO];
    if(sender==self.statusItem.button) {
        NSStatusBarButton *button=self.statusItem.button;
        [m popUpMenuPositioningItem:nil atLocation:NSMakePoint(0,NSMinY(button.bounds)+button.bounds.size.height+3) inView:button];
    } else {
        NSPoint where=self.compact?NSMakePoint(15,43):NSMakePoint(175,39);
        [m popUpMenuPositioningItem:nil atLocation:where inView:self];
    }
}
- (void)quit { [NSApp terminate:nil]; }
- (void)drawMini {
    if(_state>0) Fill(self.bounds,16,Col(0x58F4CC,.08));
    Mark(Box(12,12,24,24));
    NSDictionary *item=self.current;
    CGFloat x=Caps(item[@"keys"],MiniW-39,24,_state!=0,0,YES);
    NSString *name=_state==5?[@"试试 · " stringByAppendingString:item[@"title"]]:item[@"title"];
    Left(name,Box(45,0,x-50,MiniH),Font(12.5,NSFontWeightMedium),_state?Mint():Ink());
    Icon(@"chevron.right",Box(MiniW-35,8,26,32),12,_hover==81?Mint():Soft());
}
- (void)drawDemo {
    CGFloat y=self.detailY;
    NSRect card=Box(13,y,W-26,88);
    Fill(card,12,Col(0x030910,.52));
    Border(card,12,_hover==41?Col(0x76F4CE,.30):Col(0xFFFFFF,.095));
    NSDictionary *d=self.current;
    BOOL error=_state==4;
    NSColor *accent=error?Col(0xFFC281,1):Mint();
    NSString *status=_practicing?@"请按高亮的快捷键":@"效果预览";
    if(_state==1)status=@"操作演示";
    if(_state==2)status=@"已识别按键";
    if(_state==3)status=@"按对了";
    if(_state==5)status=@"可以试试";
    if(_message.length)status=_message;
    NSString *tag=(!_message.length && (!_practicing||_state==3)) ? [NSString stringWithFormat:@"%@  ·  %@",status,d[@"title"]]:status;
    Fill(Box(26,y+15,6,6),3,accent);
    Left(tag,Box(39,y+6,W-95,23),Font(11.5,NSFontWeightSemibold),accent);
    Icon(@"arrow.clockwise",Box(W-48,y+6,26,23),11,_hover==41?Mint():Soft());
    NSString *a=d[@"before"],*b=d[@"after"];
    NSString *sa=[a stringByReplacingOccurrencesOfString:@"|" withString:@""];
    NSString *sb=[b stringByReplacingOccurrencesOfString:@"|" withString:@""];
    BOOL same=[sa isEqualToString:sb];
    CGFloat p=_phase;
    CGFloat ca=[a rangeOfString:@"|"].location,cb=[b rangeOfString:@"|"].location;
    CGFloat pos=same ? ca+(cb-ca)*p : p<.5?ca:cb;
    NSString *shown=p<.5?sa:sb;
    NSFont *f=Mono(14,NSFontWeightMedium);
    CGFloat ch=Measure(@"M",f);
    CGFloat sx=27;
    if(self.tab!=3){
        Left(@"❯",Box(sx,y+29,17,28),Font(12,NSFontWeightBold),Mint());sx+=19;
    }
    if (same && fabs(ca-cb)>.1 && p<1 && p>0) {
        Fill(Box(sx+MIN(ca,pos)*ch,y+33,MAX(1,fabs(pos-ca)*ch),19),3,Col(0x6CF3C7,.15*(1-p)));
    }
    NSColor *fg=[Ink() colorWithAlphaComponent:same?1:.5+fabs(p-.5)];
    Left(shown,Box(sx,y+27,W-sx-18,30),f,fg);
    CGFloat x=sx+pos*ch;
    if(self.tab==3) {
        Fill(Box(x,y+33,ch,19),2,Col(0x76F4CE,.36));
        Fill(Box(x,y+50,ch,1.5),.5,Mint());
    } else {
        Fill(Box(round(x)-1,y+33,2.2,19),1,accent);
    }
    NSString *hint=d[@"hint"];
    if(_practicing && _state!=3 && !_message.length)hint=@"Tab 换题，点「结束练习」退出";
    Left(hint,Box(26,y+57,W-52,23),Font(11.5,NSFontWeightRegular),Soft());
}
- (void)drawRect:(NSRect)dirty {
    CGFloat radius=self.compact?16:20;
    NSRect r=self.bounds;
    [NSGraphicsContext saveGraphicsState]; [Rounded(r,radius) addClip];
    Fill(r,radius,Col(0x111925,self.intensity));
    NSGradient *wash=[[NSGradient alloc] initWithStartingColor:Col(0x487889,.185) endingColor:Col(0x334659,0)];
    [wash drawFromPoint:NSMakePoint(0,0) toPoint:NSMakePoint(154,154) options:NSGradientDrawsAfterEndingLocation];
    Border(r,radius,Col(0xD0E7F9,.195));
    if(self.compact){[self drawMini];[NSGraphicsContext restoreGraphicsState];return;}
    Mark(Box(16,13,24,24));
    Left(@"终端快捷键",Box(49,8,116,34),Font(15.5,NSFontWeightSemibold),Ink());
    Fill(Box(170,13,58,24),7,Col(0xFFFFFF,_hover==20?.15:.075));
    Center(_zsh?@"Zsh ⇄":@"Bash ⇄",Box(170,13,58,24),Font(11.5,NSFontWeightMedium),Col(0xDAE7F5,1));
    for (NSInteger i=0;i<3;i++) {
        NSRect box=Box(238+33*i,11,28,28);
        if(_hover==21+i) Fill(box,7,Col(0xffffff,.115));
        Icon(@[@"slider.horizontal.3",@"chevron.up",@"xmark"][i],box,i==0?13:11,_hover==21+i?Ink():Soft());
    }
    Fill(Box(13,48,W-26,33),10,Col(0x00050E,.34));
    for(NSInteger i=0;i<4;i++){
        NSRect q=[self tabRect:i];BOOL selected=i==_tab;
        if(selected||_hover==30+i) Fill(q,8,Col(selected?0x344554:0xffffff,selected?.92:.07));
        Center(Tabs()[i],q,Font(12.5,selected?NSFontWeightSemibold:NSFontWeightMedium),selected?Mint():Soft());
    }
    for(NSInteger i=0;i<(NSInteger)self.lessons.count;i++) {
        NSDictionary *d=self.lessons[i];
        BOOL sel=i==_index;
        NSRect q=[self rowRect:i];
        if(sel||_hover==i) {
            Fill(q,8,sel?Col(_state==4?0xFFC281:0x76F4CE,_state?.145:.082):Col(0xFFFFFF,.055));
            if(sel)Fill(Box(14,NSMidY(q)-7,2.5,14),1.25,_state==4?Col(0xFFC281,1):Mint());
        }
        CGFloat left=Caps(d[@"keys"],W-22,NSMidY(q),sel&&(!_practicing||_state==3),sel?_step:0,NO);
        Left(d[@"title"],Box(25,q.origin.y,left-31,q.size.height),Font(13,sel?NSFontWeightSemibold:NSFontWeightRegular),sel?Mint():Ink());
    }
    [self drawDemo];
    CGFloat fy=[self boardHeight]-42;
    NSString *note=@"点选一行查看演示";
    NSColor *footer=Soft();
    if(_following) {
        if(_follower.active) {note=@"跟随中 · 仅显示按键";footer=Mint();}
        else if(!CGPreflightListenEventAccess()) {note=@"跟随待授权 · 打开设置";footer=Col(0xFFCB8C,1);}
        else if(TKTerminalFront()) {note=@"跟随暂停 · 请重新打开应用";footer=Col(0xFFCB8C,1);}
        else note=@"等待切换到终端";
    }
    if(_practicing) { note=[NSString stringWithFormat:@"练习中   %ld / %ld 次正确",(long)_correct,(long)_hits];footer=Mint();}
    Icon(_practicing?@"scope":_following?@"waveform":@"hand.tap",Box(13,fy,24,31),12,footer);
    Left(note,Box(39,fy,199,31),Font(11.5,NSFontWeightMedium),footer);
    NSRect action=Box(W-104,fy,90,31);
    Fill(action,9,Col(0x76F4CE,_hover==42?1:.93));
    Center(_practicing?@"结束练习":@"按键练习",action,Font(12.5,NSFontWeightSemibold),Col(0x0D2A26,1));
    [NSGraphicsContext restoreGraphicsState];
}
@end

@interface TerminalApplication : NSObject <NSApplicationDelegate>
@property (nonatomic) KeyPanel *panel;
@property (nonatomic) Board *board;
@property (nonatomic) NSStatusItem *item;
@property (nonatomic) EventHotKeyRef hotKey;
@property (nonatomic) EventHandlerRef hotKeyHandler;
@end
static OSStatus HotKeyPressed(EventHandlerCallRef handler, EventRef event, void *context) {
    EventHotKeyID hid;
    if (GetEventParameter(event,kEventParamDirectObject,typeEventHotKeyID,NULL,sizeof(hid),NULL,&hid)!=noErr || hid.id!=1 || hid.signature!='TKys') return eventNotHandledErr;
    [(__bridge Board *)context toggleVisible];
    return noErr;
}
@implementation TerminalApplication
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    NSRect frame=Box(0,0,W,474);
    self.panel=[[KeyPanel alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
    self.panel.title=@"终端快捷键";
    self.panel.floatingPanel=YES; self.panel.level=NSFloatingWindowLevel;
    self.panel.becomesKeyOnlyIfNeeded=YES; self.panel.hidesOnDeactivate=NO;
    self.panel.releasedWhenClosed=NO; self.panel.opaque=NO; self.panel.backgroundColor=NSColor.clearColor;
    self.panel.hasShadow=YES; self.panel.acceptsMouseMovedEvents=YES;
    self.panel.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary|NSWindowCollectionBehaviorIgnoresCycle;
    self.panel.animationBehavior=NSWindowAnimationBehaviorNone;
    self.panel.appearance=[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    NSVisualEffectView *glass=[[NSVisualEffectView alloc] initWithFrame:frame];
    glass.material=NSVisualEffectMaterialHUDWindow; glass.state=NSVisualEffectStateActive;
    glass.blendingMode=NSVisualEffectBlendingModeBehindWindow;
    glass.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
    NSView *container=[[NSView alloc] initWithFrame:frame]; container.wantsLayer=YES;
    container.layer.masksToBounds=YES; container.layer.cornerCurve=kCACornerCurveContinuous;
    self.panel.contentView=container;
    [container addSubview:glass];
    self.board=[[Board alloc] initWithFrame:frame];
    self.board.panel=self.panel; self.board.autoresizingMask=NSViewWidthSizable|NSViewHeightSizable;
    [container addSubview:self.board];
    self.board.glass=glass; glass.alphaValue=self.board.intensity*.50;
    self.item=[NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    NSImage *im=[NSImage imageWithSystemSymbolName:@"terminal" accessibilityDescription:@"终端快捷键"];
    im.template=YES; self.item.button.image=im;
    self.item.button.toolTip=@"终端快捷键 · 点击显隐，右键设置";
    self.item.button.target=self; self.item.button.action=@selector(statusClick:);
    [self.item.button sendActionOn:NSEventMaskLeftMouseUp|NSEventMaskRightMouseUp];
    self.board.statusItem=self.item;
    EventTypeSpec type={kEventClassKeyboard,kEventHotKeyPressed};
    EventHotKeyID hid={'TKys',1};
    if (InstallApplicationEventHandler(HotKeyPressed,1,&type,(__bridge void *)self.board,&_hotKeyHandler)==noErr) {
        self.board.keyAvailable=RegisterEventHotKey(kVK_ANSI_J,controlKey|optionKey,hid,GetApplicationEventTarget(),0,&_hotKey)==noErr;
    }
    NSNotificationCenter *workspace=NSWorkspace.sharedWorkspace.notificationCenter;
    [workspace addObserver:self selector:@selector(front:) name:NSWorkspaceDidActivateApplicationNotification object:nil];
    [workspace addObserver:self selector:@selector(front:) name:NSWorkspaceDidWakeNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(displayChanged:) name:NSApplicationDidChangeScreenParametersNotification object:nil];
    [self.board restore]; self.panel.delegate=self.board;
    [self.board updateVisibility];
}
- (void)statusClick:(id)sender {
    if(NSApp.currentEvent.type==NSEventTypeRightMouseUp || NSApp.currentEvent.modifierFlags & NSEventModifierFlagControl) [self.board popup:sender];
    else [self.board toggleVisible];
}
- (void)front:(NSNotification *)note { [self.board.follower stop]; [self.board updateVisibility]; }
- (void)displayChanged:(NSNotification *)note { [self.board restore]; }
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)flag {
    [self.board showNow]; return YES;
}
- (void)applicationWillTerminate:(NSNotification *)notification {
    if(self.hotKey) UnregisterEventHotKey(self.hotKey);
    if(self.hotKeyHandler) RemoveEventHandler(self.hotKeyHandler);
    [self.board.follower stop];
    [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}
@end

#ifndef TK_ARTWORK
int main(int argc, const char *argv[]){
    @autoreleasepool {
        NSApplication *app=NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) TerminalApplication *delegate=[TerminalApplication new];
        app.delegate=delegate;
        [app run];
        (void)delegate;
    }
    return 0;
}
#endif
