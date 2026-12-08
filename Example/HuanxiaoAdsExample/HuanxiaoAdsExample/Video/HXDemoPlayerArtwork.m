#import "HXDemoPlayerArtwork.h"

@implementation HXDemoPlayerArtwork
/// 控件图标统一白色圆头线条，不依赖系统符号。
+ (UIImage *)iconNamed:(NSString *)name {
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(24, 24)];
    // 使用路径输出透明图标，背景由按钮自身控制。
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [UIColor.whiteColor setFill];
        [UIColor.whiteColor setStroke];
        UIBezierPath *path = [UIBezierPath bezierPath];
        path.lineWidth = 1.8;
        path.lineCapStyle = kCGLineCapRound;
        path.lineJoinStyle = kCGLineJoinRound;
        if ([name isEqualToString:@"play"]) {
            [path moveToPoint:CGPointMake(8, 5)]; [path addLineToPoint:CGPointMake(19, 12)];
            [path addLineToPoint:CGPointMake(8, 19)]; [path closePath]; [path fill];
        } else if ([name isEqualToString:@"pause"]) {
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 5, 4, 14) cornerRadius:1.3] fill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(14, 5, 4, 14) cornerRadius:1.3] fill];
        } else if ([name isEqualToString:@"back"]) {
            [path moveToPoint:CGPointMake(14, 5)]; [path addLineToPoint:CGPointMake(7, 12)]; [path addLineToPoint:CGPointMake(14, 19)]; [path stroke];
        } else if ([name isEqualToString:@"fullscreen"] || [name isEqualToString:@"shrink"]) {
            [self drawCorners:path inward:[name isEqualToString:@"shrink"]];
        } else if ([name isEqualToString:@"replay"]) {
            [path addArcWithCenter:CGPointMake(12, 12) radius:7 startAngle:-M_PI_2 endAngle:M_PI * 1.4 clockwise:YES];
            [path moveToPoint:CGPointMake(9, 3)]; [path addLineToPoint:CGPointMake(12, 5)]; [path addLineToPoint:CGPointMake(9, 8)]; [path stroke];
        } else [self drawSpeaker:path muted:[name isEqualToString:@"muted"]];
    }];
}
/// 全屏与退出全屏沿用相同四角比例。
+ (void)drawCorners:(UIBezierPath *)path inward:(BOOL)inward {
    for (NSUInteger index = 0; index < 4; index++) {
        CGFloat x = index % 2 == 0 ? 4 : 20, y = index < 2 ? 4 : 20;
        CGFloat dx = index % 2 == 0 ? 1 : -1, dy = index < 2 ? 1 : -1;
        CGPoint corner = CGPointMake(x + (inward ? dx * 5 : 0), y + (inward ? dy * 5 : 0));
        [path moveToPoint:CGPointMake(x, y + dy * 5)]; [path addLineToPoint:corner]; [path addLineToPoint:CGPointMake(x + dx * 5, y)];
    }
    [path stroke];
}
/// 声音状态仅改变提示图形，不重建播放器。
+ (void)drawSpeaker:(UIBezierPath *)path muted:(BOOL)muted {
    [path moveToPoint:CGPointMake(4, 9)]; [path addLineToPoint:CGPointMake(8, 9)];
    [path addLineToPoint:CGPointMake(12, 5)]; [path addLineToPoint:CGPointMake(12, 19)];
    [path addLineToPoint:CGPointMake(8, 15)]; [path addLineToPoint:CGPointMake(4, 15)]; [path closePath]; [path stroke];
    UIBezierPath *sound = [UIBezierPath bezierPath]; sound.lineWidth = 1.8; sound.lineCapStyle = kCGLineCapRound;
    if (muted) {
        [sound moveToPoint:CGPointMake(16, 9)]; [sound addLineToPoint:CGPointMake(21, 15)];
        [sound moveToPoint:CGPointMake(21, 9)]; [sound addLineToPoint:CGPointMake(16, 15)];
    } else {
        [sound addArcWithCenter:CGPointMake(12, 12) radius:6 startAngle:-M_PI / 3 endAngle:M_PI / 3 clockwise:YES];
        [sound moveToPoint:CGPointMake(16.5, 4.2)];
        [sound addArcWithCenter:CGPointMake(12, 12) radius:9 startAngle:-M_PI / 3 endAngle:M_PI / 3 clockwise:YES];
    }
    [sound stroke];
}
@end
