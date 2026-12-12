# Nexio 课程表 iOS 2.0.3

`ios-dev` 基于 [HaoZai000/NexioSchedule 的 v2.0.3-1212](https://github.com/HaoZai000/NexioSchedule/tree/v2.0.3-1212)。App 和 CourseWidget 共同使用 [Config.xcconfig](Configuration/Config.xcconfig) 中的版本号 2.0.3 和构建号 203。

## 从 1.7.4 升级

请先在旧版导出备份，保存到应用目录以外。新版会[升级本地数据库](../core/src/commonMain/sqldelight/com/haooz/chedule/data/db/2.sqm)，删除旧的导入标记和部分已弃用的设置。回退时请保留升级前的备份，避免让旧版直接打开已升级的数据库。

如需覆盖安装，请沿用原来的签名身份、应用标识和 App Group。先核对课程、周次、备注和小组件，再决定是否长期使用新版。

## 在 Apple Silicon Mac 上构建

准备 Xcode（本次使用 27.2）、JDK 25、Android SDK 37 和通过 rustup 安装的 Rust。Gradle 配置共享模块会用到 Android SDK。将 `JAVA_HOME`、`ANDROID_HOME` 指向对应目录，确保能通过 `$CARGO_HOME/bin/cargo` 或 `~/.cargo/bin/cargo` 找到 Cargo。

在仓库根目录执行以下命令。建议将两个版本放在不同的父目录中，旧版的同级依赖与 2.0.3 不兼容。

```bash
rustup target add aarch64-apple-ios aarch64-apple-ios-sim
bash iosApp/prepare-ios-deps.sh
```

[准备脚本](prepare-ios-deps.sh) 在仓库同级检出 `softglass` 0.1.7 和 `nexioui` 0.1.8，校验提交后应用补丁，对齐 Kotlin 2.4.21 和背景效果接口。脚本可以重复执行，遇到不匹配的版本或其他本地修改会停止。Gradle 会在生成 Kotlin 绑定前编译对应平台的 Rust 静态库。

### 真机 Release 包

```bash
xcodebuild -project iosApp/iosApp.xcodeproj -scheme iosApp \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath iosApp/DerivedData ARCHS=arm64 \
  CODE_SIGNING_ALLOWED=NO ENABLE_USER_SCRIPT_SANDBOXING=NO build

(
  set -eu
  stage="$(mktemp -d)"
  trap 'rm -rf -- "$stage"' EXIT
  mkdir "$stage/Payload"
  ditto iosApp/DerivedData/Build/Products/Release-iphoneos/NexioSchedule.app \
    "$stage/Payload/NexioSchedule.app"
  ditto -c -k --keepParent "$stage/Payload" \
    iosApp/DerivedData/NexioSchedule-v2.0.3-Release-iOS-unsigned.ipa
)
```

生成的 IPA 未签名。安装前须签名主应用和内嵌的 CourseWidget。用 Xcode 直接运行时，请为两个目标配置自己的团队、对应的 Bundle ID 和共享的 App Group。共享容器标识需要与代码中的配置一致，小组件依赖它读取课表。

### 模拟器与回归测试

```bash
xcodebuild -project iosApp/iosApp.xcodeproj -scheme iosApp \
  -configuration Debug -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath iosApp/DerivedData ARCHS=arm64 \
  CODE_SIGNING_ALLOWED=NO ENABLE_USER_SCRIPT_SANDBOXING=NO build
./gradlew -Pnexio.ios=true :ui-shared:jvmTest --tests '*HyperOSShaderCompileTest' checkKmpPurity
# 启动一个 iOS 模拟器后运行
bash iosApp/Tests/run-desktop-widget-checks.sh
./gradlew -Pnexio.ios=true :core:iosSimulatorArm64Test --tests '*IosSqlStorageTest*'
```

首次启动可检查欢迎页的渐变、字标和转场。日常使用重点检查连续切换「今日」「课程表」「设置」和打开「更多」菜单。真机流畅度请用 Release 包判断。

## 性能与验证范围

- 1.7.4 Release 在 iPhone 17 Pro Max（iOS 27.2.1）上的反馈为日常交互较 Debug 流畅，首次引导仍有明显卡顿。
- 2.0.3 使用新版引导页。本分支在 iOS 对全分辨率光场做单次采样，保留渐变抖动和后处理。原生标签只在重建时读取标题，切换视图时同步更新菜单勾选。
- 在 iPhone 17 Pro Max 模拟器（iOS 27.2）上，用 2.0.3 覆盖安装 1.7.4 后成功启动并显示新版引导页。对比升级前后的测试数据，60 门课、540 条周次、60 条周备注，以及课表、作息和分组共六张表内容一致。
- 30 项小组件检查、5 项 iOS 存储测试、引导页着色器编译与 `checkKmpPurity` 均已通过。文件数据库启动时可能出现外键未开启的日志，事务外的查询读到的是独立读连接的状态。[写连接测试](../core/src/iosTest/kotlin/com/haooz/chedule/data/IosSqlStorageTest.kt) 已验证事务内外键开启，删除测试课表后没有孤立记录。
- 2.0.3 的真机帧率和安装升级体验待验证，旧版的实测结果不能直接用于新版。
