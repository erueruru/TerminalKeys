#import <Cocoa/Cocoa.h>
#include <stdio.h>

// Draw in a 1024-point, bottom-left coordinate system at each destination size.
static CGPathRef KeyShape(CGRect r, CGFloat radius) {
    const CGFloat l = CGRectGetMinX(r), b = CGRectGetMinY(r);
    const CGFloat h = CGRectGetMaxY(r), w = CGRectGetMaxX(r);
    const CGFloat d = radius, q = 0.29 * radius;
    CGMutablePathRef path = CGPathCreateMutable();
    CGPathMoveToPoint(path, NULL, l + d, b);
    CGPathAddLineToPoint(path, NULL, w - d, b);
    CGPathAddCurveToPoint(path, NULL, w - q, b, w, b + q, w, b + d);
    CGPathAddLineToPoint(path, NULL, w, h - d);
    CGPathAddCurveToPoint(path, NULL, w, h - q, w - q, h, w - d, h);
    CGPathAddLineToPoint(path, NULL, l + d, h);
    CGPathAddCurveToPoint(path, NULL, l + q, h, l, h - q, l, h - d);
    CGPathAddLineToPoint(path, NULL, l, b + d);
    CGPathAddCurveToPoint(path, NULL, l, b + q, l + q, b, l + d, b);
    CGPathCloseSubpath(path);
    return path;
}

static void Gradient(CGContextRef ctx, CGColorSpaceRef rgb, CGPathRef path,
                     CGPoint start, CGPoint end, const CGFloat *colors) {
    CGContextSaveGState(ctx);
    CGContextAddPath(ctx, path);
    CGContextClip(ctx);
    CGGradientRef fill = CGGradientCreateWithColorComponents(rgb, colors, NULL, 2);
    CGContextDrawLinearGradient(ctx, fill, start, end,
        kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
    CGGradientRelease(fill);
    CGContextRestoreGState(ctx);
}

static NSData *RenderPNG(size_t pixels) {
    CGColorSpaceRef rgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef ctx = CGBitmapContextCreate(NULL, pixels, pixels, 8, pixels * 4,
                                             rgb, kCGImageAlphaPremultipliedLast);
    if (!ctx) { CGColorSpaceRelease(rgb); return nil; }
    CGFloat scale = (CGFloat)pixels / 1024;
    CGContextScaleCTM(ctx, scale, scale);
    CGContextClearRect(ctx, CGRectMake(0, 0, 1024, 1024));

    CGPathRef base = KeyShape(CGRectMake(96, 96, 832, 832), 242);
    CGPathRef face = KeyShape(CGRectMake(112, 154, 800, 758), 224);
    CGColorRef shade = CGColorCreate(rgb, (CGFloat[]){0.01, 0.035, 0.09, 0.38});
    CGContextSaveGState(ctx);
    CGContextSetShadowWithColor(ctx, CGSizeMake(0, -13 * scale), 23 * scale, shade);
    CGContextAddPath(ctx, base);
    CGContextSetRGBFillColor(ctx, 0.036, 0.065, 0.11, 1);
    CGContextFillPath(ctx);
    CGContextRestoreGState(ctx);
    Gradient(ctx, rgb, base, CGPointMake(512, 928), CGPointMake(512, 99),
             (CGFloat[]){0.28, 0.37, 0.48, 1, 0.036, 0.063, 0.114, 1});
    Gradient(ctx, rgb, face, CGPointMake(275, 905), CGPointMake(720, 152),
             (CGFloat[]){0.145, 0.224, 0.324, 1, 0.035, 0.077, 0.145, 1});
    if (pixels >= 64) {
        CGPathRef rim = CGPathCreateCopyByStrokingPath(face, NULL, 5,
            kCGLineCapRound, kCGLineJoinRound, 2);
        Gradient(ctx, rgb, rim, CGPointMake(512, 916), CGPointMake(512, 145),
                 (CGFloat[]){0.83, 0.945, 1, 0.42, 0.48, 0.7, 0.93, 0.10});
        CGPathRelease(rim);
    }

    // Keep the short horizontal cursor distinct from the chevron at Dock sizes.
    CGMutablePathRef mark = CGPathCreateMutable();
    CGPathMoveToPoint(mark, NULL, 298, 690);
    CGPathAddLineToPoint(mark, NULL, 469, 533);
    CGPathAddLineToPoint(mark, NULL, 298, 376);
    CGPathMoveToPoint(mark, NULL, 569, 377);
    CGPathAddLineToPoint(mark, NULL, 734, 377);
    CGPathRef glyph = CGPathCreateCopyByStrokingPath(mark, NULL,
        pixels <= 32 ? 95 : 82, kCGLineCapRound, kCGLineJoinRound, 2);
    if (pixels >= 64) {
        CGContextSaveGState(ctx);
        CGContextSetShadowWithColor(ctx, CGSizeMake(0, -8 * scale), 10 * scale, shade);
        CGContextAddPath(ctx, glyph);
        CGContextSetRGBFillColor(ctx, 0.11, 0.54, 0.53, 1);
        CGContextFillPath(ctx);
        CGContextRestoreGState(ctx);
    }
    Gradient(ctx, rgb, glyph, CGPointMake(387, 738), CGPointMake(560, 323),
             (CGFloat[]){0.69, 1.0, 0.88, 1, 0.23, 0.895, 0.765, 1});
    CGColorRelease(shade);
    CGPathRelease(glyph);
    CGPathRelease(mark);
    CGPathRelease(face);
    CGPathRelease(base);
    CGImageRef image = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    CGColorSpaceRelease(rgb);
    if (!image) return nil;
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithCGImage:image];
    CGImageRelease(image);
    return [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
}

static void AppendUInt32(NSMutableData *bytes, uint32_t value) {
    uint32_t be = CFSwapInt32HostToBig(value);
    [bytes appendBytes:&be length:sizeof(be)];
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 2) { fprintf(stderr, "Usage: MakeIcon OUTPUT.icns\n"); return 2; }
        const struct { char tag[5]; size_t pixels; } chunks[] = {
            {"icp4",16}, {"icp5",32}, {"icp6",64}, {"ic07",128},
            {"ic08",256}, {"ic09",512}, {"ic10",1024},
            {"ic11",32}, {"ic12",64}, {"ic13",256}, {"ic14",512}
        };
        NSMutableData *contents = [NSMutableData data];
        NSMutableDictionary<NSNumber *, NSData *> *pngs = [NSMutableDictionary dictionary];
        for (size_t i = 0; i < sizeof(chunks) / sizeof(chunks[0]); i++) {
            NSNumber *key = @(chunks[i].pixels);
            NSData *png = pngs[key] ?: RenderPNG(chunks[i].pixels);
            if (!png.length) { fprintf(stderr, "Could not render %zu px\n", chunks[i].pixels); return 1; }
            pngs[key] = png;
            [contents appendBytes:chunks[i].tag length:4];
            AppendUInt32(contents, (uint32_t)png.length + 8);
            [contents appendData:png];
        }
        NSMutableData *icon = [NSMutableData dataWithBytes:"icns" length:4];
        AppendUInt32(icon, (uint32_t)contents.length + 8);
        [icon appendData:contents];
        NSError *error = nil;
        if (![icon writeToFile:[NSString stringWithUTF8String:argv[1]]
                       options:NSDataWritingAtomic error:&error]) {
            fprintf(stderr, "%s\n", error.localizedDescription.UTF8String);
            return 1;
        }
        return 0;
    }
}
