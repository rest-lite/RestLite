# RestLite

🌐[中文说明](doc/README.zh.md)

RestLite is a cross-platform (Windows & Linux) lightweight file backup tool that provides intuitive and easy-to-use scheduled backup and restore functions.

Built on [rustic_core](https://github.com/rustic-rs/rustic_core) for backup, restore, and snapshot browsing.

![Backup Page](img/backup_view.en.png)

## ✨ Features

- Scheduled Backup & One-Click Restore

  With simple configuration, you can achieve automatic backups and fast recovery

- Reliable Backup Foundation — Powered by rustic_core

  rustic_core is used as the backup engine to ensure data integrity and security, providing encryption, deduplication, and cross-platform support

- High-Performance Snapshot Browsing

  Natively browse backed-up data files for significantly improved reading performance, supporting file-version browsing with a file explorer interface

- Simple User Interface

  No complex operations required — suitable for all types of users to quickly get started

## 🚀 Quick Start

### Install & Extract

1. Go to [GitHub Releases](https://github.com/rest-lite/RestLite/releases)
1. Download the latest ZIP package
1. Extract the files to any directory

### Configure Backup Repository

![Login Page](img/login_page.en.png)

1. Double‑click `RestLite.exe` to launch
1. On the login page, enter:

    - **Repository Location** (currently only local paths are supported)
    - **Repository Password** (used to encrypt/decrypt backup data)

1. Check **Remember Password** to automatically login in and load the repository on next launch

### Set Backup Rules

![Settings Page](img/setting_view.en.png)

### Manual Backup

On the **Backup** page, click the **Start Backup** button at the top

### Restore Data

1. On the **Backup** page, find the file or directory you want to restore
1. Click the button to the right of the entry to view the version list
1. Select the desired version, click **Download**, and choose a local save path

## 🗑️ Uninstall

In addition to removing the application and backup repository, you should also delete the app data and configuration files:

- **App Data**:

    Windows:
    `%USERPROFILE%\Documents\RestLite`

    Linux:
    `~/Document/RestLite`

- **Config Files**:

    Windows:
    `%USERPROFILE%\AppData\Roaming\rest-lite`

    Linux:
    `~/.local/share/io.github.rest-lite`

## 🛠️ Build Guide

[Build Guide](how_to_build.en.md)

## 📝 Issue Reporting

Welcome the submission of application error reports or feature suggestions

-> [Issues](https://github.com/rest-lite/RestLite/issues)

## 🧪 Future Development Plans

- Snapshot view and snapshot management features
- More secure password storage
- Windows Installer
- Support remote backends
