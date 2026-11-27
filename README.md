# DTV Flutter（现代极简清透版）

基于原版 **DTV Mobile** 重构的 Flutter 客户端：采用 **类 Apple TV 现代极简清透视觉设计**，同时通过 Android `MethodChannel` / `EventChannel` / `PlatformView` **100% 复用原版 Kotlin 平台抓流、签名、弹幕、B站登录与局域网同步内核**，以及原生 **Media3 (ExoPlayer)** 播放引擎。

## 核心亮点

- **现代极简清透 UI**：大圆角 16:10 宽屏直播卡片、悬浮毛玻璃导航胶囊栏、焦点在播 Hero 轮播、丝滑微缩放交互与日夜双主题（跟随系统 / 浅色清透 / 深色影院）。
- **完整复用原版四大平台内核**：
  - **斗鱼**：分类 + 三级分区筛选、Rhino + CryptoJS 动态签名抓流、多线路/清晰度、实时弹幕
  - **虎牙**：分区列表、Tars 协议实时弹幕、多线路抓流
  - **抖音**：QuickJS (`webmssdk.js`) + Rhino (`sign.js`) + WebView Cookie 签名、HLS/FLV 切换、Protobuf 弹幕
  - **B站**：分区列表、原生 WebView 登录/Cookie 持久化、多画质线路、实时弹幕
- **原生 Media3 播放 + 完整弹幕体验**：
  - 全屏/横竖屏切换、画面自适应/铺满、左滑调亮度/右滑调音量手势 HUD、HLS 掉队自动恢复与 SNI 自动回退
  - 竖屏清透实时聊天流 + 横屏 60fps 轨道防重叠滚动弹幕（字号/透明度/显示区域/关键词屏蔽可调）
- **局域网同步**：完整复用 Ktor 本地 HTTP 服务 + mDNS 发现 + 二维码分享/原生 ZXing 扫码增量导入，与桌面端 DTV 与原版安卓端 100% 协议互通。

## 打包成 APK 的两种方式

### 方式一：GitHub Actions 云端一键打包（无需本机装环境）

项目已内置两份等价的自动构建工作流：
- 推送整个仓库：`dtv_mobile-main/.github/workflows/build-flutter-apk.yml`
- 仅推送 `dtv_flutter/` 为独立仓库：`dtv_flutter/.github/workflows/build-flutter-apk.yml`

步骤：
1. 在 GitHub 新建仓库并推送代码。
2. 打开仓库的 **Actions** → 选择 **Build DTV Flutter APK** → 点击 **Run workflow**（或推送后自动触发）。
3. 构建完成后在页面底部的 **Artifacts** 下载 `dtv-flutter-apks`（包含通用包 `app-release.apk` 与 `arm64-v8a` 分包）。

### 方式二：本机直接构建 APK

需要本机已安装 **Flutter 3.24+**、**JDK 17** 和 **Android SDK (API 35)**：

```powershell
powershell -ExecutionPolicy Bypass -File .\build_apk.ps1
# 或分架构小体积 APK：
powershell -ExecutionPolicy Bypass -File .\build_apk.ps1 -SplitPerAbi
```

> 如需使用正式签名，可将 `keystore.properties` 放置于 `dtv_flutter/android/keystore.properties`（字段同原项目 `androidApp/keystore.properties.example`）。未配置时将自动使用 debug 签名以便直接安装测试。
