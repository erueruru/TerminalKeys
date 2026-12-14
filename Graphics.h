#pragma once
#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>

static NSColor *Col(unsigned rgb, CGFloat a) {
    return [NSColor colorWithSRGBRed:((rgb>>16)&255)/255. green:((rgb>>8)&255)/255. blue:(rgb&255)/255. alpha:a];
}
static NSColor *Mint(void) { return Col(0x76F4CE,1); }
static NSColor *Ink(void) { return Col(0xF3F7FC,1); }
static NSColor *Soft(void) { return Col(0xAEBECF,1); }
static NSFont *Font(CGFloat n, NSFontWeight w){return [NSFont systemFontOfSize:n weight:w];}
static NSFont *Mono(CGFloat n, NSFontWeight w){return [NSFont monospacedSystemFontOfSize:n weight:w];}
static NSBezierPath *Rounded(NSRect r, CGFloat radius) {
    return [NSBezierPath bezierPathWithRoundedRect:r xRadius:radius yRadius:radius];
}
static void Fill(NSRect r, CGFloat radius, NSColor *color) {
    [color setFill]; [Rounded(r,radius) fill];
}
static void Border(NSRect r,CGFloat radius,NSColor *color) {
    [color setStroke]; NSBezierPath *p=Rounded(NSInsetRect(r,.5,.5),radius); p.lineWidth=1; [p stroke];
}
static CGFloat Measure(NSString *s, NSFont *font) {
    return [s sizeWithAttributes:@{NSFontAttributeName:font}].width;
}
static void Label(NSString *s,NSRect rect,NSFont *font,NSColor *color,NSTextAlignment a) {
    if (!s.length || rect.size.width<=0) return;
    NSMutableParagraphStyle *style=[NSMutableParagraphStyle new];
    style.alignment=a; style.lineBreakMode=NSLineBreakByTruncatingTail;
    NSDictionary *attrs=@{NSFontAttributeName:font,NSForegroundColorAttributeName:color,NSParagraphStyleAttributeName:style};
    CGFloat h=ceil([s sizeWithAttributes:attrs].height);
    rect.origin.y+=floor((rect.size.height-h)/2);
    rect.size.height=h+1;
    [s drawInRect:rect withAttributes:attrs];
}
static void Center(NSString *s, NSRect r, NSFont *font, NSColor *c){Label(s,r,font,c,NSTextAlignmentCenter);}
static void Left(NSString *s,NSRect r,NSFont *font,NSColor *c){Label(s,r,font,c,NSTextAlignmentLeft);}
static void Icon(NSString *name, NSRect r, CGFloat n, NSColor *color) {
    NSImage *glyph=[NSImage imageWithSystemSymbolName:name accessibilityDescription:nil];
    if(!glyph) return;
    NSImageSymbolConfiguration *cfg=[NSImageSymbolConfiguration configurationWithPointSize:n weight:NSFontWeightMedium];
    cfg=[cfg configurationByApplyingConfiguration:[NSImageSymbolConfiguration configurationWithPaletteColors:@[color]]];
    NSImage *im=[glyph imageWithSymbolConfiguration:cfg];
    NSSize sz=im.size;
    [im drawInRect:NSMakeRect(round(NSMidX(r)-sz.width*.5),round(NSMidY(r)-sz.height*.5),sz.width,sz.height) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
}
static NSArray *Tabs(void) { return @[@"光标",@"编辑",@"历史",@"文件"]; }
static NSArray *Parts(NSString *keys) { return [keys componentsSeparatedByString:@" "]; }
static CGFloat Caps(NSString *keys, CGFloat right, CGFloat mid, BOOL hit, NSInteger complete, BOOL small) {
    CGFloat x=right;
    NSArray *seq=Parts(keys);
    NSFont *font=Mono(small?10.3:11.4,NSFontWeightSemibold);
    for (NSInteger i=(NSInteger)seq.count-1;i>=0;i--) {
        BOOL lit=hit || i<complete;
        NSArray *single=[seq[i] componentsSeparatedByString:@"+"];
        for(NSInteger j=(NSInteger)single.count-1;j>=0;j--) {
            NSString *cap=single[j];
            CGFloat width=MAX(small?18:21,ceil(Measure(cap,font))+(small?8:11));
            NSRect box=NSMakeRect(x-width,mid-(small?9.5:10.5),width,small?19:21);
            Fill(NSOffsetRect(box,0,1.2),5,Col(0x000000,.34));
            Fill(box,5,lit?Col(0x99F6D9,.15):Col(0xFFFFFF,.085));
            Border(box,5,lit?Col(0x86F5D1,.36):Col(0xFFFFFF,.115));
            Center(cap,box,font,lit?Mint():Col(0xE3ECF6,1));
            x-=width;
            if(j>0) { x-=small?3:4; }
        }
        if (i>0) { x-=small?13:16; Center(@"›",NSMakeRect(x,mid-10,small?13:16,19),Font(14,NSFontWeightMedium),Soft()); }
    }
    return x;
}
static void Mark(NSRect r) {
    Fill(r,7,Col(0x76F4CE,.12));
    Border(r,7,Col(0x76F4CE,.20));
    NSBezierPath *p=[NSBezierPath bezierPath];
    [p moveToPoint:NSMakePoint(r.origin.x+6,r.origin.y+7)];
    [p lineToPoint:NSMakePoint(r.origin.x+11,r.origin.y+12)];
    [p lineToPoint:NSMakePoint(r.origin.x+6,r.origin.y+17)];
    [p moveToPoint:NSMakePoint(r.origin.x+13,r.origin.y+17)];
    [p lineToPoint:NSMakePoint(r.origin.x+18,r.origin.y+17)];
    p.lineWidth=2; p.lineCapStyle=NSLineCapStyleRound; p.lineJoinStyle=NSLineJoinStyleRound;
    [Mint() setStroke]; [p stroke];
}

typedef void (^Action)(void);
@interface TKButton : NSButton
@property (nonatomic,copy) Action execute;
@property (nonatomic,copy) Action hovered;
@property (nonatomic,copy) Action left;
@end
@implementation TKButton {
    NSTrackingArea *_area;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if((self=[super initWithFrame:frame])) {
        self.bordered=NO; self.title=@""; self.focusRingType=NSFocusRingTypeNone;
        self.target=self; self.action=@selector(performClickAction:);
        [self setButtonType:NSButtonTypeMomentaryChange];
    } return self;
}
- (void)performClickAction:(id)sender { if(self.execute) self.execute(); }
- (void)drawRect:(NSRect)r {}
- (BOOL)isOpaque { return NO; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (BOOL)needsPanelToBecomeKey {return NO;}
- (BOOL)acceptsFirstResponder {return NO;}
- (BOOL)mouseDownCanMoveWindow {return NO;}
- (void)updateTrackingAreas{
    [super updateTrackingAreas];
    if(_area) [self removeTrackingArea:_area];
    _area=[[NSTrackingArea alloc] initWithRect:self.bounds options:NSTrackingMouseEnteredAndExited|NSTrackingActiveAlways|NSTrackingInVisibleRect owner:self userInfo:nil];
    [self addTrackingArea:_area];
}
- (void)resetCursorRects { [self addCursorRect:self.bounds cursor:NSCursor.pointingHandCursor]; }
- (void)mouseEntered:(NSEvent *)event{if(self.hovered)self.hovered();}
- (void)mouseExited:(NSEvent *)event{if(self.left)self.left();}
@end
