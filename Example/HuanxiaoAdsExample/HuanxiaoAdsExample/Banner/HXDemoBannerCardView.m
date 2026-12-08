#import "HXDemoBannerCardView.h"
#import "HXDemoAdContentResources.h"
#import "HXDemoAdOrnaments.h"
#import "HXDemoFeedArtwork.h"
#import "HXDemoFeedItem.h"
#import "HXDemoTheme.h"

@interface HXDemoBannerCardView ()
/// 广告与普通内容共用排版，事件保持独立。
@property (nonatomic) BOOL advertisement;
/// SDK 视频按真实素材比例放入横幅。
@property (nonatomic) CGFloat mediaRatio;
/// 横幅主视觉区域。
@property (nonatomic, strong) UIView *hero;
/// 普通图片或 SDK 媒体组件。
@property (nonatomic, strong) UIView *media;
/// 内容或广告的真实标题。
@property (nonatomic, strong) UILabel *headline;
/// 普通内容分类或实际应用名。
@property (nonatomic, strong) UILabel *source;
/// SDK 完整广告标识，不叠加虚构品牌。
@property (nonatomic, strong) UIView *adBadge;
/// 普通阅读或广告跳转入口。
@property (nonatomic, strong) UIButton *actionButton;
/// SDK 原始交互组件，保留监测与隐藏状态。
@property (nonatomic, strong) HXInteractionContainerView *interaction;
/// 下载广告实际合规字段和链接。
@property (nonatomic, strong) UITextView *compliance;
/// 图片请求与合规链接使用现有共用实现。
@property (nonatomic, strong) HXDemoAdContentResources *resources;
/// 当前广告实际可点击的素材区域。
@property (nonatomic, copy, readwrite) NSArray<UIView *> *clickableViews;
/// SDK 关闭入口独立于素材点击区。
@property (nonatomic, strong, readwrite) UIButton *nativeCloseButton;
@end

@implementation HXDemoBannerCardView
/// 本地推荐使用可阅读的同一篇内容。
- (instancetype)initWithItem:(HXDemoFeedItem *)item {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    [self buildCard];
    self.headline.text = item.title;
    self.source.text = [NSString stringWithFormat:@"%@ · %@", item.category, item.author];
    UIImageView *cover = [[UIImageView alloc] initWithImage:[HXDemoFeedArtwork coverNamed:item.artworkName]];
    cover.contentMode = UIViewContentModeScaleAspectFill;
    cover.clipsToBounds = YES;
    [self installMedia:cover];
    [self.actionButton setTitle:@"读这篇灵感" forState:UIControlStateNormal];
    [self.actionButton addTarget:self action:@selector(openContent) forControlEvents:UIControlEventTouchUpInside];
    for (UIView *target in @[self.hero, self.headline]) {
        target.userInteractionEnabled = YES;
        [target addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(openContent)]];
    }
    return self;
}
/// 广告不伪造分类、作者、点赞或推荐语。
- (instancetype)initWithAdData:(HXNativeAdRenderData *)data width:(CGFloat)width videoView:(UIView *)videoView presenter:(UIViewController *)presenter {
    self = [super initWithFrame:CGRectMake(0, 0, width, 1)];
    if (!self) return nil;
    _advertisement = YES;
    _mediaRatio = data.width > 0 && data.height > 0 ? (CGFloat)data.width / data.height : 16.0 / 9.0;
    [self buildCard];
    self.resources.presenter = presenter;
    self.headline.text = data.title;
    self.source.text = data.appInfo.name ?: @"";
    [self.actionButton setTitle:data.ctaText.length ? data.ctaText : @"了解详情" forState:UIControlStateNormal];
    [self installMedia:videoView ?: data.mediaView ?: [self imageForData:data]];
    [self buildAdBadge:data];
    self.nativeCloseButton = [HXDemoAdOrnaments closeButtonCompact:YES];
    [self addSubview:self.nativeCloseButton];
    self.interaction = data.interactionContainerView;
    [HXDemoAdOrnaments installInteraction:self.interaction inView:self.hero];
    self.compliance = [self.resources applicationInfoView:data.appInfo];
    [self addSubview:self.compliance];
    self.clickableViews = @[self.media, self.headline, self.actionButton];
    if (self.interaction) self.clickableViews = [self.clickableViews arrayByAddingObject:self.interaction];
    [self preferredHeightForWidth:width];
    return self;
}
/// 白色内容卡与浅色素材底共享同一套组件。
- (void)buildCard {
    self.backgroundColor = UIColor.whiteColor;
    self.layer.cornerRadius = 18;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.borderWidth = 0.5;
    self.layer.borderColor = [UIColor colorWithWhite:0.90 alpha:1].CGColor;
    self.clipsToBounds = YES;
    self.hero = [UIView new];
    self.hero.backgroundColor = HXDemoTheme.surfaceColor;
    self.hero.clipsToBounds = YES;
    self.headline = [HXDemoTheme label:@"" size:18 weight:UIFontWeightSemibold];
    self.headline.numberOfLines = 2;
    self.source = [HXDemoTheme label:@"" size:12 weight:UIFontWeightRegular];
    self.source.textColor = HXDemoTheme.secondaryTextColor;
    self.source.numberOfLines = 1;
    self.actionButton = [HXDemoTheme button:@"" compact:YES target:nil action:nil];
    for (UIView *view in @[self.hero, self.headline, self.source, self.actionButton]) [self addSubview:view];
    self.resources = [HXDemoAdContentResources new];
    self.clickableViews = @[];
    __weak typeof(self) weakSelf = self;
    // 会话关闭后由共用资源对象拦截迟到结果。
    self.resources.onImageError = ^(NSString *message) { if (weakSelf.onImageError) weakSelf.onImageError(message); };
}
/// 媒体只属于这条广告，轮播时移动整张卡片。
- (void)installMedia:(UIView *)media {
    self.media = media;
    [self.hero addSubview:media];
}
/// 完整广告标识优先使用 SDK 图片。
- (void)buildAdBadge:(HXNativeAdRenderData *)data {
    if (data.adLabelImage) {
        UIImageView *image = [[UIImageView alloc] initWithImage:data.adLabelImage];
        image.contentMode = UIViewContentModeScaleAspectFit;
        self.adBadge = image;
    } else {
        UILabel *label = [HXDemoTheme label:data.adLabel.length ? data.adLabel : @"广告" size:10 weight:UIFontWeightMedium];
        label.numberOfLines = 1;
        label.textColor = HXDemoTheme.secondaryTextColor;
        self.adBadge = label;
    }
    [self addSubview:self.adBadge];
}
/// 图片完整等比显示，下载和解码共用现有实现。
- (UIImageView *)imageForData:(HXNativeAdRenderData *)data {
    UIImageView *image = [[UIImageView alloc] initWithImage:data.images.firstObject];
    image.contentMode = UIViewContentModeScaleAspectFit;
    if (image.image) return image;
    __weak UIImageView *target = image;
    [self.resources loadImageAtURL:data.imageUrls.firstObject completion:^(UIImage *result) {
        [HXDemoTheme transitionView:target changes:^{ target.image = result; }];
    }];
    return image;
}
/// 普通内容跳转由页面处理，不走广告点击回调。
- (void)openContent { if (!self.advertisement && self.onOpen) self.onOpen(); }
/// 固定横幅主视觉，SDK 视频使用内接矩形避免拉伸。
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width;
    if (width <= 0) return;
    self.hero.frame = CGRectMake(0, 0, width, width * 0.58);
    self.media.frame = self.hero.bounds;
    if (self.advertisement && ![self.media isKindOfClass:UIImageView.class]) {
        CGFloat ratio = isfinite(self.mediaRatio) && self.mediaRatio > 0 ? self.mediaRatio : 16.0 / 9.0;
        CGFloat mediaWidth = MIN(width, self.hero.bounds.size.height * ratio);
        CGFloat mediaHeight = mediaWidth / ratio;
        self.media.frame = CGRectMake((width - mediaWidth) / 2, (self.hero.bounds.size.height - mediaHeight) / 2, mediaWidth, mediaHeight);
    }
    [HXDemoAdOrnaments layoutInteraction:self.interaction inView:self.hero];
    self.nativeCloseButton.frame = CGRectMake(width - 46, 2, 44, 44);
    CGFloat textWidth = MAX(1, width - 28);
    CGFloat titleHeight = [self.headline sizeThatFits:CGSizeMake(textWidth, CGFLOAT_MAX)].height;
    self.headline.frame = CGRectMake(14, CGRectGetMaxY(self.hero.frame) + 14, textWidth, titleHeight);
    CGFloat y = CGRectGetMaxY(self.headline.frame) + 12;
    CGFloat buttonWidth = MIN(textWidth * 0.48, MAX(96, [self.actionButton sizeThatFits:CGSizeMake(textWidth, 34)].width));
    self.actionButton.frame = CGRectMake(width - 14 - buttonWidth, y, buttonWidth, 34);
    CGFloat sourceWidth = MAX(1, textWidth - buttonWidth - 12);
    self.source.frame = CGRectMake(14, y + (self.advertisement ? 0 : 8), sourceWidth, 18);
    CGFloat badgeWidth = [HXDemoAdOrnaments badgeWidthForView:self.adBadge height:14 maximum:MIN(76, sourceWidth)];
    self.adBadge.frame = CGRectMake(14, y + (self.source.text.length ? 20 : 9), badgeWidth, 14);
    y += 34;
    if (!self.compliance.hidden && self.compliance.text.length) {
        CGFloat height = [self.compliance sizeThatFits:CGSizeMake(textWidth, CGFLOAT_MAX)].height;
        self.compliance.frame = CGRectMake(14, y + 14, textWidth, height);
        y += height + 14;
    }
    CGFloat height = y + 14;
    if (fabs(height - self.frame.size.height) > 0.5) self.frame = CGRectMake(self.frame.origin.x, self.frame.origin.y, width, height);
}
/// 仅测量现有视图，保持 SDK 绑定稳定。
- (CGFloat)preferredHeightForWidth:(CGFloat)width {
    if (!isfinite(width) || width <= 0) return 0;
    self.frame = CGRectMake(self.frame.origin.x, self.frame.origin.y, width, MAX(1, self.bounds.size.height));
    [self setNeedsLayout];
    [self layoutIfNeeded];
    return self.bounds.size.height;
}
/// 轮播离屏不调用此方法，只有会话结束时取消。
- (void)cancelImageRequests { [self.resources cancelImageRequests]; }
/// 页面释放后不保留图片请求。
- (void)dealloc { [_resources cancelImageRequests]; }
@end
