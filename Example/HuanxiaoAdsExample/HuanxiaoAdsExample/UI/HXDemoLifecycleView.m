#import "HXDemoLifecycleView.h"
#import "HXDemoTheme.h"

@interface HXDemoLifecycleView ()
/// 可选择复制的生命周期记录。
@property (nonatomic, strong) UITextView *textView;
/// 有界日志快照，防止长时间运行占用过多内存。
@property (nonatomic, copy) NSArray<NSString *> *entries;
/// 本次记录的单调时钟起点。
@property (nonatomic) NSTimeInterval startTime;
@end

@implementation HXDemoLifecycleView
/// 构建固定高度日志区，独立滚动避免页面不断跳动。
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = HXDemoTheme.surfaceColor;
    self.layer.cornerRadius = 16;
    _entries = @[];
    _startTime = NSProcessInfo.processInfo.systemUptime;
    _textView = [UITextView new];
    _textView.backgroundColor = UIColor.clearColor;
    _textView.editable = NO;
    _textView.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    _textView.textColor = UIColor.blackColor;
    _textView.textContainerInset = UIEdgeInsetsMake(16, 12, 16, 12);
    _textView.accessibilityIdentifier = @"ad.lifecycle";
    _textView.text = @"尚未请求广告。操作和 SDK 回调将在这里按时间记录。";
    [self addSubview:_textView];
    [self.heightAnchor constraintEqualToConstant:300].active = YES;
    return self;
}
/// 日志与圆角容器保持相同尺寸。
- (void)layoutSubviews { [super layoutSubviews]; self.textView.frame = self.bounds; }
/// 保留事件原名与详细回调，时间使用单调时钟。
- (void)appendEvent:(NSString *)event detail:(NSString *)detail {
    NSTimeInterval elapsed = NSProcessInfo.processInfo.systemUptime - self.startTime;
    NSString *entry = [NSString stringWithFormat:@"+%06.2fs  %@\n%@", elapsed, event, detail];
    NSArray *next = [self.entries arrayByAddingObject:entry];
    self.entries = next.count > 80 ? [next subarrayWithRange:NSMakeRange(next.count - 80, 80)] : next;
    self.textView.text = [self.entries componentsJoinedByString:@"\n\n"];
    [self.textView layoutIfNeeded];
    CGPoint bottom = CGPointMake(0, MAX(0, self.textView.contentSize.height - self.textView.bounds.size.height));
    [self.textView setContentOffset:bottom animated:[HXDemoTheme canAnimateView:self]];
}
/// 只清空日志，不影响当前广告。
- (void)clear {
    self.entries = @[];
    self.startTime = NSProcessInfo.processInfo.systemUptime;
    [HXDemoTheme transitionView:self.textView changes:^{ self.textView.text = @"记录已清空，等待下一次事件。"; }];
}
@end
