## About
[![Telegram](https://img.shields.io/badge/Join%20our%20Telegram-blue?logo=telegram)](https://t.me/dylib_dobby_hook_chat)

[English](./README.md) | [中文](./README.zh-CN.md)


This project is a macOS/IOS dylib project, aiming to enhance software through the use of the Hook framework.

Development Environment:

- macOS (SIP disabled & allow any source; required for dynamic/process injection)
- Xcode 15.2+ or Command Line Tools + CMake 3.24+ + Ninja
- Hopper | IDA

Directory Structure:

1. dylib_dobby_hook: Source code
2. libs: Libraries that the project depends on
   - [tinyhook](https://github.com/Antibioticss/tinyhook)
3. release: Built product libraries
4. script:
   - auto_hack.sh: Interactive one-click injection script (`cd script && bash auto_hack.sh`)
   - auto_hack.py / auto_hack.swift: Script implementations (Python 3 is preferred)
   - apps.json: App injection configuration
5. tools:
   - insert_dylib: Open-source static injection tool
   - dynamic_inject: Dynamic injection tool [SIP OFF]
   - [process_inject](https://github.com/marlkiller/process_inject): Process injection tool [SIP OFF]

## Feat

1. Cross-platform [intel/apple] HOOK
2. Integrated development and debugging environment with Xcode|CLion|VSCode
3. Signature code search

Check the full list of supported apps [here](./supported-apps.md).

## Usage

[download latest release](https://github.com/marlkiller/dylib_dobby_hook/releases/download/latest/dylib_dobby_hook.tar.gz)

```shell
tar -xzvf dylib_dobby_hook.tar.gz
cd script
bash auto_hack.sh
```

> **Note:** Back up the target App before static injection. The script asks for confirmation for each App and pauses before modifying a static binary; press Enter to continue. Do not run the whole script with `sudo`; it invokes `sudo` internally only where needed.

> **Tip:** For a more convenient experience, you can use our GUI Quick Injection App.  
> [Download AutoHackGUI](https://github.com/marlkiller/AutoHackGUI-Releases/releases/)

## Develop

### 0x0

The basic code has been completed. To be compatible with more app patches, the adapter pattern is used for extension.

### 0x1 Define Implementation Class (taking current XXX as an example)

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
return @"1."; // prefix match; use @"" for any version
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

### 0x2 Build & Inject

#### Build
`build.sh` supports CMake and Xcode build systems, with configurable build type, Hikari obfuscation, and target OS. It uses the Xcode generator when a full Xcode installation is available, and falls back to Ninja + Command Line Tools otherwise (iOS builds require Xcode).

```shell
./build.sh                    # Release for macOS -> release/mac/libdylib_dobby_hook.dylib
./build.sh -t Debug -o mac    # Debug build
./build.sh -h ON -o mac       # Enable Hikari obfuscation
./build.sh -s xcode -o mac    # Build with the Xcode project
./build.sh -o ios             # iOS (requires full Xcode)

# Incremental rebuild after source changes:
cmake --build cmake-build-Release --target dylib_dobby_hook
```

After compilation, you will obtain the patched dylib under `release/mac/libdylib_dobby_hook.dylib` (and `dylib_dobby_hook.tar.gz` for distribution).

#### Inject

Injection is separated into **macOS** and **iOS**.

```shell
# macOS
## Static Injection
cp -R "/Applications/Xxx.app" "/Applications/Xxx.app.bak"

# Copy dylib into the app bundle
cp release/mac/libdylib_dobby_hook.dylib "/Applications/Xxx.app/Contents/Frameworks/"

# Inject (only once; check with: otool -L <binary> | grep libdylib_dobby_hook)
./tools/insert_dylib --inplace --weak --all-yes --no-strip-codesig \
  "@rpath/libdylib_dobby_hook.dylib" "/Applications/Xxx.app/Contents/MacOS/Xxx"

# Re-sign and verify
codesign --force --sign - "/Applications/Xxx.app/Contents/Frameworks/libdylib_dobby_hook.dylib"
codesign --force --sign - --all-architectures --deep "/Applications/Xxx.app"
codesign --verify --deep --strict "/Applications/Xxx.app"
xattr -r -d com.apple.quarantine "/Applications/Xxx.app"

## Dynamic Injection [SIP OFF]
./tools/dynamic_inject "Xxx" release/mac/libdylib_dobby_hook.dylib

## Process Injection [SIP OFF]
./tools/process_inject "$pid" release/mac/libdylib_dobby_hook.dylib
```

> For Apps where the main binary is protected or a framework is a better injection target (for example TablePlus), configure `inject_path` in `script/apps.json` or pass the framework binary to `insert_dylib` instead of the main executable.

```shell
# IOS
TODO
```

## Powered by

[![JetBrains logo.](https://resources.jetbrains.com/storage/products/company/brand/logos/jetbrains.svg)](https://jb.gg/OpenSource)

## WARN

For research and learning purposes only. Please do not use for illegal purposes.   
Note: If reprinted, please indicate the source (link to this post) and author information.
