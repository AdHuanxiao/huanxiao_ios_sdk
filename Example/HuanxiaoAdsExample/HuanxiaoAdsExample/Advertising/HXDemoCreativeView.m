#import "HXDemoCreativeView.h"
#import "HXDemoTheme.h"
#import "HXDemoAdContentResources.h"

@interface HXDemoCreativeView ()
/// 全屏长文案可滚动，避免裁掉合规信息。
@property (nonatomic, strong) UIScrollView *contentScroll;
/// 主素材圆角区域，避免图片、视频贴边。
@property (nonatomic, strong) UIView *mediaCard;
/// 承载标题、按钮和合规信息的白色卡片。
@property (nonatomic, strong) UIView *contentCard;
/// 真实广告主的图标，没有素材时隐藏。
@property (nonatomic, strong) UIImageView *brandIcon;
/// 真实广告主名称，没有素材时隐藏。
@property (nonatomic, strong) UILabel *brandName;
/// 交互组件的独立底座，不占用按钮宽度。
@property (nonatomic, strong) UIView *interactionWell;
/// 合规信息上方的轻分隔线。
@property (nonatomic, strong) UIView *infoDivider;
/// 标题与简介。
@property (nonatomic, strong) UILabel *headline;
/// 素材补充说明。
@property (nonatomic, strong) UILabel *summary;
/// 行为激励说明独立于广告正文。
@property (nonatomic, strong) UILabel *rewardLabel;
/// 奖励说明的浅色容器。
@property (nonatomic, strong) UIView *rewardPanel;
/// 图片或 SDK 视频组件。
@property (nonatomic, strong) UIView *visual;
/// 下载或跳转按钮。
@property (nonatomic, strong) UIButton *cta;
/// SDK 提供的广告标识。
@property (nonatomic, strong) UIView *badge;
/// 应用合规信息与链接。
@property (nonatomic, strong) UIView *info;
/// SDK 摇动、扭动或滑动组件。
@property (nonatomic, strong) UIView *interaction;
/// SDK 关闭按钮或信息流关闭入口。
@property (nonatomic, strong) UIButton *closeButton;
/// 原始素材宽高比。
@property (nonatomic) CGFloat aspectRatio;
/// 是否需要填满全屏容器。
@property (nonatomic) BOOL fullscreen;
/// 共用素材下载与合规信息工具。
@property (nonatomic, strong) HXDemoAdContentResources *resources;
/// 实际广告点击区域。
@property (nonatomic, copy, readwrite) NSArray<UIView *> *clickableViews;
/// 信息流关闭按钮，不注册广告点击。
@property (nonatomic, strong, readwrite) UIButton *nativeCloseButton;
@end

@implementation HXDemoCreativeView

/// 全屏自渲染复用 SDK 的视频、交互、关闭与应用信息。
- (instancetype)initWithFullscreenData:(HXFullscreenAdRenderData *)data size:(CGSize)size {
    self = [super initWithFrame:(CGRect){CGPointZero, size}];
    if (!self) return nil;
    _fullscreen = YES;
    _contentScroll = [UIScrollView new];
    _contentScroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self addSubview:_contentScroll];
    _aspectRatio = data.width > 0 && data.height > 0 ? (CGFloat)data.height / data.width : 0.65;
    [self buildTitle:data.title detail:data.desc cta:data.ctaText image:data.images.firstObject
                url:data.imageUrls.firstObject media:data.mediaView badge:data.adLabelImage label:data.adLabel];
    [self buildBrand:data.appInfo.name icon:data.appIcon];
    self.info = data.appInfoView;
    self.interaction = data.interactionContainerView;
    self.closeButton = data.closeButton;
    [self completeComponents];
    return self;
}

/// 信息流布局使用真实素材，下载信息保留可访问链接。
- (instancetype)initWithNativeData:(HXNativeAdRenderData *)data width:(CGFloat)width videoView:(UIView *)videoView presenter:(UIViewController *)presenter {
    self = [super initWithFrame:CGRectMake(0, 0, width, 400)];
    if (!self) return nil;
    _aspectRatio = data.width > 0 && data.height > 0 ? (CGFloat)data.height / data.width : 0.65;
    NSString *detail = [self nativeDetailForData:data];
    [self buildTitle:data.title detail:detail cta:data.ctaText image:data.images.firstObject
                url:data.imageUrls.firstObject media:videoView ?: data.mediaView badge:data.adLabelImage label:data.adLabel];
    [self buildBrand:data.appInfo.name icon:data.appIcon];
    self.resources.presenter = presenter;
    self.info = [self.resources applicationInfoView:data.appInfo];
    self.interaction = data.interactionContainerView;
    self.nativeCloseButton = [HXDemoTheme iconButton:@"xmark" accessibilityLabel:@"关闭广告"];
    self.closeButton = self.nativeCloseButton;
    [self buildRewardInfo:data];
    [self completeComponents];
    return self;
}

/// 创建素材卡和内容卡，不接管 SDK 的点击与关闭行为。
- (void)buildTitle:(NSString *)title detail:(NSString *)detail cta:(NSString *)cta image:(UIImage *)image url:(NSString *)url media:(UIView *)media badge:(UIImage *)badge label:(NSString *)label {
    [self prepareResources];
    self.backgroundColor = UIColor.whiteColor;
    self.layer.cornerRadius = self.fullscreen ? 28 : 16;
    if (!self.fullscreen) {
        self.layer.borderColor = [UIColor colorWithWhite:0.91 alpha:1].CGColor;
        self.layer.borderWidth = 0.5;
    }
    self.clipsToBounds = YES;
    self.contentScroll.showsVerticalScrollIndicator = NO;
    self.mediaCard = [UIView new];
    self.mediaCard.backgroundColor = HXDemoTheme.surfaceColor;
    self.mediaCard.layer.cornerRadius = self.fullscreen ? 24 : 16;
    self.mediaCard.layer.cornerCurve = kCACornerCurveContinuous;
    self.mediaCard.clipsToBounds = YES;
    self.contentCard = [UIView new];
    self.contentCard.backgroundColor = UIColor.whiteColor;
    self.contentCard.layer.cornerRadius = self.fullscreen ? 24 : 0;
    self.contentCard.layer.cornerCurve = kCACornerCurveContinuous;
    self.headline = [HXDemoTheme label:title ?: @"" size:self.fullscreen ? 24 : 18 weight:self.fullscreen ? UIFontWeightBold : UIFontWeightSemibold];
    self.summary = [HXDemoTheme label:detail ?: @"" size:14 weight:UIFontWeightRegular];
    self.summary.textColor = HXDemoTheme.secondaryTextColor;
    self.summary.hidden = !self.summary.text.length;
    self.cta = [HXDemoTheme button:cta.length ? cta : @"了解详情" target:nil action:nil];
    self.cta.layer.cornerRadius = self.fullscreen ? 16 : 12;
    self.cta.layer.cornerCurve = kCACornerCurveContinuous;
    self.cta.titleLabel.font = [UIFont systemFontOfSize:self.fullscreen ? 17 : 16 weight:UIFontWeightSemibold];
    self.cta.titleLabel.minimumScaleFactor = 0.8;
    self.badge = badge ? [[UIImageView alloc] initWithImage:badge] : [HXDemoTheme label:label.length ? label : @"广告" size:11 weight:UIFontWeightMedium];
    if ([self.badge isKindOfClass:UIImageView.class]) ((UIImageView *)self.badge).contentMode = UIViewContentModeScaleAspectFit;
    if ([self.badge isKindOfClass:UILabel.class]) ((UILabel *)self.badge).textColor = HXDemoTheme.secondaryTextColor;
    UIImageView *imageView = [[UIImageView alloc] initWithImage:image];
    imageView.contentMode = UIViewContentModeScaleAspectFit;
    imageView.layer.cornerRadius = self.fullscreen ? 20 : 16;
    imageView.layer.cornerCurve = kCACornerCurveContinuous;
    imageView.clipsToBounds = YES;
    self.visual = media ?: imageView;
    [self.mediaCard addSubview:self.visual];
    if (!media && !image) [self loadImage:url into:imageView];
    UIView *host = self.contentScroll ?: self;
    [host addSubview:self.mediaCard];
    [host addSubview:self.contentCard];
    for (UIView *view in @[self.headline, self.summary, self.cta]) [self.contentCard addSubview:view];
    [self addSubview:self.badge];
    self.clickableViews = @[self.headline, self.visual, self.cta];
}

/// 广告主信息只取真实素材，不补写品牌或宣传文案。
- (void)buildBrand:(NSString *)name icon:(UIImage *)icon {
    self.brandIcon = [[UIImageView alloc] initWithImage:icon];
    self.brandIcon.contentMode = UIViewContentModeScaleAspectFit;
    self.brandIcon.layer.cornerRadius = 10;
    self.brandIcon.clipsToBounds = YES;
    self.brandIcon.hidden = !icon;
    self.brandName = [HXDemoTheme label:name ?: @"" size:14 weight:UIFontWeightSemibold];
    self.brandName.numberOfLines = 1;
    self.brandName.hidden = !name.length;
    [self addSubview:self.brandIcon];
    [self addSubview:self.brandName];
}

/// 保留 SDK 组件，将交互与按钮分开排布。
- (void)completeComponents {
    if (self.info) [self.contentCard addSubview:self.info];
    self.infoDivider = [UIView new];
    self.infoDivider.backgroundColor = [UIColor colorWithWhite:0.92 alpha:1];
    [self.contentCard addSubview:self.infoDivider];
    if (self.interaction) {
        self.interactionWell = [UIView new];
        self.interactionWell.backgroundColor = self.fullscreen ? UIColor.whiteColor : UIColor.clearColor;
        self.interactionWell.layer.cornerRadius = 21;
        self.interactionWell.layer.cornerCurve = kCACornerCurveContinuous;
        self.interactionWell.layer.shadowColor = UIColor.blackColor.CGColor;
        self.interactionWell.layer.shadowOpacity = self.fullscreen ? 0.08 : 0;
        self.interactionWell.layer.shadowOffset = CGSizeMake(0, 3);
        self.interactionWell.layer.shadowRadius = 10;
        [(self.fullscreen ? self.contentScroll : self.contentCard) addSubview:self.interactionWell];
        self.interaction.backgroundColor = HXDemoTheme.accentColor;
        self.interaction.layer.cornerRadius = self.fullscreen ? 17 : 12;
        self.interaction.clipsToBounds = YES;
        [self.interactionWell addSubview:self.interaction];
        if (!self.fullscreen && [self.interaction respondsToSelector:@selector(defaultAnimationView)]) {
            ((HXInteractionContainerView *)self.interaction).defaultAnimationView.backgroundColor = UIColor.clearColor;
        }
        self.clickableViews = [self.clickableViews arrayByAddingObject:self.interaction];
    }
    if (self.closeButton) [self addSubview:self.closeButton];
    [self styleCloseButton];
    [self setNeedsLayout];
    [self layoutIfNeeded];
}

/// 只调整关闭按钮外观，标题、enabled 和事件仍由 SDK 决定。
- (void)styleCloseButton {
    if (!self.fullscreen) return;
    self.closeButton.backgroundColor = [UIColor colorWithWhite:0.96 alpha:1];
    self.closeButton.layer.cornerRadius = 19;
    self.closeButton.layer.cornerCurve = kCACornerCurveContinuous;
    self.closeButton.layer.borderColor = [UIColor colorWithWhite:0.90 alpha:1].CGColor;
    self.closeButton.layer.borderWidth = 0.5;
    self.closeButton.tintColor = [UIColor colorWithWhite:0.20 alpha:1];
    self.closeButton.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    [self.closeButton setTitleColor:UIColor.blackColor forState:UIControlStateNormal];
    [self.closeButton setTitleColor:[UIColor colorWithWhite:0.45 alpha:1] forState:UIControlStateDisabled];
}

/// 去除空白差异，避免标题与说明重复展示。
- (NSString *)comparisonText:(NSString *)text {
    return [[text componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] componentsJoinedByString:@""] ?: @"";
}

/// 优先展示与标题不同的真实补充说明。
- (NSString *)nativeDetailForData:(HXNativeAdRenderData *)data {
    NSString *title = [self comparisonText:data.title];
    for (id value in data.texts) {
        if (![value isKindOfClass:NSString.class]) continue;
        NSString *detail = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (detail.length && ![[self comparisonText:detail] isEqualToString:title]) return detail;
    }
    return @"";
}

/// 奖励条件单独展示，只使用服务端已返回的信息。
- (void)buildRewardInfo:(HXNativeAdRenderData *)data {
    NSString *text = [data.rewardInfoText stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
    if (data.rewardSeconds > 0) {
        NSString *duration = [NSString stringWithFormat:@"浏览 %lu 秒", (unsigned long)data.rewardSeconds];
        text = text.length ? [NSString stringWithFormat:@"%@ · %@", text, duration] : duration;
    }
    self.rewardPanel = [UIView new];
    self.rewardPanel.backgroundColor = [HXDemoTheme.accentColor colorWithAlphaComponent:0.06];
    self.rewardPanel.layer.cornerRadius = 10;
    self.rewardPanel.hidden = !text.length;
    self.rewardLabel = [HXDemoTheme label:text size:13 weight:UIFontWeightMedium];
    self.rewardLabel.textColor = [UIColor colorWithRed:0.14 green:0.27 blue:0.55 alpha:1];
    [self.rewardPanel addSubview:self.rewardLabel];
    [self.contentCard addSubview:self.rewardPanel];
}

/// 素材错误保留原有回调契约，工具对象不反向持有容器。
- (void)prepareResources {
    self.resources = [HXDemoAdContentResources new];
    __weak typeof(self) weakSelf = self;
    self.resources.onImageError = ^(NSString *message) {
        if (weakSelf.onImageError) weakSelf.onImageError(message);
    };
}

/// 图片到达后仅更新当前素材视图，不接触其他广告。
- (void)loadImage:(NSString *)address into:(UIImageView *)imageView {
    __weak typeof(self) weakSelf = self;
    __weak UIImageView *target = imageView;
    [self.resources loadImageAtURL:address completion:^(UIImage *image) {
        typeof(self) self = weakSelf;
        if (!self) return;
        [HXDemoTheme transitionView:target changes:^{ target.image = image; }];
        [self setNeedsLayout];
        [self layoutIfNeeded];
    }];
}

/// 头部固定在安全区，素材与内容卡共同滚动。
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = CGRectGetWidth(self.bounds);
    if (width <= 0) return;
    if (!self.fullscreen) { [self layoutNativeCard]; return; }
    CGFloat inset = 20;
    CGFloat contentWidth = MAX(1, width - inset * 2);
    CGFloat top = MAX(16, self.safeAreaInsets.top + 10);
    CGFloat headerHeight = 40;
    [self layoutHeaderAt:top inset:inset height:headerHeight];
    CGFloat scrollTop = top + headerHeight + 18;
    CGFloat viewportHeight = MAX(1, self.bounds.size.height - scrollTop - self.safeAreaInsets.bottom - 16);
    self.contentScroll.frame = CGRectMake(0, scrollTop, width, viewportHeight);
    CGFloat cardHeight = [self layoutContentForWidth:contentWidth];
    CGFloat naturalHeight = contentWidth * MAX(0.35, MIN(2.2, self.aspectRatio));
    CGFloat availableHeight = viewportHeight - cardHeight - 12;
    CGFloat minimumHeight = MIN(contentWidth * 0.55, 200);
    CGFloat mediaHeight = MIN(naturalHeight, MAX(minimumHeight, availableHeight));
    CGFloat originY = 0;
    self.mediaCard.frame = CGRectMake(inset, originY, contentWidth, mediaHeight);
    [self layoutVisual];
    self.contentCard.frame = CGRectMake(inset, CGRectGetMaxY(self.mediaCard.frame) + 12, contentWidth, cardHeight);
    [self layoutInteraction];
    CGFloat totalHeight = CGRectGetMaxY(self.contentCard.frame) + 8;
    self.contentScroll.contentSize = CGSizeMake(width, MAX(viewportHeight, totalHeight));
}

/// 原生卡片单独排版，不套用全屏留白与浮动标题区域。
- (void)layoutNativeCard {
    CGFloat width = self.bounds.size.width;
    CGFloat contentWidth = MAX(1, width - 32);
    [self layoutNativeHeader];
    CGFloat mediaHeight = contentWidth * self.aspectRatio;
    self.mediaCard.frame = CGRectMake(16, 64, contentWidth, mediaHeight);
    [self layoutVisual];
    CGFloat contentHeight = [self layoutNativeContentForWidth:contentWidth];
    self.contentCard.frame = CGRectMake(16, CGRectGetMaxY(self.mediaCard.frame) + 14, contentWidth, contentHeight);
    CGFloat height = CGRectGetMaxY(self.contentCard.frame) + 16;
    if (fabs(self.frame.size.height - height) > 0.5) self.frame = CGRectMake(self.frame.origin.x, self.frame.origin.y, width, height);
}

/// 品牌栏紧凑展示，关闭按钮保持独立的 44pt 触控区域。
- (void)layoutNativeHeader {
    self.closeButton.frame = CGRectMake(self.bounds.size.width - 56, 8, 44, 44);
    CGFloat nameX = 16;
    if (!self.brandIcon.hidden) {
        self.brandIcon.frame = CGRectMake(16, 14, 32, 32);
        nameX += 42;
    }
    CGFloat width = MAX(1, CGRectGetMinX(self.closeButton.frame) - nameX - 8);
    CGFloat badgeWidth = MIN(width, MAX(30, [self.badge sizeThatFits:CGSizeMake(84, 16)].width));
    if (!self.brandName.hidden) {
        self.brandName.frame = CGRectMake(nameX, 11, width, 19);
        self.badge.frame = CGRectMake(nameX, 32, MIN(84, badgeWidth), 16);
    } else self.badge.frame = CGRectMake(nameX, 22, MIN(84, badgeWidth), 16);
}

/// 标题与正文使用整行宽度，奖励条件独立分区。
- (CGFloat)layoutNativeContentForWidth:(CGFloat)width {
    CGFloat titleHeight = [self.headline sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height;
    self.headline.frame = CGRectMake(0, 0, width, titleHeight);
    CGFloat y = titleHeight;
    if (self.summary.text.length) {
        CGFloat height = [self.summary sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height;
        self.summary.frame = CGRectMake(0, y + 8, width, height);
        y += height + 8;
    } else self.summary.frame = CGRectZero;
    if (!self.rewardPanel.hidden) {
        CGFloat height = [self.rewardLabel sizeThatFits:CGSizeMake(MAX(1, width - 24), CGFLOAT_MAX)].height;
        self.rewardPanel.frame = CGRectMake(0, y + 12, width, height + 20);
        self.rewardLabel.frame = CGRectMake(12, 10, width - 24, height);
        y += height + 32;
    }
    y = [self layoutNativeActionsAt:y + 16 width:width];
    CGFloat infoHeight = self.info.hidden ? 0 : [self.info sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height;
    self.infoDivider.hidden = infoHeight <= 1;
    if (infoHeight > 1) {
        self.infoDivider.frame = CGRectMake(0, y + 14, width, 0.5);
        self.info.frame = CGRectMake(0, y + 26, width, infoHeight);
        y += infoHeight + 26;
    } else self.info.frame = CGRectZero;
    return y;
}

/// 按钮与 SDK 交互同排，隐藏的组件不显示空底座。
- (CGFloat)layoutNativeActionsAt:(CGFloat)y width:(CGFloat)width {
    BOOL interactive = self.interaction && !self.interaction.hidden;
    CGFloat height = interactive ? 55 : 50;
    CGFloat buttonWidth = width - (interactive ? 67 : 0);
    self.cta.frame = CGRectMake(0, y + (height - 50) / 2, buttonWidth, 50);
    self.interactionWell.hidden = !interactive;
    self.interactionWell.frame = CGRectMake(width - 55, y, 55, 55);
    self.interaction.frame = CGRectMake(0, 0, 55, 55);
    return y + height;
}

/// 图片按真实比例居中，圆角作用于图片本身而非留白区域。
- (void)layoutVisual {
    self.visual.frame = self.mediaCard.bounds;
    if (![self.visual isKindOfClass:UIImageView.class]) return;
    UIImage *image = ((UIImageView *)self.visual).image;
    if (image.size.width <= 0 || image.size.height <= 0) return;
    CGFloat scale = MIN(self.mediaCard.bounds.size.width / image.size.width, self.mediaCard.bounds.size.height / image.size.height);
    CGSize size = CGSizeMake(image.size.width * scale, image.size.height * scale);
    self.visual.frame = CGRectMake((self.mediaCard.bounds.size.width - size.width) / 2,
                                  (self.mediaCard.bounds.size.height - size.height) / 2,
                                  size.width, size.height);
}

/// 顶部优先展示广告主信息，缺失时只保留 SDK 广告标识。
- (void)layoutHeaderAt:(CGFloat)top inset:(CGFloat)inset height:(CGFloat)height {
    CGFloat closeWidth = 84;
    self.closeButton.frame = CGRectMake(self.bounds.size.width - inset - closeWidth, top + (height - 38) / 2, closeWidth, 38);
    CGFloat nameX = inset;
    if (!self.brandIcon.hidden) {
        self.brandIcon.frame = CGRectMake(inset, top + (height - 36) / 2, 36, 36);
        nameX += 46;
    }
    CGFloat available = MAX(1, CGRectGetMinX(self.closeButton.frame) - 12 - nameX);
    CGFloat badgeWidth = MIN(available, MAX(32, [self.badge sizeThatFits:CGSizeMake(100, 20)].width));
    if (!self.brandName.hidden) {
        self.brandName.frame = CGRectMake(nameX, top + 1, available, 20);
        self.badge.frame = CGRectMake(nameX, top + 24, MIN(badgeWidth, 84), 15);
    } else self.badge.frame = CGRectMake(nameX, top + (height - 20) / 2, MIN(badgeWidth, 100), 20);
}

/// 白色卡片采用整行按钮，长标题和合规内容按需展开。
- (CGFloat)layoutContentForWidth:(CGFloat)cardWidth {
    CGFloat inset = 16;
    CGFloat width = MAX(1, cardWidth - inset * 2);
    CGFloat titleWidth = MAX(1, width - (self.interaction ? 72 : 0));
    CGFloat y = 26;
    CGFloat titleHeight = [self.headline sizeThatFits:CGSizeMake(titleWidth, CGFLOAT_MAX)].height;
    self.headline.frame = CGRectMake(inset, y, titleWidth, titleHeight);
    y += titleHeight;
    if (self.interaction) y = MAX(y, 82);
    if (self.summary.text.length) {
        CGFloat detailHeight = [self.summary sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height;
        self.summary.frame = CGRectMake(inset, y + 10, width, detailHeight);
        y += detailHeight + 10;
    } else self.summary.frame = CGRectZero;
    self.cta.frame = CGRectMake(inset, y + 22, width, 56);
    y += 78;
    CGFloat infoHeight = [self.info sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height;
    self.infoDivider.hidden = infoHeight <= 1;
    if (infoHeight > 1) {
        self.infoDivider.frame = CGRectMake(inset, y + 18, width, 0.5);
        self.info.frame = CGRectMake(inset, y + 32, width, infoHeight);
        y += infoHeight + 32;
    } else self.info.frame = CGRectZero;
    return y + 20;
}

/// 交互底座位于内容卡右上角，保留完整 55pt 区域。
- (void)layoutInteraction {
    if (!self.interaction) return;
    CGFloat right = CGRectGetMaxX(self.contentCard.frame) - 12;
    CGFloat y = CGRectGetMinY(self.contentCard.frame) + 12;
    self.interactionWell.frame = CGRectMake(right - 67, y, 67, 67);
    self.interaction.frame = CGRectMake(6, 6, 55, 55);
    self.interactionWell.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.interactionWell.bounds cornerRadius:21].CGPath;
}

/// 按指定宽度完成排版，供列表测量复用。
- (CGFloat)preferredHeightForWidth:(CGFloat)width {
    if (!isfinite(width) || width <= 0) return 0;
    self.frame = CGRectMake(self.frame.origin.x, self.frame.origin.y, width, self.frame.size.height);
    [self setNeedsLayout];
    [self layoutIfNeeded];
    return self.bounds.size.height;
}
/// 旧素材退出时不再接收图片结果。
- (void)cancelImageRequests { [self.resources cancelImageRequests]; }
/// 释放未完成下载。
- (void)dealloc { [_resources cancelImageRequests]; }
@end
