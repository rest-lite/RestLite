import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';
import 'package:path/path.dart' as p;

class SingleInstance {
  String windowTitle;
  SingleInstance(
    this.windowTitle,
  );

  /// 调用后，如果返回 true，表示当前进程是第一个实例；
  /// 如果返回 false，表示已有实例在运行。
  Future<bool> ensureSingle() async {
    var first = false;
    if (Platform.isWindows) {
      first = _ensureSingleWindows(windowTitle);
    }
    if (Platform.isLinux) {
      first = await _ensureSingleLinux(windowTitle);
    }

    return first;
  }

  void activateWindow() {
    if (Platform.isWindows) {
      _activateWindowsWindow(windowTitle);
    }
    if (Platform.isLinux) {
      // TODO
      // _activateLinuxWindow(windowTitle);
    }
  }

  //―――――――――――――― Windows 部分 ――――――――――――――

  static final List<int> _windowHWnd = [];
  static var _windowTitle = "";
  static int _enumWindowsProc(int hWnd, int lParam) {
    // 判断窗口是否可见
    final length = GetWindowTextLength(hWnd);
    if (length > 0) {
      final buffer = wsalloc(length + 1);
      GetWindowText(hWnd, buffer, length + 1);
      final windowTitle = buffer.toDartString();
      if (windowTitle == _windowTitle) {
        _windowHWnd.add(hWnd);
      }
      free(buffer);
    }
    return TRUE; // 返回 TRUE 继续枚举下一个窗口
  }

  bool _ensureSingleWindows(String windowTitle) {
    final pointer = Pointer.fromFunction<WNDENUMPROC>(_enumWindowsProc, 0);
    _windowTitle = windowTitle;
    _windowHWnd.clear();
    EnumWindows(pointer, NULL);

    // flutter windows在runApp前就会创建窗口，因此如果检测到两个窗口，则认为是重复实例
    return _windowHWnd.length <= 1;
  }

  void _activateWindowsWindow(String windowTitle) {
    final pointer = Pointer.fromFunction<WNDENUMPROC>(_enumWindowsProc, 0);
    _windowTitle = windowTitle;
    _windowHWnd.clear();
    EnumWindows(pointer, NULL);

    if (_windowHWnd.isNotEmpty) {
      const swRestore = 9;
      for (final hWnd in _windowHWnd) {
        ShowWindow(hWnd, swRestore);
        SetForegroundWindow(hWnd);
      }
    }
  }

  //―――――――――――――― Linux 部分 ――――――――――――――

  /// 用于保持文件描述符活跃以维持锁
  static RandomAccessFile? _lockFile;

  /// 在 /tmp 下为 windowTitle 生成锁文件，尝试独占锁
  static Future<bool> _ensureSingleLinux(String windowTitle) async {
    try {
      // 构造安全的文件名
      final safeName = windowTitle.replaceAll(RegExp(r'[^\w\-]'), '_');
      final lockPath = p.join(Directory.systemTemp.path, '$safeName.lock');
      final file = File(lockPath);
      _lockFile = await file.open(mode: FileMode.write);
      // 尝试独占锁，如果已有进程持有锁，则会抛异常
      await _lockFile!.lock(FileLock.exclusive);
      return true;
    } catch (e) {
      // 锁定失败，说明已有实例在运行
      return false;
    }
  }
}
