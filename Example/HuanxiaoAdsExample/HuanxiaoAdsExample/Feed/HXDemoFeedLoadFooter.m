#import "HXDemoFeedLoadFooter.h"
#import "HXDemoTheme.h"

@interface HXDemoFeedLoadFooter ()
/// 持续加载时的轻量进度提示。
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
/// 加载状态与操作提示。
@property (nonatomic, strong) UILabel *label;
@end

@implementation HXDemoFeedLoadFooter
/// 图标与文字一起居中，不使用系统按钮外观。
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.color = HXDemoTheme.accentColor;
    _label = [HXDemoTheme label:@"继续发现更多" size:12 weight:UIFontWeightMedium];
    _label.textColor = HXDemoTheme.secondaryTextColor;
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[_spinner, _label]];
    row.spacing = 9; row.alignment = UIStackViewAlignmentCenter;
    row.userInteractionEnabled = NO; row.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:row];
    [NSLayoutConstraint activateConstraints:@[[row.centerXAnchor constraintEqualToAnchor:self.centerXAnchor], [row.centerYAnchor constraintEqualToAnchor:self.centerYAnchor]]];
    self.isAccessibilityElement = YES;
    return self;
}
/// 文字更新淡入淡出，加载完成立即停止转圈。
- (void)updateLoading:(BOOL)loading hasMore:(BOOL)hasMore {
    self.enabled = !loading && hasMore;
    loading ? [self.spinner startAnimating] : [self.spinner stopAnimating];
    self.spinner.hidden = !loading;
    NSString *text = loading ? @"正在发现新内容…" : (hasMore ? @"继续发现更多  ↓" : @"暂时没有更多收藏");
    if (![self.label.text isEqualToString:text]) [HXDemoTheme transitionView:self.label changes:^{ self.label.text = text; }];
    self.accessibilityLabel = text;
}
@end
