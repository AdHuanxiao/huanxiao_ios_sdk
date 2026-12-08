#import "HXDemoFeedCardView.h"
#import "HXDemoFeedItem.h"
#import "HXDemoFeedArtwork.h"
#import "HXDemoAdContentResources.h"
#import "HXDemoTheme.h"
#import "HXDemoAdOrnaments.h"

@interface HXDemoFeedCardView ()
/// 普通内容的不可变数据。
@property (nonatomic, strong) HXDemoFeedItem *item;
/// 广告模式不显示虚构作者、点赞或收藏信息。
@property (nonatomic) BOOL advertisement;
/// 双列使用紧凑图文排版。
@property (nonatomic) BOOL compact;
/// 素材宽高比，缩放不改变原始比例。
@property (nonatomic) CGFloat aspectRatio;
/// 媒体容器统一管理圆角。
@property (nonatomic, strong) UIView *mediaContainer;
/// 普通图片或 SDK 媒体组件。
@property (nonatomic, strong) UIView *media;
/// 标题在两种数据模式中使用同一组件。
@property (nonatomic, strong) UILabel *headline;
/// 普通作者或真实广告主名称。
@property (nonatomic, strong) UILabel *ownerLabel;
/// 普通作者头像或真实应用图标。
@property (nonatomic, strong) UIImageView *avatar;
/// 普通内容的实际分类。
@property (nonatomic, strong) UILabel *categoryLabel;
/// SDK 完整广告标识，图片与文字二选一。
@property (nonatomic, strong) UIView *adBadge;
/// 普通内容的点赞按钮。
@property (nonatomic, strong) UIButton *likeButton;
/// 普通内容的收藏按钮。
@property (nonatomic, strong) UIButton *saveButton;
/// 广告的真实跳转文案。
@property (nonatomic, strong) UIButton *ctaButton;
/// SDK 交互组件，布局前加入本卡片。
@property (nonatomic, strong) HXInteractionContainerView *interaction;
/// 实际下载应用字段及合规链接。
@property (nonatomic, strong) UITextView *complianceView;
/// 合规信息与正文之间的分隔线。
@property (nonatomic, strong) UIView *complianceDivider;
/// 共用图片请求及合规页面代理。
@property (nonatomic, strong) HXDemoAdContentResources *resources;
/// 广告点击区域，与关闭和合规区域分离。
@property (nonatomic, copy, readwrite) NSArray<UIView *> *clickableViews;
/// 广告关闭交给 SDK，不复用普通收藏按钮。
@property (nonatomic, strong, readwrite) UIButton *nativeCloseButton;
@end

@implementation HXDemoFeedCardView

/// 普通内容与广告使用同一套卡片组件。
- (instancetype)initWithItem:(HXDemoFeedItem *)item compact:(BOOL)compact {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    _item = item;
    _compact = compact;
    _aspectRatio = isfinite(item.aspectRatio) && item.aspectRatio > 0 ? item.aspectRatio : 1;
    [self buildCard];
    self.headline.text = item.title;
    self.ownerLabel.text = item.author;
    self.categoryLabel.text = item.category;
    self.avatar.image = [HXDemoFeedArtwork avatarForSeed:item.avatarSeed size:32];
    UIImageView *cover = [[UIImageView alloc] initWithImage:[HXDemoFeedArtwork coverNamed:item.artworkName]];
    cover.contentMode = UIViewContentModeScaleAspectFill;
    cover.clipsToBounds = YES;
    [self installMedia:cover];
    [self buildOrdinaryActions];
    [self setLiked:NO saved:NO];
    return self;
}

/// 广告只展示 SDK 提供的真实信息，绑定仍由会话完成。
- (instancetype)initWithAdData:(HXNativeAdRenderData *)data width:(CGFloat)width videoView:(UIView *)videoView presenter:(UIViewController *)presenter compact:(BOOL)compact {
    self = [super initWithFrame:CGRectMake(0, 0, width, 1)];
    if (!self) return nil;
    _advertisement = YES;
    _compact = compact;
    _aspectRatio = data.width > 0 && data.height > 0 ? (CGFloat)data.width / data.height : 1.5;
    [self buildCard];
    self.resources.presenter = presenter;
    self.headline.text = data.title;
    self.ownerLabel.text = data.appInfo.name ?: @"";
    self.avatar.image = data.appIcon;
    self.avatar.hidden = !data.appIcon;
    if (!data.appIcon && data.appIconUrl.length) [self loadBrandIcon:data.appIconUrl];
    self.categoryLabel.hidden = YES;
    [self buildAdBadge:data];
    [self buildAdActions:data];
    UIView *media = videoView ?: data.mediaView;
    if (!media) media = [self imageForAdData:data];
    [self installMedia:media];
    self.clickableViews = @[self.media, self.headline, self.ctaButton];
    if (self.interaction) self.clickableViews = [self.clickableViews arrayByAddingObject:self.interaction];
    [self preferredHeightForWidth:width];
    return self;
}

/// 统一白色卡片、标题和作者样式，不重复建立两套 UI。
- (void)buildCard {
    self.backgroundColor = UIColor.whiteColor;
    self.layer.cornerRadius = 16;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.borderWidth = 0.5;
    self.layer.borderColor = [UIColor colorWithWhite:0.92 alpha:1].CGColor;
    self.clipsToBounds = YES;
    self.mediaContainer = [UIView new];
    self.mediaContainer.backgroundColor = HXDemoTheme.surfaceColor;
    self.mediaContainer.clipsToBounds = YES;
    self.headline = [HXDemoTheme label:@"" size:self.compact ? 14 : 19 weight:UIFontWeightSemibold];
    self.headline.numberOfLines = self.compact ? 2 : 0;
    self.ownerLabel = [HXDemoTheme label:@"" size:self.compact ? 11 : 14 weight:UIFontWeightMedium];
    self.ownerLabel.numberOfLines = 1;
    self.categoryLabel = [HXDemoTheme label:@"" size:11 weight:UIFontWeightRegular];
    self.categoryLabel.textColor = HXDemoTheme.secondaryTextColor;
    self.categoryLabel.numberOfLines = 1;
    self.avatar = [UIImageView new];
    self.avatar.contentMode = UIViewContentModeScaleAspectFit;
    self.avatar.clipsToBounds = YES;
    for (UIView *view in @[self.mediaContainer, self.headline, self.ownerLabel, self.categoryLabel, self.avatar]) [self addSubview:view];
    self.resources = [HXDemoAdContentResources new];
    self.clickableViews = @[];
    __weak typeof(self) weakSelf = self;
    self.resources.onImageError = ^(NSString *message) { if (weakSelf.onImageError) weakSelf.onImageError(message); };
}

/// 媒体组件属于当前广告，复用 cell 时只移动整张卡片。
- (void)installMedia:(UIView *)media {
    self.media = media;
    [self.mediaContainer insertSubview:media atIndex:0];
}

/// 普通内容的点赞、收藏由页面保存状态。
- (void)buildOrdinaryActions {
    self.likeButton = [HXDemoTheme iconButton:@"heart" accessibilityLabel:@"喜欢这篇内容"];
    self.likeButton.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    [self.likeButton setTitleColor:HXDemoTheme.secondaryTextColor forState:UIControlStateNormal];
    [self.likeButton addTarget:self action:@selector(likeTapped) forControlEvents:UIControlEventTouchUpInside];
    self.saveButton = [HXDemoTheme iconButton:@"bookmark" accessibilityLabel:@"收藏这篇内容"];
    self.saveButton.backgroundColor = [UIColor.whiteColor colorWithAlphaComponent:0.94];
    self.saveButton.layer.cornerRadius = 14;
    [self.saveButton addTarget:self action:@selector(saveTapped) forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:self.likeButton];
    [self addSubview:self.saveButton];
    for (UIView *target in @[self.mediaContainer, self.headline, self.ownerLabel]) {
        target.userInteractionEnabled = YES;
        [target addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(openTapped)]];
    }
}

/// 标识优先使用 SDK 完整图片，不叠加第二份“广告”文字。
- (void)buildAdBadge:(HXNativeAdRenderData *)data {
    if (data.adLabelImage) {
        UIImageView *image = [[UIImageView alloc] initWithImage:data.adLabelImage];
        image.contentMode = UIViewContentModeScaleAspectFit;
        self.adBadge = image;
    } else {
        UILabel *label = [HXDemoTheme label:data.adLabel.length ? data.adLabel : @"广告" size:10 weight:UIFontWeightMedium];
        label.textColor = HXDemoTheme.secondaryTextColor;
        label.numberOfLines = 1;
        self.adBadge = label;
    }
    [self addSubview:self.adBadge];
}

/// 广告操作与普通内容操作分开，不增加假点赞或假作者。
- (void)buildAdActions:(HXNativeAdRenderData *)data {
    self.nativeCloseButton = [self buildAdCloseButton];
    self.ctaButton = [HXDemoTheme button:data.ctaText.length ? data.ctaText : @"了解详情" compact:self.compact target:nil action:nil];
    if (!self.compact) self.ctaButton.layer.cornerRadius = 12;
    self.interaction = data.interactionContainerView;
    [self installInteractionOverlay];
    self.complianceView = [self.resources applicationInfoView:data.appInfo];
    self.complianceDivider = [UIView new];
    self.complianceDivider.backgroundColor = [UIColor colorWithWhite:0.92 alpha:1];
    for (UIView *view in @[self.nativeCloseButton, self.ctaButton, self.complianceView, self.complianceDivider]) [self addSubview:view];
}

/// 瀑布流缩小关闭图形，保留 44 点点击范围。
- (UIButton *)buildAdCloseButton {
    return [HXDemoAdOrnaments closeButtonCompact:self.compact];
}

/// 两种排版共用素材浮层，保留 SDK 原有动画和交互。
- (void)installInteractionOverlay {
    [HXDemoAdOrnaments installInteraction:self.interaction inView:self.mediaContainer];
}

/// 品牌图未缓存时按真实地址加载，不生成替代头像。
- (void)loadBrandIcon:(NSString *)address {
    __weak typeof(self) weakSelf = self;
    [self.resources loadImageAtURL:address completion:^(UIImage *image) {
        typeof(self) self = weakSelf;
        if (!self) return;
        self.avatar.hidden = NO;
        [HXDemoTheme transitionView:self.avatar changes:^{ self.avatar.image = image; }];
        [self setNeedsLayout];
        [self layoutIfNeeded];
    }];
}

/// 未缓存的主图异步加载，保持素材本身比例。
- (UIImageView *)imageForAdData:(HXNativeAdRenderData *)data {
    UIImageView *imageView = [[UIImageView alloc] initWithImage:data.images.firstObject];
    imageView.contentMode = UIViewContentModeScaleAspectFit;
    BOOL missingSize = data.width <= 0 || data.height <= 0;
    if (missingSize && imageView.image.size.height > 0) self.aspectRatio = imageView.image.size.width / imageView.image.size.height;
    if (imageView.image) return imageView;
    __weak typeof(self) weakSelf = self;
    __weak UIImageView *target = imageView;
    [self.resources loadImageAtURL:data.imageUrls.firstObject completion:^(UIImage *image) {
        typeof(self) self = weakSelf;
        if (!self) return;
        [HXDemoTheme transitionView:target changes:^{ target.image = image; }];
        if (missingSize && image.size.height > 0) {
            self.aspectRatio = image.size.width / image.size.height;
            [self setNeedsLayout];
            [self layoutIfNeeded];
            if (self.onContentChange) self.onContentChange();
        }
    }];
    return imageView;
}

/// 状态来自页面，卡片不自行修改内容模型。
- (void)setLiked:(BOOL)liked saved:(BOOL)saved {
    if (self.advertisement) return;
    UIImage *heart = [HXDemoFeedArtwork iconNamed:liked ? @"heart.fill" : @"heart" size:17 color:liked ? HXDemoTheme.accentColor : HXDemoTheme.secondaryTextColor];
    UIImage *bookmark = [HXDemoFeedArtwork iconNamed:saved ? @"bookmark.fill" : @"bookmark" size:19 color:saved ? HXDemoTheme.accentColor : HXDemoTheme.secondaryTextColor];
    NSUInteger count = self.item.likes + (liked ? 1 : 0);
    [self.likeButton setImage:heart forState:UIControlStateNormal];
    [self.likeButton setTitle:[NSString stringWithFormat:@" %lu", (unsigned long)count] forState:UIControlStateNormal];
    [self.saveButton setImage:bookmark forState:UIControlStateNormal];
    self.likeButton.accessibilityLabel = [NSString stringWithFormat:@"%@，%lu次喜欢", liked ? @"取消喜欢" : @"喜欢", (unsigned long)count];
    self.saveButton.accessibilityLabel = saved ? @"取消收藏" : @"收藏这篇内容";
}

/// 普通内容进入详情，广告不会走这个回调。
- (void)openTapped { if (!self.advertisement && self.onOpen) self.onOpen(); }
/// 普通点赞交给页面处理并回写状态。
- (void)likeTapped { if (!self.advertisement && self.onLike) self.onLike(); }
/// 普通收藏交给页面处理并回写状态。
- (void)saveTapped { if (!self.advertisement && self.onSave) self.onSave(); }

/// 列表与双列共用布局入口，只改变排版密度。
- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.bounds.size.width <= 0) return;
    CGFloat height = self.compact ? [self layoutCompact] : [self layoutList];
    self.media.frame = self.mediaContainer.bounds;
    [self layoutInteractionOverlay];
    if (fabs(height - self.frame.size.height) > 0.5) self.frame = CGRectMake(self.frame.origin.x, self.frame.origin.y, self.frame.size.width, height);
}

/// 单列采用作者栏、大图和完整标题。
- (CGFloat)layoutList {
    CGFloat width = self.bounds.size.width;
    [self layoutOwnerAt:CGPointMake(14, 12) width:MAX(1, width - 80) compact:NO];
    UIButton *corner = self.advertisement ? self.nativeCloseButton : self.saveButton;
    corner.frame = CGRectMake(width - 54, 8, 44, 44);
    CGFloat mediaWidth = MAX(1, width - 24);
    self.mediaContainer.layer.cornerRadius = 12;
    self.mediaContainer.frame = CGRectMake(12, 60, mediaWidth, mediaWidth / self.aspectRatio);
    CGFloat y = CGRectGetMaxY(self.mediaContainer.frame) + 14;
    CGFloat titleHeight = [self.headline sizeThatFits:CGSizeMake(width - 28, CGFLOAT_MAX)].height;
    self.headline.frame = CGRectMake(14, y, width - 28, titleHeight);
    y += titleHeight + 12;
    if (self.advertisement) y = [self layoutAdActionsAt:y inset:14 width:width - 28];
    else { self.likeButton.frame = CGRectMake(10, y, 88, 44); y += 44; }
    return y + 12;
}

/// 双列保留统一封面、两行标题和作者行，不让标题被交互挤窄。
- (CGFloat)layoutCompact {
    CGFloat width = self.bounds.size.width;
    self.mediaContainer.layer.cornerRadius = 0;
    self.mediaContainer.frame = CGRectMake(0, 0, width, width / self.aspectRatio);
    UIButton *corner = self.advertisement ? self.nativeCloseButton : self.saveButton;
    corner.frame = CGRectMake(width - 48, 4, 44, 44);
    CGFloat y = CGRectGetMaxY(self.mediaContainer.frame) + 10;
    CGFloat titleWidth = MAX(1, width - 20);
    CGFloat titleHeight = [self.headline sizeThatFits:CGSizeMake(titleWidth, CGFLOAT_MAX)].height;
    self.headline.frame = CGRectMake(10, y, titleWidth, titleHeight);
    y += titleHeight + 8;
    CGFloat ownerWidth = self.advertisement ? titleWidth : MAX(1, titleWidth - 52);
    [self layoutOwnerAt:CGPointMake(10, y) width:ownerWidth compact:YES];
    if (!self.advertisement) self.likeButton.frame = CGRectMake(width - 58, y - 6, 54, 44);
    y += 32;
    if (self.advertisement) y = [self layoutAdActionsAt:y + 4 inset:10 width:titleWidth];
    return y + 10;
}

/// 作者和广告品牌使用相同位置，未提供品牌时只显示广告标识。
- (void)layoutOwnerAt:(CGPoint)origin width:(CGFloat)width compact:(BOOL)compact {
    CGFloat avatarSize = compact ? 20 : 32;
    BOOL hasAvatar = self.avatar.image != nil;
    self.avatar.hidden = !hasAvatar;
    self.avatar.layer.cornerRadius = avatarSize / 2;
    self.avatar.frame = CGRectMake(origin.x, origin.y, avatarSize, avatarSize);
    CGFloat textX = origin.x + (hasAvatar ? avatarSize + 7 : 0);
    CGFloat textWidth = MAX(1, origin.x + width - textX);
    self.ownerLabel.hidden = !self.ownerLabel.text.length;
    if (compact && self.advertisement) {
        CGFloat badgeWidth = [self adBadgeWidthForHeight:16 maximum:MIN(48, textWidth)];
        self.ownerLabel.frame = CGRectMake(textX, origin.y, MAX(1, textWidth - badgeWidth - 5), 20);
        self.adBadge.frame = CGRectMake(origin.x + width - badgeWidth, origin.y + 2, badgeWidth, 16);
    } else {
        self.ownerLabel.frame = CGRectMake(textX, origin.y, textWidth, compact ? 20 : 19);
        self.categoryLabel.frame = CGRectMake(textX, origin.y + 20, textWidth, 14);
        if (self.advertisement) self.adBadge.frame = CGRectMake(textX, origin.y + (self.ownerLabel.hidden ? 7 : 20), [self adBadgeWidthForHeight:15 maximum:MIN(84, textWidth)], 15);
    }
    self.categoryLabel.hidden = self.advertisement || compact;
}

/// 标识按原图比例占宽，左边缘与品牌名对齐。
- (CGFloat)adBadgeWidthForHeight:(CGFloat)height maximum:(CGFloat)maximum {
    return [HXDemoAdOrnaments badgeWidthForView:self.adBadge height:height maximum:maximum];
}

/// 素材正中等比缩小整个组件，图标和动画一起缩放。
- (void)layoutInteractionOverlay {
    [HXDemoAdOrnaments layoutInteraction:self.interaction inView:self.mediaContainer];
}

/// 素材下方保留整行 CTA，不再为交互图标占位。
- (CGFloat)layoutAdActionsAt:(CGFloat)y inset:(CGFloat)inset width:(CGFloat)width {
    CGFloat buttonHeight = self.compact ? 34 : 50;
    self.ctaButton.frame = CGRectMake(inset, y, width, buttonHeight);
    y += buttonHeight;
    CGFloat infoHeight = self.complianceView.hidden ? 0 : [self.complianceView sizeThatFits:CGSizeMake(width, CGFLOAT_MAX)].height;
    self.complianceDivider.hidden = infoHeight <= 1;
    if (infoHeight > 1) {
        self.complianceDivider.frame = CGRectMake(inset, y + 12, width, 0.5);
        self.complianceView.frame = CGRectMake(inset, y + 22, width, infoHeight);
        y += infoHeight + 22;
    } else self.complianceView.frame = CGRectZero;
    return y;
}

/// 只测量现有卡片，不重新创建或绑定 SDK 组件。
- (CGFloat)preferredHeightForWidth:(CGFloat)width {
    if (!isfinite(width) || width <= 0) return 0;
    self.frame = CGRectMake(self.frame.origin.x, self.frame.origin.y, width, MAX(1, self.frame.size.height));
    [self setNeedsLayout];
    [self layoutIfNeeded];
    return self.bounds.size.height;
}

/// 广告结束后取消图片，不影响 SDK 已完成的统计。
- (void)cancelImageRequests { [self.resources cancelImageRequests]; }
/// 容器释放时不保留图片请求。
- (void)dealloc { [_resources cancelImageRequests]; }
@end
