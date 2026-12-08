#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// 弹窗操作的视觉级别。
typedef NS_ENUM(NSUInteger, HXDemoDialogActionStyle) {
    HXDemoDialogActionStyleNormal,
    HXDemoDialogActionStylePrimary,
    HXDemoDialogActionStyleDestructive
};

/// 弹窗操作，点击后先关闭弹窗再执行回调。
@interface HXDemoDialogAction : NSObject
/// 操作名称。
@property (nonatomic, copy, readonly) NSString *title;
/// 操作使用的视觉级别。
@property (nonatomic, readonly) HXDemoDialogActionStyle style;
/// 关闭完成后的操作。
@property (nonatomic, copy, readonly, nullable) void (^handler)(void);
/// 创建一个不可变操作项。
+ (instancetype)actionWithTitle:(NSString *)title style:(HXDemoDialogActionStyle)style handler:(nullable void (^)(void))handler;
@end

/// 全工程共用的白色卡片弹窗，不依赖系统 Alert 样式。
@interface HXDemoDialogViewController : UIViewController
/// 取消操作在弹窗退出后回调。
@property (nonatomic, copy, nullable) void (^onCancel)(void);
/// 退出完成并执行操作后通知页面恢复状态，不在这里再次弹窗。
@property (nonatomic, copy, nullable) void (^onDismiss)(void);
/// 输入键盘类型，默认使用 ASCII 键盘。
@property (nonatomic) UIKeyboardType keyboardType;
/// 菜单自动附带取消入口。
+ (instancetype)menuWithTitle:(NSString *)title message:(nullable NSString *)message actions:(NSArray<HXDemoDialogAction *> *)actions;
/// 确认框保留独立取消按钮，危险操作不自动执行。
+ (instancetype)confirmWithTitle:(NSString *)title message:(NSString *)message confirmTitle:(NSString *)confirmTitle destructive:(BOOL)destructive onConfirm:(nullable void (^)(void))onConfirm;
/// 校验返回 nil 表示通过，错误信息直接显示在输入框下方。
+ (instancetype)inputWithTitle:(NSString *)title message:(nullable NSString *)message initialValue:(nullable NSString *)value placeholder:(NSString *)placeholder confirmTitle:(NSString *)confirmTitle validator:(nullable NSString * _Nullable (^)(NSString *value))validator onSubmit:(void (^)(NSString *value))onSubmit;
/// 单按钮提示框。
+ (instancetype)messageWithTitle:(NSString *)title message:(NSString *)message;
/// 页面可见且没有其他弹层时展示。
- (void)presentFrom:(UIViewController *)presenter;
@end

NS_ASSUME_NONNULL_END
