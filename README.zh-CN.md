## About
[![Telegram](https://img.shields.io/badge/Join%20our%20Telegram-blue?logo=telegram)](https://t.me/dylib_dobby_hook_chat)

[English](./README.md) | [中文](./README.zh-CN.md)


该项目是一个 macOS/IOS dylib 项目，旨在通过 Hook 对软件进行辅助增强。

开发环境:

- macOS (关闭 SIP & 允许任何来源；动态/进程注入必须关闭 SIP)
- Xcode 15.2+ 或 Command Line Tools + CMake 3.24+ + Ninja
- Hopper | IDA

目录结构 :

1. dylib_dobby_hook: 源码
2. libs: 项目依赖的库
   - [tinyhook](https://github.com/Antibioticss/tinyhook)
3. release: build 后的成品库
4. script:
    - auto_hack.sh: 交互式一键注入脚本（`cd script && bash auto_hack.sh`）
    - auto_hack.py / auto_hack.swift: 脚本实现（优先使用 Python 3 版本）
    - apps.json: App 注入配置
5. tools: 
    - insert_dylib: 开源静态注入工具
    - dynamic_inject: 动态注入工具 [SIP OFF]
    - process_inject: 进程注入工具 [测试版][SIP OFF]

## Feat

1. 跨平台 [intel/apple] HOOK
2. Xcode|Clion|VSCode 集成开发调试环境
3. 特征码搜索

查看受支持应用程序的完整列表 [here](./supported-apps.md).

## Usage

[download latest release](https://github.com/marlkiller/dylib_dobby_hook/releases/download/latest/dylib_dobby_hook.tar.gz)

```shell
tar -xzvf dylib_dobby_hook.tar.gz
cd script
bash auto_hack.sh
```

> **注意：** 静态注入前请先备份目标 App。脚本会逐个 App 询问确认，并在修改静态二进制前暂停等待按键；按回车继续即可。不要用 `sudo bash auto_hack.sh` 运行整个脚本，脚本内部只在需要 root 的命令上调用 `sudo`。

> **提示：** 推荐使用 GUI 快捷注入工具，操作更简单。  
> [下载 AutoHackGUI](https://github.com/marlkiller/AutoHackGUI-Releases/releases/)

## Develop

### 0x0

基础代码已经完成, 为了兼容更多的 app 补丁, 使用了适配器模式来进行扩展

### 0x1 定义实现类(以当前 XXX 为例)

```objective-c

#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import "HackProtocolDefault.h"


@interface XXXHack : HackProtocolDefault

@end

@implementation XXXHack

+ (NSString *)getAppName {
return @"com.dev.xxx";
}

+ (NSString *)getSupportAppVersion {
return @"1."; // 版本前缀匹配；返回 @"" 表示匹配任意版本
}


- (BOOL)hack {

#if defined(__arm64__) || defined(__aarch64__)
// do arm something..
#elif defined(__x86_64__)
// do x86 something..
#endif

return YES;
}
@end

```

### 0x2 Build & 注入

#### Build
`build.sh` 支持 cmake 和 xcode 两种构建系统，并可配置构建类型、是否启用 Hikari 混淆以及目标操作系统。检测到完整 Xcode 时使用 Xcode 生成器；否则回退到 Ninja + Command Line Tools（iOS 构建需要完整 Xcode）。

```shell
./build.sh                    # 默认 Release / macOS -> release/mac/libdylib_dobby_hook.dylib
./build.sh -t Debug -o mac    # Debug 构建
./build.sh -h ON -o mac       # 启用 Hikari 混淆
./build.sh -s xcode -o mac    # 使用 Xcode 工程构建
./build.sh -o ios             # iOS 构建（需要完整 Xcode）

# 修改源码后的增量构建：
cmake --build cmake-build-Release --target dylib_dobby_hook
```

完成编译后，你将在 `release/mac/libdylib_dobby_hook.dylib` 获得生成的补丁 dylib（同时会打包 `dylib_dobby_hook.tar.gz`）。

#### Inject

注入分别支持 **macOS** 与 **iOS**.

```shell
# macOS
## 静态注入
cp -R "/Applications/Xxx.app" "/Applications/Xxx.app.bak"

# 复制 dylib 到 App 包内
cp release/mac/libdylib_dobby_hook.dylib "/Applications/Xxx.app/Contents/Frameworks/"

# 注入（只执行一次；可用 otool -L <binary> | grep libdylib_dobby_hook 检查）
./tools/insert_dylib --inplace --weak --all-yes --no-strip-codesig \
  "@rpath/libdylib_dobby_hook.dylib" "/Applications/Xxx.app/Contents/MacOS/Xxx"

# 重新签名并校验
codesign --force --sign - "/Applications/Xxx.app/Contents/Frameworks/libdylib_dobby_hook.dylib"
codesign --force --sign - --all-architectures --deep "/Applications/Xxx.app"
codesign --verify --deep --strict "/Applications/Xxx.app"
xattr -r -d com.apple.quarantine "/Applications/Xxx.app"

## 动态注入 [SIP OFF]
./tools/dynamic_inject "Xxx" release/mac/libdylib_dobby_hook.dylib

## 进程注入 [SIP OFF]
./tools/process_inject "$pid" release/mac/libdylib_dobby_hook.dylib
```

> 如果目标 App 的主二进制受保护，或者更适合注入到某个 Framework（例如 TablePlus），请在 `script/apps.json` 中配置 `inject_path`，或把 Framework 二进制路径传给 `insert_dylib`，而不是注入主可执行文件。

```shell
# IOS
TODO
```

## Powered by

[![JetBrains logo.](https://resources.jetbrains.com/storage/products/company/brand/logos/jetbrains.svg)](https://jb.gg/OpenSource)

## WARN

仅供研究学习使用，请勿用于非法用途  
注：若转载请注明来源（本贴地址）与作者信息。
