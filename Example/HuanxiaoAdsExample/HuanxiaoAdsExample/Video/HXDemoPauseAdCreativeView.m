#import "HXDemoPauseAdCreativeView.h"
#import "HXDemoAdContentResources.h"
#import "HXDemoAdOrnaments.h"
#import "HXDemoTheme.h"

@interface HXDemoPauseAdCreativeView ()
/// 横向素材区域，图片完整等比展示。
@property (nonatomic, strong) UIView *mediaContainer;
/// SDK 视频或实际图片，不跨广告复用。
@property (nonatomic, strong) UIView *media;
/// SDK 视频的真实宽高比。
@property (nonatomic) CGFloat mediaRatio;
/// 实际应用名，没有时不补造品牌。
@property (nonatomic, strong) UILabel *brand;
/// SDK 完整广告标识。
@property (nonatomic, strong) UIView *badge;
/// 简洁标题保留两行阅读空间。
@property (nonatomic, strong) UILabel *headline;
/// 服务端提供的跳转文案。
@property (nonatomic, strong) UIButton *cta;
/// SDK 原交互组件，逻辑尺寸始终为正方形。
@property (nonatomic, strong) HXInteractionContainerView *interaction;
/// 下载广告的实际字段及合规链接。
@property (nonatomic, strong) UITextView *compliance;
/// 复用已有图片解码与合规跳转实现。
@property (nonatomic, strong) HXDemoAdContentResources *resources;
/// 可点击素材与关闭操作彼此分离。
@property (nonatomic, copy, readwrite) NSArray<UIView *> *clickableViews;
/// SDK 关闭组件保留独立 44 点点击范围。
@property (nonatomic, strong, readwrite) UIButton *nativeCloseButton;
@end

@implementation HXDemoPauseAdCreativeView
/// 只准备视图，不自行绑定或触发广告统计。
- (instancetype)initWithData:(HXNativeAdRenderData *)data width:(CGFloat)width videoView:(UIView *)videoView presenter:(UIViewController *)presenter {
    self = [super initWithFrame:CGRectMake(0, 0, width, 1)];
    if (!self) return nil;
    self.backgroundColor = UIColor.whiteColor;
    self.resources = [HXDemoAdContentResources new];
    self.resources.presenter = presenter;
    __weak typeof(self) weakSelf = self;
    // 下载失败仅交给当前会话，不影响用户视频的暂停状态。
    self.resources.onImageError = ^(NSString *message) { if (weakSelf.onImageError) weakSelf.onImageError(message); };
    self.brand = [HXDemoTheme label:data.appInfo.name ?: @"" size:12 weight:UIFontWeightMedium];
    self.brand.numberOfLines = 1;
    self.headline = [HXDemoTheme label:data.title ?: @"" size:13 weight:UIFontWeightSemibold];
    self.headline.numberOfLines = 2;
    self.cta = [HXDemoTheme button:data.ctaText.length ? data.ctaText : @"了解详情" compact:YES target:nil action:nil];
    self.nativeCloseButton = [HXDemoAdOrnaments closeButtonCompact:YES];
    self.mediaContainer = [UIView new];
    self.mediaContainer.backgroundColor = HXDemoTheme.surfaceColor;
    self.mediaContainer.layer.cornerRadius = 10;
    self.mediaContainer.clipsToBounds = YES;
    self.mediaRatio = data.width > 0 && data.height > 0 ? (CGFloat)data.width / data.height : 16.0 / 9.0;
    self.media = videoView ?: data.mediaView ?: [self imageForData:data];
    [self.mediaContainer addSubview:self.media];
    self.interaction = data.interactionContainerView;
    [HXDemoAdOrnaments installInteraction:self.interaction inView:self.mediaContainer];
    self.badge = [self badgeForData:data];
    self.compliance = [self.resources applicationInfoView:data.appInfo];
    for (UIView *view in @[self.brand, self.badge, self.headline, self.cta, self.mediaContainer, self.compliance, self.nativeCloseButton]) [self addSubview:view];
    self.clickableViews = @[self.media, self.headline, self.cta];
    if (self.interaction) self.clickableViews = [self.clickableViews arrayByAddingObject:self.interaction];
    [self preferredHeightForWidth:width];
    return self;
}
/// 更新合规页面的展示入口，继续使用当前素材。
- (void)updatePresenter:(UIViewController *)presenter { self.resources.presenter = presenter; }
/// SDK 图片和文字标识二选一，避免重复写“广告”。
- (UIView *)badgeForData:(HXNativeAdRenderData *)data {
    if (data.adLabelImage) {
        UIImageView *image = [[UIImageView alloc] initWithImage:data.adLabelImage];
        image.contentMode = UIViewContentModeScaleAspectFit;
        return image;
    }
    UILabel *label = [HXDemoTheme label:data.adLabel.length ? data.adLabel : @"广告" size:10 weight:UIFontWeightMedium];
    label.textColor = HXDemoTheme.secondaryTextColor;
    label.numberOfLines = 1;
    return label;
}
/// 异步图片使用共享下载器，不拉伸或裁掉素材文字。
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
/// 小图左置、标题和按钮右置，长合规信息在下方完整展开。
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width;
    if (width <= 0) return;
    BOOL hasBrand = self.brand.text.length > 0;
    self.brand.hidden = !hasBrand;
    CGFloat brandWidth = MAX(1, width - 66);
    CGFloat brandHeight = hasBrand ? [self.brand sizeThatFits:CGSizeMake(brandWidth, CGFLOAT_MAX)].height : 0;
    self.brand.frame = CGRectMake(12, 2, brandWidth, brandHeight);
    CGFloat badgeWidth = [HXDemoAdOrnaments badgeWidthForView:self.badge height:12 maximum:MIN(90, MAX(1, width - 66))];
    self.badge.frame = CGRectMake(12, hasBrand ? brandHeight + 4 : 12, badgeWidth, 12);
    self.nativeCloseButton.frame = CGRectMake(width - 46, 0, 44, 44);
    CGFloat top = MAX(36, hasBrand ? brandHeight + 20 : 36);
    CGFloat mediaWidth = MAX(1, (width - 36) * 0.48);
    CGFloat textX = 24 + mediaWidth;
    CGFloat textWidth = MAX(1, width - textX - 12);
    CGFloat titleHeight = [self.headline sizeThatFits:CGSizeMake(textWidth, CGFLOAT_MAX)].height;
    CGFloat titleInset = MAX(0, 44 - top);
    CGFloat rowHeight = MAX(68, titleHeight + 38 + titleInset);
    self.mediaContainer.frame = CGRectMake(12, top, mediaWidth, rowHeight);
    self.media.frame = self.mediaContainer.bounds;
    if (![self.media isKindOfClass:UIImageView.class]) {
        CGFloat ratio = isfinite(self.mediaRatio) && self.mediaRatio > 0 ? self.mediaRatio : 16.0 / 9.0;
        CGFloat mediaHeight = MIN(rowHeight, mediaWidth / ratio);
        CGFloat fittedWidth = mediaHeight * ratio;
        self.media.frame = CGRectMake((mediaWidth - fittedWidth) / 2, (rowHeight - mediaHeight) / 2, fittedWidth, mediaHeight);
    }
    [HXDemoAdOrnaments layoutInteraction:self.interaction inView:self.mediaContainer];
    self.headline.frame = CGRectMake(textX, top + titleInset, textWidth, titleHeight);
    self.cta.frame = CGRectMake(textX, top + rowHeight - 34, textWidth, 34);
    CGFloat bottom = top + rowHeight + 8;
    if (!self.compliance.hidden && self.compliance.text.length) {
        CGFloat height = [self.compliance sizeThatFits:CGSizeMake(width - 24, CGFLOAT_MAX)].height;
        self.compliance.frame = CGRectMake(12, bottom, width - 24, height);
        bottom += height + 12;
    }
    if (fabs(self.bounds.size.height - bottom) > 0.5) self.frame = CGRectMake(self.frame.origin.x, self.frame.origin.y, width, bottom);
}
/// 测量只改变当前卡片布局，不重新创建 SDK 组件。
- (CGFloat)preferredHeightForWidth:(CGFloat)width {
    if (!isfinite(width) || width <= 0) return 0;
    self.frame = CGRectMake(self.frame.origin.x, self.frame.origin.y, width, MAX(1, self.bounds.size.height));
    [self setNeedsLayout];
    [self layoutIfNeeded];
    return self.bounds.size.height;
}
/// 会话结束后停止下载和排队回调。
- (void)cancelImageRequests { [self.resources cancelImageRequests]; }
/// 不让下载任务延长素材生命周期。
- (void)dealloc { [_resources cancelImageRequests]; }
@end
