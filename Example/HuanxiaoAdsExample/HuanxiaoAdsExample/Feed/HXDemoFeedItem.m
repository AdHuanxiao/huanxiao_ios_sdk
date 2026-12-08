#import "HXDemoFeedItem.h"

@interface HXDemoFeedItem ()
/// 固定数据行转为只读内容对象。
- (instancetype)initWithRow:(NSArray *)row;
@end

@implementation HXDemoFeedItem

/// 所有字段复制后保存，列表和详情共用同一份内容。
- (instancetype)initWithRow:(NSArray *)row {
    self = [super init];
    if (self) {
        _identifier = [row[0] copy];
        _title = [row[1] copy];
        _summary = [row[2] copy];
        _author = [row[3] copy];
        _category = [row[4] copy];
        _likes = [row[5] unsignedIntegerValue];
        _artworkName = [row[6] copy];
        _aspectRatio = [row[7] doubleValue];
        _avatarSeed = [row[8] unsignedIntegerValue];
    }
    return self;
}

/// 推荐包含全部内容，其他选项对应固定分类。
+ (NSArray<NSString *> *)categories {
    return @[@"推荐", @"咖啡", @"探店", @"好物", @"户外", @"书店", @"美食"];
}

/// 分页数量统一提供，页面不再维护另一份常量。
+ (NSUInteger)pageSize { return 10; }

/// 兼容不带搜索条件的调用方式。
+ (NSArray<HXDemoFeedItem *> *)itemsForPage:(NSUInteger)page category:(NSString *)category {
    return [self itemsForPage:page category:category query:nil];
}

/// 先筛选固定目录，再由模板和序号生成跨页独立的内容。
+ (NSArray<HXDemoFeedItem *> *)itemsForPage:(NSUInteger)page category:(NSString *)category query:(NSString *)query {
    if ((category && ![category isKindOfClass:NSString.class]) || (query && ![query isKindOfClass:NSString.class])) return @[];
    NSUInteger pageSize = self.pageSize;
    if (page > (NSUIntegerMax - (pageSize - 1)) / pageSize) return @[];
    NSString *selected = [category stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSString *keyword = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    BOOL all = !selected.length || [@[@"推荐", @"全部"] containsObject:selected];
    NSArray<HXDemoFeedItem *> *filtered = @[];
    for (HXDemoFeedItem *item in self.allItems) {
        if (!all && ![item.category isEqualToString:selected]) continue;
        NSString *searchable = [NSString stringWithFormat:@"%@ %@ %@ %@", item.title, item.summary, item.author, item.category];
        if (!keyword.length || [searchable localizedCaseInsensitiveContainsString:keyword]) filtered = [filtered arrayByAddingObject:item];
    }
    if (!filtered.count) return @[];
    NSArray *pageItems = @[];
    for (NSUInteger offset = 0; offset < pageSize; offset++) {
        NSUInteger position = page * pageSize + offset;
        HXDemoFeedItem *template = filtered[position % filtered.count];
        pageItems = [pageItems arrayByAddingObject:[self itemFromTemplate:template variant:position / filtered.count]];
    }
    return pageItems;
}

/// 标识只包含模板与变体序号，不依赖分类、搜索词或页面位置。
+ (HXDemoFeedItem *)itemForIdentifier:(NSString *)identifier {
    if (![identifier isKindOfClass:NSString.class] || identifier.length > 31) return nil;
    NSArray<NSString *> *parts = [identifier componentsSeparatedByString:@"-v"];
    if (parts.count > 2) return nil;
    HXDemoFeedItem *template = nil;
    for (HXDemoFeedItem *item in self.allItems) if ([item.identifier isEqualToString:parts.firstObject]) { template = item; break; }
    if (!template) return nil;
    if (parts.count == 1) return template;
    NSString *number = parts.lastObject;
    if (!number.length || [number hasPrefix:@"0"]) return nil;
    NSUInteger variant = 0;
    for (NSUInteger index = 0; index < number.length; index++) {
        unichar digit = [number characterAtIndex:index];
        if (digit < '0' || digit > '9' || variant > (NSUIntegerMax - (digit - '0')) / 10) return nil;
        variant = variant * 10 + digit - '0';
    }
    return [self itemFromTemplate:template variant:variant];
}

/// 变体使用固定文案组合，刷新和收藏还原始终得到相同内容。
+ (HXDemoFeedItem *)itemFromTemplate:(HXDemoFeedItem *)template variant:(NSUInteger)variant {
    if (!variant) return template;
    NSUInteger templateIndex = [self.allItems indexOfObjectIdenticalTo:template];
    NSArray<NSString *> *titles = [self titlesForCategory:template.category];
    NSArray<NSString *> *notes = [self notesForCategory:template.category];
    NSArray<NSString *> *authors = @[@"小满的生活手记", @"阿寻在城里", @"周末不赶路", @"一颗小番茄", @"林同学", @"橙子日记", @"叶子慢慢走", @"许愿有晴天", @"七月的口袋", @"木木和她的杯子", @"路过的阿禾", @"向晚的相册", @"江边的小鱼", @"山茶来信", @"小岛观察员", @"晴天收集站"];
    NSUInteger authorIndex = (variant % authors.count + templateIndex * 3) % authors.count;
    NSString *title = titles[(variant % titles.count + templateIndex) % titles.count];
    NSString *note = notes[(variant % notes.count + templateIndex) % notes.count];
    NSString *summary = [NSString stringWithFormat:@"%@\n\n%@", note, template.summary];
    NSString *identifier = [NSString stringWithFormat:@"%@-v%lu", template.identifier, (unsigned long)variant];
    NSUInteger likes = (template.likes + (variant % 997) * 17 + templateIndex * 31) % 1800 + 36;
    NSArray<NSNumber *> *ratios = @[@0.75, @0.8, @1.0, @1.333333];
    NSNumber *ratio = ratios[(variant % ratios.count + templateIndex) % ratios.count];
    NSArray *row = @[identifier, title, summary, authors[authorIndex], template.category, @(likes), template.artworkName, ratio, @(110 + authorIndex * 7)];
    return [[self alloc] initWithRow:row];
}

/// 各主题准备独立标题，持续浏览时不只重复原来的十八篇。
+ (NSArray<NSString *> *)titlesForCategory:(NSString *)category {
    NSDictionary *titles = @{
        @"咖啡": @[@"午休的一小时，刚好够喝完一杯咖啡", @"这杯燕麦拿铁，想带给每个早起的人", @"把电脑留在家里，来店里坐一会儿", @"咖啡和烤面包，是今天的小小仪式", @"窗边空出来的位置，被我等到了", @"下雨天的咖啡店，比平时更想多待一会"],
        @"探店": @[@"地铁出来走五分钟，发现一家小店", @"街角这扇木门后面，藏着一个小院子", @"陪朋友探店，最后记住的是店里的花", @"这条小巷值得慢慢走，别急着去下一站", @"没有大招牌的小店，反而让我停了很久", @"两个人约会，选个能好好说话的地方"],
        @"好物": @[@"最近用得最多的好物，都在这张桌子上", @"不到一平方米，也能有舒服的阅读角", @"给房间换个心情，从一束花开始", @"真正留下来的，是每天都用得上的东西", @"周末收拾书桌，找回一点生活的秩序", @"小小的日用品，也值得认真挑选"],
        @"户外": @[@"这条沿河路线，适合第一次周末骑行", @"不用翻山越岭，出门就能遇到好风景", @"傍晚多走两公里，看见今天最后的阳光", @"带上水杯和相机，去附近找一片绿色", @"周末的目的地，是一张河边的长椅", @"不赶速度的一次骑行，反而记住了很多细节"],
        @"书店": @[@"今天的书店清单，从一本随笔开始", @"城市里安静的角落，我想推荐这间书店", @"不买书也可以，坐下来翻几页吧", @"旧书页里的小惊喜，值得慢慢发现", @"这周想读的书，都装进了帆布袋", @"给手机放个假，去书架之间走一走"],
        @"美食": @[@"十分钟准备好，一人食也可以很认真", @"今天的早午餐，就用冰箱里这些食材", @"酸面包配番茄，简单但真的吃不腻", @"周末在家做饭，先从一份轻松的早餐开始", @"不用复杂摆盘，一顿舒服的饭就很好", @"把午饭做好一点，下午也有了好心情"]
    };
    return titles[category];
}

/// 正文补充不同的体验细节，保持真实内容社区的阅读节奏。
+ (NSArray<NSString *> *)notesForCategory:(NSString *)category {
    NSDictionary *notes = @{
        @"咖啡": @[@"这次试了店员推荐的浅烘豆子，热的时候有一点果香，放凉以后更柔和。座位靠近窗边，不插电也能安心坐一会儿。", @"特意避开了午后的高峰，带着一本没看完的书过来。喜欢这种不用拍很多照片，也能过得很舒服的地方。", @"和朋友各点了一杯不同的咖啡，边喝边交换最近的小事。出门前顺手买了块面包，回家的路上也有了期待。"],
        @"探店": @[@"第一次来建议先在附近走走，门口的绿植和街边的小摊也很值得停下来。店里座位不多，错开饭点会更自在。", @"没有安排紧凑的路线，只把这里当作散步的中间一站。喜欢的角落坐一会儿，再慢慢往下一条街走。", @"和老板聊了几句才知道，这里的摆设大多是慢慢收集来的。比起整齐的打卡照片，我更喜欢这些生活留下的细节。"],
        @"好物": @[@"这次先把桌面清空，再把真正每天使用的东西一件件放回来。空出的地方不急着填满，留白本身就让人放松。", @"选东西时更在意拿在手里的感觉，还有清洗和收纳是否方便。用了几周后留下的，才算适合自己的好物。", @"没有买很多新东西，只是换了摆放的位置和一小束花。晚上开灯的时候，房间已经有了不一样的心情。"],
        @"户外": @[@"路线选在熟悉的河边，路面平整，走累了随时能找到地方休息。水和薄外套就够了，不需要把一次出门准备得太复杂。", @"今天没有给自己设定公里数，遇见喜欢的光就停一会儿。穿过桥下时风很凉，回程还顺路买了晚饭的食材。", @"傍晚出发，避开正午最热的那段时间。遇到人多的地方慢下来，安全地享受风景比完成记录更重要。"],
        @"书店": @[@"这回从店员的小书单里挑了两本，先翻目录，再找一段感兴趣的文字。没急着决定要不要买，读书也可以没有任务。", @"喜欢店里的自然光和安静的椅子。看累了就抬头看看窗外，一小时很快过去，却比不停刷手机更踏实。", @"包里原本还有一本旧书，坐下后两本交替着看。遇到喜欢的句子记在本子上，留给下一次散步时慢慢想。"],
        @"美食": @[@"食材尽量用家里现有的，面包回烤一下，蔬菜洗净沥干，最后再调味。准备过程简单，吃完也不用面对一大堆锅碗。", @"这顿饭没有照着严格的食谱做，只记住喜欢的口感。酸、甜和一点点咸味搭在一起，普通食材也能吃得很满足。", @"把要用的东西提前摆出来，十来分钟就能坐下吃饭。给自己倒杯水，慢一点吃，周末的仪式感其实很简单。"]
    };
    return notes[category];
}

/// 三组固定内容只创建一次，返回的对象均不可变。
+ (NSArray<HXDemoFeedItem *> *)allItems {
    static NSArray<HXDemoFeedItem *> *items;
    static dispatch_once_t onceToken;
    // 数据只来自本地常量，不请求网络。
    dispatch_once(&onceToken, ^{
        NSArray *rows = [[self.firstCatalogRows arrayByAddingObjectsFromArray:self.secondCatalogRows] arrayByAddingObjectsFromArray:self.thirdCatalogRows];
        NSArray *snapshot = @[];
        for (NSArray *row in rows) snapshot = [snapshot arrayByAddingObject:[[self alloc] initWithRow:row]];
        items = snapshot;
    });
    return items;
}

/// 目录首组覆盖六个主题，封面互不重复。
+ (NSArray<NSArray *> *)firstCatalogRows {
    return @[
        @[@"daily-001", @"把周六早上，留给窗边这杯拿铁", @"路过这家小店好几次，今天终于坐到了窗边。拿铁是柔和的坚果味，可颂掰开会掉一桌碎屑，刚好适合一个不用赶时间的早上。\n\n这里的座位不多，我更喜欢九点左右来。带一本薄书，等树影慢慢从杯子移到桌面。", @"阿宁的慢生活", @"咖啡", @328, @"HXFeedCoffee", @0.8, @11],
        @[@"daily-002", @"转进小巷，遇见一间会卖花的咖啡店", @"店门口没有醒目的招牌，几盆绿植和一辆旧自行车倒很容易让人停下来。里面一半做咖啡，一半摆着当天刚到的花。\n\n我挑了两支小花，坐在门边等朋友。比起专程打卡，更适合散步时顺路进来歇一会儿。", @"小鹿在路上", @"探店", @216, @"HXFeedShop", @0.8, @23],
        @[@"daily-003", @"桌面少放一点，留下每天都想用的东西", @"最近把书桌重新收拾了一遍。最后留下的，是一盏暖光台灯、用了很久的蓝色杯子，还有写起来顺手的本子。\n\n整理时先把所有东西拿走，再一件件放回来，比买更多收纳盒有效。空出来的那一块桌面，晚上可以安心写几行字。", @"陈一一", @"好物", @584, @"HXFeedObjects", @0.75, @37],
        @[@"daily-004", @"沿着河骑一段，不用设定终点", @"早上出门的时候，沿河步道还很安静。骑得慢一点，可以看到水面上的光，也能闻到树叶晒暖后的气味。\n\n这次只带了水和一小袋面包，走累了就在长椅上坐下。遇到人多的路段下车推行，周末没有必要赶路。", @"阿川", @"户外", @471, @"HXFeedRide", @1.333333, @42],
        @[@"daily-005", @"这间小书店，让我放下了手机", @"本来只打算躲一阵太阳，结果在靠窗的位置看完了半本随笔。书架不高，选书也不多，但每一层都让人想翻翻。\n\n离开时带走一本关于散步的书。书店的好处大概就是，让没有计划的一小时也过得很具体。", @"纸间漫游", @"书店", @192, @"HXFeedBooks", @0.8, @58],
        @[@"daily-006", @"番茄酸面包，是今天的快乐来源", @"面包烤到边缘微脆，抹一层软奶酪，再铺上成熟的番茄。最后加一点橄榄油和黑胡椒，十分钟就能坐下来吃。\n\n旁边配了酸奶和一杯柠檬气泡水。不用摆得很整齐，周末早餐有一点随意才舒服。", @"桃子的厨房", @"美食", @763, @"HXFeedMeal", @1.0, @63]
    ];
}

/// 目录第二组补充居家与周末出门的具体灵感。
+ (NSArray<NSArray *> *)secondCatalogRows {
    return @[
        @[@"daily-007", @"一只旧玻璃瓶，也能装下春天", @"花市买回来的小花没有特别修剪，长短错开插进玻璃瓶就很好看。花头留在不同的高度，反而更像刚从花园带回来。\n\n每天换一次水，顺手剪掉一点根部。把它放在吃早饭能看见的位置，比放在角落更值得。", @"林间来信", @"好物", @408, @"HXFeedFlowers", @0.8, @75],
        @[@"daily-008", @"藏在楼上的小露台，适合发呆一下午", @"走过一段窄楼梯，才发现屋顶上有这么安静的角落。两张藤椅、几盆迷迭香，远处还能看见老房子的瓦片。\n\n下午的阳光比较柔和，我点了冰茶，什么也没做。好天气的时候，坐在户外已经是一件完整的事。", @"小鹿在路上", @"探店", @351, @"HXFeedTerrace", @1.333333, @23],
        @[@"daily-009", @"一个人喝咖啡，也有自己的固定座位", @"我总选离窗户最近的位置，先喝两口咖啡，再打开带来的本子。店里偶尔有人聊天，反而让人觉得很自在。\n\n不一定要完成什么，有时候只写下这周吃到的好东西。等杯子见底，再慢慢走回家。", @"阿宁的慢生活", @"咖啡", @267, @"HXFeedCoffee", @1.0, @11],
        @[@"daily-010", @"周末书单：给忙了一周的脑袋放个假", @"这次没有按计划找书，而是从书店的小桌上随手拿了几本。一本摄影集、一本短篇，再加一本讲植物的旧书。\n\n读得慢也没关系。遇到喜欢的一页就停下来，看完后再把书放回去，留一点好奇心给下次。", @"纸间漫游", @"书店", @145, @"HXFeedBooks", @0.75, @58],
        @[@"daily-011", @"在家吃早午餐，不用准备一整桌", @"冰箱里剩下的番茄和生菜，刚好够做两份开放三明治。酸奶装进小碗，撒几颗坚果，就有了很像样的一餐。\n\n吃完还来得及散步。比起把厨房弄得很忙，我更喜欢这种食材不多、收拾起来也轻松的周末。", @"桃子的厨房", @"美食", @526, @"HXFeedMeal", @0.9, @63],
        @[@"daily-012", @"下班后多绕一站路，看看河边的光", @"把原本坐车的一段路换成慢慢走，才发现天色每天都不一样。河面有时是蓝灰色，有时像铺开了一层金色的纸。\n\n出门前把耳机收好，听听脚步和树叶的声音。半小时不长，却足够把工作的节奏留在身后。", @"阿川", @"户外", @303, @"HXFeedRide", @1.1, @42]
    ];
}

/// 目录第三组沿用生活照片，内容与标识保持独立。
+ (NSArray<NSArray *> *)thirdCatalogRows {
    return @[
        @[@"daily-013", @"用了半年，还是最喜欢这只蓝色杯子", @"买杯子时在店里拿起又放下，最后选了最朴素的一只。杯壁稍厚，手指刚好能稳稳穿过杯柄，热咖啡也不会烫手。\n\n颜色在不同光线里有一点变化。现在它每天都在桌上，装咖啡、热茶，偶尔也用来盛一小把洗好的葡萄。", @"陈一一", @"好物", @437, @"HXFeedObjects", @0.9, @37],
        @[@"daily-014", @"不追着地图走，街角也有新发现", @"和朋友约好沿着小路随便走走，看到喜欢的店就停一下。门口的花、旧木门上的纹理，都比导航上的小红点更有意思。\n\n逛累了在附近买一杯咖啡。没有一定要完成的路线，回头看照片时，反而记得每一个转弯。", @"白日散步", @"探店", @284, @"HXFeedShop", @0.75, @86],
        @[@"daily-015", @"天气好的日子，把下午茶搬到室外", @"露台上的桌子很小，放下一杯冰茶和一本书就刚好。风吹过来的时候，旁边的迷迭香会有淡淡的味道。\n\n这次选了不加糖的茶，慢慢喝到冰块融化。准备回去时才发现，太阳已经从椅背挪到了脚边。", @"林间来信", @"咖啡", @198, @"HXFeedTerrace", @1.0, @75],
        @[@"daily-016", @"给自己留一个能安静翻书的角落", @"喜欢这间书店，不只是因为书，也因为那个靠窗的旧椅子。光从树叶间落进来，连书页的颜色都变得柔和。\n\n回家以后挪了挪家具，也给自己留了一盏灯和一把椅子。不需要很大，能把正在读的书放在手边就够了。", @"陆小满", @"书店", @332, @"HXFeedBooks", @1.0, @92],
        @[@"daily-017", @"有番茄和面包，午饭就不用太复杂", @"最近很喜欢这种简单的搭配：酸面包烤热，番茄切成小块，拌一点盐和橄榄油。连盘子里剩下的汁水都可以用面包蘸着吃。\n\n如果还有一点奶酪就更好，没有也不影响。把饭好好吃完，再给自己留十分钟晒太阳。", @"桃子的厨房", @"美食", @615, @"HXFeedMeal", @1.15, @63],
        @[@"daily-018", @"轻装出门，周末不必走得很远", @"只带水杯、薄外套和相机，沿着熟悉的河边骑了一个来回。路还是那条路，但每次停下来的地方都不同。\n\n今天在桥边看了很久的水鸟。回程顺手买了晚饭用的菜，一趟短短的出门，就把周末过得很充实。", @"白日散步", @"户外", @249, @"HXFeedRide", @1.333333, @86]
    ];
}
@end
