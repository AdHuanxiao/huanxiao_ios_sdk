# HuanxiaoSDK 本地导入

将完整目录放在项目旁，保留 `HuanxiaoSDK.podspec`、`LICENSE` 和 `HuanxiaoSDK/` 的相对位置。在项目的 Podfile 中添加以下配置，并按实际目录修改 `:path`：

```ruby
platform :ios, '13.0'
use_frameworks! :linkage => :static
pod 'HuanxiaoSDK', :path => '../huanxiao_ios_sdk'
# pod 'HuanxiaoSDK/TakuAdapterSDK', :path => '../huanxiao_ios_sdk'
# pod 'HuanxiaoSDK/GromoreAdapterSDK', :path => '../huanxiao_ios_sdk'
# pod 'HuanxiaoSDK/AwmAdapterSDK', :path => '../huanxiao_ios_sdk'
# pod 'HuanxiaoSDK/HemuAdapterSDK', :path => '../huanxiao_ios_sdk'
```

按需取消对应适配器的注释，所有 HuanxiaoSDK 组件使用同一个本地目录。执行 `pod install` 后打开项目的 `.xcworkspace`。适配器所需的第三方 SDK 由 CocoaPods 安装，本包不限制其版本。

## Objective-C 示例

进入 `Example` 目录执行 `pod install`，打开 `HuanxiaoAdsExample.xcworkspace`，选择 `HuanxiaoAdsExample` scheme。真机运行时设置自己的签名团队，并使用自己的测试广告位。
