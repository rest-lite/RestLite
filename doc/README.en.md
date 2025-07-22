# RestLite

🌐[中文说明](doc/README.zh.md)

RestLite is a file backup tool for the Windows and Linux platform that offers a simple and intuitive way to perform scheduled backups and restores.

Use [restic](https://github.com/restic/restic) for backup and restore, and [rustic_core](https://github.com/rustic-rs/rustic_core) to browse snapshot files.

![Backup Page](img/backup_view.en.png)

## ✨ Features

- Manual Backup

- Automatic Backup

  Run backup tasks at custom intervals to achieve periodic automatic backups

- Automatic Deletion of Expired Snapshots

  Check backup expiration based on custom expiration time and automatically delete expired backups

- Browse Snapshots by File Directory

- Download Backup Files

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

Please submit issues or feature requests on the [Issues](https://github.com/rest-lite/RestLite/issues) page.

## 🧪 Future Development Plans

- Snapshot view and snapshot management features
- More secure password storage
- Windows Installer
