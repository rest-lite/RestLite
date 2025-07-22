# 🛠️ 构建指南

## 📦 前置条件

flutter desktop要求编译环境必须与目标平台相同，即目标平台为Windows必须在Windows中编译，目标平台为Linux必须在Linux中编译。

> 📌本指南基于**Windows 11**与**Ubuntu 24 TLS**。

## ⚙️ 环境配置

本项目依赖Flutter、Rust与flutter rust bridge。

Flutter与Rust的安装请参考官方文档：

- [Install Flutter](https://docs.flutter.dev/get-started/install)
- [Install Rust](https://www.rust-lang.org/tools/install)

flutter rust bridge的安装使用cargo:

```shell
# 安装 flutter rust bridge
cargo install flutter_rust_bridge_codegen
```

### 🐧 Linux的额外步骤

Linux中因为[tray_manager的要求](https://github.com/leanflutter/tray_manager?tab=readme-ov-file#quick-start)，需要额外安装`libayatana-appindicator3-dev`。

```shell
sudo apt-get install libayatana-appindicator3-dev
```

## 🧱 生成代码

flutter rust bridge的脚手架代码被排除在版本控制之外，所以需要先生成代码

```shell
# 生成frb代码
flutter_rust_bridge_codegen generate
```

## 🏗️ 构建应用

```shell
# Windows
flutter build windows --release

#Linux
flutter build linux --release
```

> 💡 **Tip:** 如果没有进行代码生成就直接进行编译，linux会报错提示没有权限，建议运行一次`flutter clean`清理缓存再进行编译。

## 📁 添加restic可执行文件

程序默认调用 `bin` 目录下的 `restic` 二进制文件，请手动创建 `bin` 文件夹，并放入对应平台的 `restic` 执行文件：

restic下载地址:
[Restic Releases](https://github.com/restic/restic/releases)

示例目录结构:

```shell
project_root/
├── bin/
│   └── restic      # 放入你系统对应的 restic 可执行文件
├── data/
├── RestLite
└── ...
```

## 📝 问题反馈

对构建过程有疑问可以至[Issues](https://github.com/rest-lite/RestLite/issues)页面提交问题，或者参考[github action 构建文件](../.github/workflows/flutter-build.yml)
