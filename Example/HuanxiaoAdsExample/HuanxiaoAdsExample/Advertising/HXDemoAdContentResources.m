#import "HXDemoAdContentResources.h"
#import "HXDemoTheme.h"
#import <SafariServices/SafariServices.h>
#import <ImageIO/ImageIO.h>

/// 后台缩小解码，避免大图阻塞列表滚动。
static UIImage *HXDemoDecodeAdImage(NSData *bytes) {
    if (!bytes.length || bytes.length >= 25 * 1024 * 1024) return nil;
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)bytes, NULL);
    if (!source) return nil;
    NSDictionary *options = @{(id)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
        (id)kCGImageSourceThumbnailMaxPixelSize:@1600, (id)kCGImageSourceCreateThumbnailWithTransform:@YES};
    CGImageRef thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, (__bridge CFDictionaryRef)options);
    UIImage *image = thumbnail ? [UIImage imageWithCGImage:thumbnail] : nil;
    if (thumbnail) CGImageRelease(thumbnail);
    CFRelease(source);
    return image;
}

@interface HXDemoAdContentResources () <UITextViewDelegate>
/// 每个任务记录独立标识，支持主图和品牌图并行请求。
@property (nonatomic, copy) NSArray<NSDictionary *> *tasks;
/// 关闭后不再接受排队中的图片回调。
@property (nonatomic) BOOL stopped;
@end

@implementation HXDemoAdContentResources

/// 初始化为空任务集，不主动联网。
- (instancetype)init {
    self = [super init];
    if (self) _tasks = @[];
    return self;
}

/// 图片和合规信息仅允许网页地址。
- (BOOL)isWebURL:(NSURL *)url {
    return url.host.length > 0 && [@[@"https", @"http"] containsObject:url.scheme.lowercaseString];
}

/// 每张图只向其创建时的卡片回传，取消后丢弃结果。
- (void)loadImageAtURL:(NSString *)address completion:(void (^)(UIImage *))completion {
    NSURL *url = [NSURL URLWithString:address ?: @""];
    if (self.stopped || ![self isWebURL:url]) return;
    NSString *identifier = NSUUID.UUID.UUIDString;
    NSURLRequest *request = [NSURLRequest requestWithURL:url cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:15];
    __weak typeof(self) weakSelf = self;
    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:request completionHandler:^(NSData *bytes, NSURLResponse *response, NSError *error) {
        if (error.code == NSURLErrorCancelled) return;
        NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
        BOOL valid = !error && status >= 200 && status < 300;
        UIImage *image = valid ? HXDemoDecodeAdImage(bytes) : nil;
        NSString *message = error.localizedDescription ?: (valid ? @"图片素材无法解码" : [NSString stringWithFormat:@"图片请求失败，HTTP %ld", (long)status]);
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) self = weakSelf;
            if (!self || self.stopped) return;
            self.tasks = [self.tasks filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(id value, NSDictionary *bindings) {
                NSDictionary *entry = value;
                return ![entry[@"identifier"] isEqualToString:identifier];
            }]];
            if (image) completion(image);
            else if (self.onImageError) self.onImageError(message);
        });
    }];
    self.tasks = [self.tasks arrayByAddingObject:@{@"identifier":identifier, @"task":task}];
    [task resume];
}

/// 只显示服务端实际提供的应用字段。
- (NSArray<NSString *> *)applicationDetails:(HXNativeAdAppInfo *)info {
    NSArray *details = @[];
    NSArray *fields = @[@[@"版本", info.versionName ?: @""], @[@"开发者", info.developer ?: @""], @[@"适用年龄", info.ageLimit ?: @""]];
    for (NSArray *field in fields) {
        NSString *value = [field[1] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (value.length) details = [details arrayByAddingObject:[NSString stringWithFormat:@"%@：%@", field[0], value]];
    }
    if (info.sizeInKilobytes > 0) {
        NSString *size = info.sizeInKilobytes < 1024 ? [NSString stringWithFormat:@"大小 %lu KB", (unsigned long)info.sizeInKilobytes] : [NSString stringWithFormat:@"大小 %.1f MB", info.sizeInKilobytes / 1024.0];
        details = [details arrayByAddingObject:size];
    }
    return details;
}

/// 过滤无效协议，不把合规链接注册成广告点击。
- (NSArray<NSAttributedString *> *)applicationLinks:(HXNativeAdAppInfo *)info {
    NSArray *links = @[];
    NSArray *fields = @[@[@"权限说明", info.permissionUrl ?: @""], @[@"隐私协议", info.privacyUrl ?: @""], @[@"应用介绍", info.descriptionUrl ?: @""], @[@"备案信息", info.icpUrl ?: @""]];
    for (NSArray *field in fields) {
        NSURL *url = [NSURL URLWithString:field[1]];
        if (![self isWebURL:url]) continue;
        NSAttributedString *link = [[NSAttributedString alloc] initWithString:field[0] attributes:@{NSLinkAttributeName:url, NSFontAttributeName:[UIFont systemFontOfSize:12]}];
        links = [links arrayByAddingObject:link];
    }
    return links;
}

/// 只有名称时由品牌栏展示，其他有效信息单独组成合规区。
- (UITextView *)applicationInfoView:(HXNativeAdAppInfo *)info {
    UITextView *text = [UITextView new];
    text.editable = NO;
    text.scrollEnabled = NO;
    text.delegate = self;
    text.backgroundColor = UIColor.clearColor;
    text.textContainerInset = UIEdgeInsetsZero;
    text.textContainer.lineFragmentPadding = 0;
    NSArray *details = [self applicationDetails:info];
    NSArray<NSAttributedString *> *links = [self applicationLinks:info];
    NSString *name = [info.name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if ((details.count || links.count) && name.length) details = [@[name] arrayByAddingObjectsFromArray:details];
    NSString *description = [details componentsJoinedByString:@"\n"];
    NSMutableAttributedString *content = [[NSMutableAttributedString alloc] initWithString:description attributes:@{NSFontAttributeName:[UIFont systemFontOfSize:11], NSForegroundColorAttributeName:HXDemoTheme.secondaryTextColor}];
    for (NSAttributedString *link in links) {
        if (content.length) [content appendAttributedString:[[NSAttributedString alloc] initWithString:link == links.firstObject ? @"\n" : @"  "]];
        [content appendAttributedString:link];
    }
    text.attributedText = content;
    text.linkTextAttributes = @{NSForegroundColorAttributeName:HXDemoTheme.accentColor};
    text.hidden = content.length == 0;
    return text;
}

/// 合规链接从当前页面弹出，不触发广告点击逻辑。
- (BOOL)textView:(UITextView *)textView shouldInteractWithURL:(NSURL *)URL inRange:(NSRange)characterRange interaction:(UITextItemInteraction)interaction {
    if ([self isWebURL:URL] && self.presenter.view.window && !self.presenter.presentedViewController) {
        [self.presenter presentViewController:[[SFSafariViewController alloc] initWithURL:URL] animated:YES completion:nil];
    }
    return NO;
}

/// 终止全部图片任务，同时拦截已排队的完成回调。
- (void)cancelImageRequests {
    self.stopped = YES;
    for (NSDictionary *entry in self.tasks) [entry[@"task"] cancel];
    self.tasks = @[];
}

/// 释放时不再留有网络任务。
- (void)dealloc { for (NSDictionary *entry in _tasks) [entry[@"task"] cancel]; }
@end
