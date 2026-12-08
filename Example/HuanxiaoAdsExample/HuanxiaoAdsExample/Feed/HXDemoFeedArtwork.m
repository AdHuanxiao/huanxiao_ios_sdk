#import "HXDemoFeedArtwork.h"

@implementation HXDemoFeedArtwork

/// 防止无效尺寸造成空画布或过大的内存分配。
+ (CGFloat)validSize:(CGFloat)size {
    return isfinite(size) && size > 0 ? MIN(size, 512) : 24;
}

/// 图标统一使用 24pt 设计坐标，缩放后保持线条比例。
+ (UIImage *)iconNamed:(NSString *)name size:(CGFloat)size color:(UIColor *)color {
    CGFloat edge = [self validSize:size];
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(edge, edge)];
    // 每个图标由路径绘制，不依赖系统图标字体。
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        CGContextScaleCTM(context.CGContext, edge / 24, edge / 24);
        UIColor *ink = color ?: UIColor.blackColor;
        [ink setStroke];
        [ink setFill];
        if ([self drawSocialIcon:name]) return;
        if ([self drawUtilityIcon:name]) return;
        [self drawNavigationIcon:name];
    }];
}

/// 共用圆角线条，避免不同图标粗细不一。
+ (UIBezierPath *)strokePath {
    UIBezierPath *path = [UIBezierPath bezierPath];
    path.lineWidth = 1.8;
    path.lineCapStyle = kCGLineCapRound;
    path.lineJoinStyle = kCGLineJoinRound;
    return path;
}

/// 由点列生成连续折线。
+ (void)addPoints:(NSArray<NSValue *> *)points toPath:(UIBezierPath *)path {
    if (!points.count) return;
    [path moveToPoint:points.firstObject.CGPointValue];
    for (NSUInteger index = 1; index < points.count; index++) [path addLineToPoint:points[index].CGPointValue];
}

/// 喜欢、收藏和分享使用独立路径，选中态填实。
+ (BOOL)drawSocialIcon:(NSString *)name {
    UIBezierPath *path = self.strokePath;
    if ([name hasPrefix:@"heart"]) {
        [path moveToPoint:CGPointMake(12, 20)];
        [path addCurveToPoint:CGPointMake(3, 9) controlPoint1:CGPointMake(8, 17) controlPoint2:CGPointMake(3, 13.6)];
        [path addCurveToPoint:CGPointMake(12, 6) controlPoint1:CGPointMake(3, 3.2) controlPoint2:CGPointMake(9.2, 2.2)];
        [path addCurveToPoint:CGPointMake(21, 9) controlPoint1:CGPointMake(14.8, 2.2) controlPoint2:CGPointMake(21, 3.2)];
        [path addCurveToPoint:CGPointMake(12, 20) controlPoint1:CGPointMake(21, 13.6) controlPoint2:CGPointMake(16, 17)];
        [path closePath];
    } else if ([name hasPrefix:@"bookmark"]) {
        [path moveToPoint:CGPointMake(6, 3)];
        [path addLineToPoint:CGPointMake(18, 3)];
        [path addLineToPoint:CGPointMake(18, 21)];
        [path addLineToPoint:CGPointMake(12, 17)];
        [path addLineToPoint:CGPointMake(6, 21)];
        [path closePath];
    } else if ([name isEqualToString:@"share"]) {
        [self addPoints:@[[NSValue valueWithCGPoint:CGPointMake(8, 7)], [NSValue valueWithCGPoint:CGPointMake(12, 3)], [NSValue valueWithCGPoint:CGPointMake(16, 7)]] toPath:path];
        [path moveToPoint:CGPointMake(12, 3)]; [path addLineToPoint:CGPointMake(12, 15)];
        [self addPoints:@[[NSValue valueWithCGPoint:CGPointMake(5, 11)], [NSValue valueWithCGPoint:CGPointMake(5, 21)], [NSValue valueWithCGPoint:CGPointMake(19, 21)], [NSValue valueWithCGPoint:CGPointMake(19, 11)]] toPath:path];
    } else return NO;
    [name hasSuffix:@".fill"] ? [path fill] : [path stroke];
    return YES;
}

/// 搜索、筛选、更多和勾选的工具图标。
+ (BOOL)drawUtilityIcon:(NSString *)name {
    UIBezierPath *path = self.strokePath;
    if ([name isEqualToString:@"search"]) {
        [path appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(3, 3, 13.5, 13.5)]];
        [path moveToPoint:CGPointMake(15.2, 15.2)]; [path addLineToPoint:CGPointMake(21, 21)];
    } else if ([name isEqualToString:@"filter"]) {
        for (NSUInteger index = 0; index < 3; index++) {
            CGFloat y = 5 + index * 7, x = index == 1 ? 15 : 8;
            [path moveToPoint:CGPointMake(3, y)]; [path addLineToPoint:CGPointMake(x - 2, y)];
            [path moveToPoint:CGPointMake(x + 2, y)]; [path addLineToPoint:CGPointMake(21, y)];
            [path appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(x - 2, y - 2, 4, 4)]];
        }
    } else if ([name isEqualToString:@"more"]) {
        for (NSUInteger index = 0; index < 3; index++) [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(4 + index * 6.5, 10.5, 3, 3)] fill];
        return YES;
    } else if ([name isEqualToString:@"check"]) {
        [self addPoints:@[[NSValue valueWithCGPoint:CGPointMake(4, 12)], [NSValue valueWithCGPoint:CGPointMake(9.5, 17.5)], [NSValue valueWithCGPoint:CGPointMake(20, 6)]] toPath:path];
    } else if ([name isEqualToString:@"close"] || [name isEqualToString:@"xmark"]) {
        [path moveToPoint:CGPointMake(6, 6)]; [path addLineToPoint:CGPointMake(18, 18)];
        [path moveToPoint:CGPointMake(18, 6)]; [path addLineToPoint:CGPointMake(6, 18)];
    } else if ([name isEqualToString:@"plus"]) {
        [path moveToPoint:CGPointMake(12, 4)]; [path addLineToPoint:CGPointMake(12, 20)];
        [path moveToPoint:CGPointMake(4, 12)]; [path addLineToPoint:CGPointMake(20, 12)];
    } else return NO;
    [path stroke];
    return YES;
}

/// 页面导航和两种内容布局的图标。
+ (void)drawNavigationIcon:(NSString *)name {
    UIBezierPath *path = self.strokePath;
    if ([name isEqualToString:@"home"]) {
        [self addPoints:@[[NSValue valueWithCGPoint:CGPointMake(3, 11)], [NSValue valueWithCGPoint:CGPointMake(12, 3)], [NSValue valueWithCGPoint:CGPointMake(21, 11)]] toPath:path];
        [self addPoints:@[[NSValue valueWithCGPoint:CGPointMake(5, 10)], [NSValue valueWithCGPoint:CGPointMake(5, 21)], [NSValue valueWithCGPoint:CGPointMake(10, 21)], [NSValue valueWithCGPoint:CGPointMake(10, 15)], [NSValue valueWithCGPoint:CGPointMake(14, 15)], [NSValue valueWithCGPoint:CGPointMake(14, 21)], [NSValue valueWithCGPoint:CGPointMake(19, 21)], [NSValue valueWithCGPoint:CGPointMake(19, 10)]] toPath:path];
    } else if ([name isEqualToString:@"discover"]) {
        [path appendPath:[UIBezierPath bezierPathWithOvalInRect:CGRectMake(2.5, 2.5, 19, 19)]];
        [self addPoints:@[[NSValue valueWithCGPoint:CGPointMake(16.5, 7.5)], [NSValue valueWithCGPoint:CGPointMake(14, 14)], [NSValue valueWithCGPoint:CGPointMake(7.5, 16.5)], [NSValue valueWithCGPoint:CGPointMake(10, 10)], [NSValue valueWithCGPoint:CGPointMake(16.5, 7.5)]] toPath:path];
    } else if ([name isEqualToString:@"grid"]) {
        for (NSUInteger index = 0; index < 4; index++) [path appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(3 + (index % 2) * 10, 3 + (index / 2) * 10, 7.5, 7.5) cornerRadius:1.5]];
    } else if ([name isEqualToString:@"list"]) {
        for (NSUInteger index = 0; index < 3; index++) {
            CGFloat y = 5 + index * 7;
            [path moveToPoint:CGPointMake(9, y)]; [path addLineToPoint:CGPointMake(21, y)];
            [path appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(3, y - 1.5, 3, 3) cornerRadius:0.6]];
        }
    } else {
        BOOL right = [@[@"arrow.right", @"chevron.right"] containsObject:name];
        CGFloat start = right ? 9 : 15, end = right ? 15 : 9;
        [self addPoints:@[[NSValue valueWithCGPoint:CGPointMake(start, 5)], [NSValue valueWithCGPoint:CGPointMake(end, 12)], [NSValue valueWithCGPoint:CGPointMake(start, 19)]] toPath:path];
    }
    [path stroke];
}

/// 头像用稳定配色和几何人像，不使用真实人物照片。
+ (UIImage *)avatarForSeed:(NSUInteger)seed size:(CGFloat)size {
    CGFloat edge = [self validSize:size];
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(edge, edge)];
    // 在固定坐标上绘制，同一作者在不同列表中保持一致。
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        CGContextScaleCTM(context.CGContext, edge / 64, edge / 64);
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, 64, 64)] addClip];
        NSArray<UIColor *> *backgrounds = @[
            [UIColor colorWithRed:0.91 green:0.94 blue:1 alpha:1], [UIColor colorWithRed:0.94 green:0.90 blue:0.84 alpha:1],
            [UIColor colorWithRed:0.88 green:0.93 blue:0.87 alpha:1], [UIColor colorWithRed:0.97 green:0.89 blue:0.86 alpha:1],
            [UIColor colorWithRed:0.91 green:0.89 blue:0.97 alpha:1], [UIColor colorWithRed:0.91 green:0.94 blue:0.94 alpha:1]
        ];
        [backgrounds[seed % backgrounds.count] setFill];
        UIRectFill(CGRectMake(0, 0, 64, 64));
        [self drawPortraitForSeed:seed];
    }];
}

/// 简单的人像轮廓以发型、衣服和眼镜区分作者。
+ (void)drawPortraitForSeed:(NSUInteger)seed {
    UIColor *hair = [UIColor colorWithRed:0.20 green:0.17 blue:0.16 alpha:1];
    [hair setFill];
    BOOL longHair = seed % 2 == 0;
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(16, 11, 32, longHair ? 43 : 29) cornerRadius:15] fill];
    UIColor *shirt = seed % 3 == 0 ? [UIColor colorWithRed:0.23 green:0.36 blue:0.30 alpha:1]
        : (seed % 3 == 1 ? [UIColor colorWithRed:0.12 green:0.35 blue:0.96 alpha:1] : [UIColor colorWithRed:0.70 green:0.39 blue:0.25 alpha:1]);
    [shirt setFill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(8, 43, 48, 38)] fill];
    [[UIColor colorWithRed:0.88 green:0.66 blue:0.49 alpha:1] setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(27, 36, 10, 14) cornerRadius:4] fill];
    [[UIColor colorWithRed:0.96 green:0.77 blue:0.61 alpha:1] setFill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(20, 16, 24, 29)] fill];
    [hair setFill];
    UIBezierPath *fringe = [UIBezierPath bezierPath];
    [fringe moveToPoint:CGPointMake(19, 28)];
    [fringe addCurveToPoint:CGPointMake(45, 23) controlPoint1:CGPointMake(13, 7) controlPoint2:CGPointMake(42, 6)];
    [fringe addQuadCurveToPoint:CGPointMake(28, 20) controlPoint:CGPointMake(38, 27)];
    [fringe addQuadCurveToPoint:CGPointMake(19, 28) controlPoint:CGPointMake(25, 26)];
    [fringe fill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(25, 29, 2.2, 2.2)] fill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(36.8, 29, 2.2, 2.2)] fill];
    [hair setStroke];
    UIBezierPath *smile = self.strokePath;
    smile.lineWidth = 1.2;
    [smile moveToPoint:CGPointMake(29, 37)];
    [smile addQuadCurveToPoint:CGPointMake(35, 37) controlPoint:CGPointMake(32, 40)];
    [smile stroke];
    if (seed % 3 == 0) [self drawGlasses];
}

/// 部分作者添加细框眼镜，增强小尺寸头像辨识度。
+ (void)drawGlasses {
    UIBezierPath *glasses = self.strokePath;
    glasses.lineWidth = 1.1;
    [glasses appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(22, 26, 9, 8) cornerRadius:3]];
    [glasses appendPath:[UIBezierPath bezierPathWithRoundedRect:CGRectMake(33, 26, 9, 8) cornerRadius:3]];
    [glasses moveToPoint:CGPointMake(31, 29)]; [glasses addLineToPoint:CGPointMake(33, 29)];
    [glasses stroke];
}

/// 封面全部随包提供，页面滚动时不下载图片。
+ (UIImage *)coverNamed:(NSString *)name {
    UIImage *image = [UIImage imageNamed:name inBundle:[NSBundle bundleForClass:self] compatibleWithTraitCollection:nil];
    if (image) return image;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(240, 180)];
    // 资源缺失时保留内容布局，使用安静的几何占位。
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [[UIColor colorWithRed:0.95 green:0.96 blue:0.98 alpha:1] setFill];
        UIRectFill(CGRectMake(0, 0, 240, 180));
        [[UIColor colorWithRed:0.87 green:0.90 blue:0.95 alpha:1] setFill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(148, 28, 34, 34)] fill];
        UIBezierPath *hill = [UIBezierPath bezierPath];
        [hill moveToPoint:CGPointMake(0, 180)];
        [hill addCurveToPoint:CGPointMake(240, 180) controlPoint1:CGPointMake(40, 30) controlPoint2:CGPointMake(178, 100)];
        [hill closePath]; [hill fill];
    }];
}
@end
