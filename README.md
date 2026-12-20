# JMComic3 Mod

简体中文 · [English](https://github.com/khxw/JMcomic3-flutter/blob/main/README-en.md)

> 本仓库是 JMComic3 Flutter 的**非官方修改分支**，与上游项目维护者无隶属关系。
> 当前修改版聚焦界面重做、下载与导出流程、存储权限、阅读性能和响应式布局。

Android 包标识为 `io.github.khxw.jmcomic3mod`。修改版使用独立包标识，可与上游
JMComic3 并存安装。

## 当前版本

**v1.8.229+358** · Android ARM64 · API 24+

- 最新发布：[GitHub Releases](https://github.com/khxw/JMcomic3-flutter/releases/latest)
- 完整更新记录：[CHANGELOG.md](https://github.com/khxw/JMcomic3-flutter/blob/main/CHANGELOG.md)
- 源码分支：[`main`](https://github.com/khxw/JMcomic3-flutter/tree/main)
- 软件许可证：[MIT](LICENSE.md)

### 本次更新

- 根目录加入上游相同的 MIT License，版权声明为 `Copyright (c) 2026 MrYu-G`。
- 应用内开源许可页新增“JMComic3 Mod · MIT”核心组件条目；同步更新 README、英文 README 和 REFERENCES 的许可证说明。

## 下载

| 文件 | 用途 |
| --- | --- |
| `JMComic3-Mod-v1.8.229-arm64-v8a-release.apk` | 适用于支持 ARM64 的 Android 设备 |
| `SHA256SUMS.txt` | 校验 APK 文件完整性 |

当前 Fork 只发布 **Android ARM64 APK**。本仓库没有为这个修改版提供 ARM32、
Windows 或 AAB 安装包。

升级前请备份书架、阅读记录和下载设置。

## 修改版特性

- 重做首页、搜索、个人中心、书架、下载详情、批量导出和设置页布局。
- 重做每周必看页面，采用固定三列等尺寸卡片和自动加载的无限流。
- 支持长按“加入书架”选择或新建书架分组。
- 使用响应式导航和更紧凑的信息层级，适配窄屏、大字体及明暗主题。
- 重做下载漫画卡片，统一显示下载状态、封面、百分比和图片数量。
- 下载任务创建成功后直接进入下载列表，并高亮刚创建的漫画任务。
- 支持章节选择、全选、清除、批量导出和导出结果状态反馈。
- 下载任务支持暂停、继续、断点续传和 1–8 线程，继续时跳过已有图片。
- 软件更新下载支持暂停、继续和取消；取消后会停止请求并清理临时文件。
- 安装更新前校验文件大小、SHA-256、包名、版本、路径和签名证书，任何一项不匹配都会拒绝安装。
- 支持自定义下载目录、存储权限申请、目录可写性检测和旧路径恢复。
- 阅读器统一为无限瀑布流与自由缩放瀑布流，滚动到章末自动接续下一章。
- 重做阅读页顶栏、底部翻页控制、章节列表和阅读设置面板。
- 支持可配置图片预加载，可选择前后双向或仅向后预加载。
- 首次引导页加入缓慢动态渐变、柔和光晕和精简布局。
- 搜索结果页返回时先回到搜索首页，再次返回才退出搜索。
- 漫画搜索：优化完整标题匹配，支持清理作者与语言标签、拆分常见分隔符、过滤模糊噪声并将精确标题置顶。
- 以图搜漫（测试）：支持从相册或文件选择图片，并根据封面或漫画截图查找作品。
- 漫画详情页获取与网页一致的上架日期，避免把最近更新时间显示成发布时间。
- 书架分组文件夹和漫画封面显示更新红点。
- 漫画超分暂时关闭，设置页和阅读页不再提供超分入口或调用本地推理。
- 阅读信息条：左下角显示章节进度、网络状态、电量百分比和当前时间。
- 新增应用内开源许可页面，支持组件搜索和完整许可证查看。
- 沿用上游 JMComic3 Flutter 的 MIT License，并在应用内开源许可页展示项目许可证。
- 统一全局输入框为 16px 圆角无描边样式，修复部分输入框和 DoH 自定义地址框变方的问题。
- 修复 DoH 工作模式保存后首次响应仍返回旧配置的问题，切换模式并保存一次即可生效。
- 漫画阅读页的阅读设置新增“信息条”开关，可随时关闭或恢复左下角阅读信息条。
- 新增搜索屏蔽词设置：支持每行或逗号分隔输入，按标题、作者、简介和分类标签过滤搜索结果，并隐藏匹配的搜索标签。
- 底部导航只保留一个滑动指示器，并优化页面切换动画。
- 首页更新提醒与独立更新页统一显示完整更新日志。
- 登录接口返回 404、HTML 或网络错误时自动切换 API 线路，全部线路不可用时只显示简短提示。
- API 与图片线路补充内置后备线路，动态线路列表支持并行拉取、缓存和异常切换。
- API 与图片线路测速会区分 DNS 失败、连接超时、TLS 错误和 HTTP 状态码，不再只显示笼统的“失败”。
- 新增 DoH：支持关闭、自动回退系统 DNS 和仅 DoH 三种模式，可使用阿里、腾讯、Cloudflare、Google 或自定义 HTTPS 服务。
- 修复登录会话失效导致无法阅读的问题，自动恢复登录并重试图片；恢复错误级运行日志。
- 优化亮暗主题切换，改为轻量背景过渡，减少掉帧。
- 全应用清理装饰性描边，页面、弹窗和详情页统一为无描边卡片；保留个人中心信息卡的必要分隔线。
- 漫画详情页信息区域增加卡片式背景。
- 所有页面切换统一为淡出淡入。
- 主页右上角菜单按钮增加与搜索框一致的圆角背景。
- 首页栏目返回空首屏时不再缓存空结果，并自动切换 API 线路重试，修复整页显示“暂无可用内容”的问题。
- 统一首页、书架和个人中心的底部滚动区域，内容可延伸至导航栏后方；三页使用一致的不透明深色圆角导航胶囊。
- 首页搜索栏和菜单按钮固定于顶部，下方内容可继续滚动并从其后经过。
- 亮色设置页保留功能卡片原底色，仅通过外层和内层轻阴影增强层次；折叠状态的卡片阴影进一步加深，保持无描边样式。
- 首页分类栏目最多同时加载 2 个请求，减少启动和快速滚动时的连接争抢。
- 重做关于页分区卡片布局，项目链接、应用信息和非官方声明使用独立分区卡片。
- 放大开源许可页的完整应用图标，解决图标内部字母过小的问题。
- 个人中心账号资料仅在启动时自动刷新一次，之后支持下拉刷新并限制为每 30 秒最多一次。
- 本地书架支持下拉刷新；更新检查通过 Rust 批量 API 提交，由后端最多并行查询 8 本漫画，每批最多 64 本。
- 进入书架后立即显示本地内容；刷新期间保留当前漫画列表，避免闪烁。
- 重做更新下载进度弹窗，显示目标版本、百分比、文件大小、线路和校验状态。
- 个人中心 Pro、设置和更新入口统一为紧凑分段按钮；关于页从设置页底部进入。
- 关于页展示应用信息、项目主页、上游作者仓库、开源许可和非官方分支声明。
- 保存实际可见页阅读进度，并在返回详情页后继续阅读。
- 支持封面与页图解码缓存控制、分页补全及阅读器资源释放。
- 修复阅读页图片加载失败图标异常放大的问题。
- 封面缓存自动限制为约 48 MB、最长保留 30 天，不影响下载漫画和阅读记录。
- 阅读页图片使用临时缓存，支持按日期统计和清理图片缓存。
- 首页、漫画详情和列表 API 缓存增加有效期与数量限制；清理缓存时同步删除磁盘响应缓存。
- 配置、历史和缓存文件使用可恢复的原子写入，降低进程异常退出导致数据损坏的风险。
- 支持主题、语言、字体、刷新率、网络线路和 WebDAV 设置。
- 启动时并行比较全部 API 与图片线路，在 800ms 窗口内选择最快线路，并并行预取首页内容。
- 后端初始化移出主线程，缓存清理改为异步执行；线路测速使用真实后端超时并只读取响应头。
- Rust v2 后端源码位于 `rust-backend/rust/`，与 Flutter 应用在同一仓库维护。

## 安装

1. 从 [最新 Release](https://github.com/khxw/JMcomic3-flutter/releases/latest)
   下载 ARM64 APK。
2. 下载 `SHA256SUMS.txt` 并校验 APK。
3. 允许文件管理器安装未知来源应用。
4. 升级前请备份书架、阅读记录和下载设置。

Windows PowerShell 校验示例：

```powershell
Get-FileHash .\JMComic3-Mod-v1.8.229-arm64-v8a-release.apk -Algorithm SHA256
```

当前 APK SHA-256：

```text
C67C10D6D2E57D1ED05F453B0C15BDBD560EFB5BB127542A722E4B3C15BED4EA
```

## 构建

构建环境与发布步骤见
[docs/BUILDING.md](https://github.com/khxw/JMcomic3-flutter/blob/main/docs/BUILDING.md)
和
[docs/RELEASING.md](https://github.com/khxw/JMcomic3-flutter/blob/main/docs/RELEASING.md)。

基本要求：

- Flutter 版本由
  [.fvmrc](https://github.com/khxw/JMcomic3-flutter/blob/main/.fvmrc) 固定。
- JDK 17 或更高版本。
- Android SDK 36 和 Android NDK `25.2.9519653`。
- Rust v2 后端源码位于 `rust-backend/rust/`，已验证的预构建 JNI 库位于
  `android/app/src/main/jniLibs/`。

常用命令：

```powershell
flutter pub get --enforce-lockfile
flutter analyze --no-pub --no-fatal-infos lib test integration_test test_driver
flutter test --no-pub
flutter build apk --release --no-pub --target-platform android-arm64 --split-per-abi
```

## 安全与隐私

- 登录信息、下载目录、阅读历史和 WebDAV 配置保存在应用本地或用户选择的目录中。
- 仓库不提交 keystore、`key.properties`、`android/local.properties`、APK 或构建缓存。
- 应用访问第三方服务，服务可用性和数据处理规则由对应服务提供方决定。
- 以图搜漫会将用户主动选择的图片发送至 `soutubot.moe` 进行识别；该服务不是本应用分发或控制的开源组件。
- 请只从本仓库 Release 页面下载 APK，避免使用来源不明的转载文件。

## 已知限制

- 封面缓存会自动清理，但当前界面没有单独显示封面缓存大小或只清理封面的按钮。

## 引用与声明

- [ComicSparks/jasmine](https://github.com/ComicSparks/jasmine)：阅读器结构、连续阅读、
  图库缩放和阅读进度交互参考，固定提交
  [`e514be1`](https://github.com/ComicSparks/jasmine/commit/e514be163ec39a6f9e0d2799580d132324e23470)。
- [hect0x7/JMComic-Crawler-Python](https://github.com/hect0x7/JMComic-Crawler-Python)：
  Rust 后端的移动端 API 协议、请求签名、登录与域名回退参考，不作为运行时依赖。
- [soutubot.moe](https://soutubot.moe/)：以图搜漫第三方识别服务。仅在用户主动使用时
  上传所选图片，服务和数据处理规则由该服务提供方决定。
- `zoomable_positioned_list` 1.1.0：连续阅读组件，许可证与本地补丁见
  [PATCHES.md](https://github.com/khxw/JMcomic3-flutter/blob/main/third_party/zoomable_positioned_list/PATCHES.md)。

完整来源范围见
[REFERENCES.md](https://github.com/khxw/JMcomic3-flutter/blob/main/REFERENCES.md)。
相关项目名称、代码和内容权利归各自作者所有。

## 使用约定

使用本项目前，请确认你已理解并同意以下约定：

- **合法使用**：仅将本项目用于所在地法律法规允许的用途，不得访问、下载、保存或传播违法内容。
- **内容权利**：本项目只提供程序修改和构建说明，不提供、托管或授权任何漫画、图片、评论或其他内容。相关内容权利归原作者、平台或相应权利人所有，下载和使用前应自行取得必要授权。
- **软件许可证**：本项目源代码沿用上游 JMComic3 Flutter 的 MIT License，版权声明为 `Copyright (c) 2026 MrYu-G`，详见 [LICENSE.md](LICENSE.md)。修改或再分发软件时应保留版权和许可声明。
- **内容与第三方组件**：MIT License 仅适用于本仓库提供的软件代码；漫画、图片、评论、模型、预编译运行库及其他第三方组件仍分别适用各自的权利声明和许可证。
- **软件分发**：请优先从本仓库 Releases 获取安装包并核对 SHA-256，不要使用来源不明的转载包。
- **无担保与责任**：软件按现状提供，不保证第三方服务持续可用、内容准确或兼容所有设备。使用者应自行承担使用、下载和分发行为产生的风险与责任，并遵守对应服务条款。
