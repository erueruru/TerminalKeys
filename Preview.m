// The static quick-start image shares all drawing code with the app.
#define TK_ARTWORK 1
#import "main.m"
static void drawBoard(Board *board,CGFloat left,CGFloat top,BOOL mini) {
    board.compact=mini;
    NSRect rect=Box(0,0,board.boardWidth,board.boardHeight);
    board.frame=rect;
    [NSGraphicsContext saveGraphicsState];
    NSAffineTransform *offset=[NSAffineTransform transform];
    [offset translateXBy:left yBy:top]; [offset concat];
    [NSGraphicsContext saveGraphicsState];
    NSShadow *sh=[NSShadow new];sh.shadowOffset=NSMakeSize(0,-7);sh.shadowBlurRadius=19;
    sh.shadowColor=Col(0x000A12,.40); [sh set]; Fill(NSInsetRect(rect,2,2),mini?16:20,Col(0x162538,.20));
    [NSGraphicsContext restoreGraphicsState];
    [board drawRect:rect];
    [NSGraphicsContext restoreGraphicsState];
}
int main(int argc,const char **argv) {
    @autoreleasepool {
        if(argc!=2)return 1;
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
        [NSApp setAppearance:[NSAppearance appearanceNamed:NSAppearanceNameDarkAqua]];
        const int width=408,height=608,scale=2;
        NSBitmapImageRep *img=[[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:width*scale pixelsHigh:height*scale bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
        NSGraphicsContext *base=[NSGraphicsContext graphicsContextWithBitmapImageRep:img];
        CGContextRef ctx=base.CGContext;
        CGContextScaleCTM(ctx,scale,scale);
        CGContextTranslateCTM(ctx,0,height); CGContextScaleCTM(ctx,1,-1);
        [NSGraphicsContext saveGraphicsState];
        NSGraphicsContext.currentContext=[NSGraphicsContext graphicsContextWithCGContext:ctx flipped:YES];
        NSGradient *gradient=[[NSGradient alloc] initWithColors:@[Col(0x568F97,1),Col(0x31455F,1),Col(0x595877,1)]];
        [gradient drawFromPoint:NSMakePoint(-5,0) toPoint:NSMakePoint(380,height) options:NSGradientDrawsAfterEndingLocation|NSGradientDrawsBeforeStartingLocation];
        NSGradient *light=[[NSGradient alloc] initWithStartingColor:Col(0x9FFFD8,.52) endingColor:Col(0x9FFFD8,0)];
        [light drawFromCenter:NSMakePoint(340,64) radius:0 toCenter:NSMakePoint(340,64) radius:330 options:0];
        NSGradient *shade=[[NSGradient alloc] initWithStartingColor:Col(0x2BACC1,.45) endingColor:Col(0x2BACC1,0)];
        [shade drawFromCenter:NSMakePoint(80,580) radius:0 toCenter:NSMakePoint(80,580) radius:280 options:0];
        Board *board=[[Board alloc] initWithFrame:Box(0,0,W,474)];
        board.zsh=NO; board.tab=0; board.lessons=TKLessons(NO,0);
        board.index=4; board.following=NO; board.intensity=.90;
        drawBoard(board,31,27,NO);
        board.index=1;
        drawBoard(board,(width-MiniW)/2,531,YES);
        [NSGraphicsContext restoreGraphicsState];
        NSData *png=[img representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        return [png writeToFile:[NSString stringWithUTF8String:argv[1]] atomically:YES]?0:2;
    }
}
