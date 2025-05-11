import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:path/path.dart' as p;
import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

import '../util/file.dart';

Future<void> init() async {
  Logger.root.level = kReleaseMode ? Level.WARNING : Level.ALL;
  final logFile = await logFileInit();
  final sink = logFile.openWrite(mode: FileMode.append);

  Logger.root.onRecord.listen((record) {
    if (kDebugMode) {
      debugPrint(
          '${record.loggerName} ${record.level.name}: ${record.time}: ${record.message}');
      if (record.level == Level.SEVERE || record.level == Level.SHOUT) {
        debugPrintStack(stackTrace: record.stackTrace);
      }
    }

    logWrite(record, sink);
  });
}

/// 日期格式器
final _dateFmt = DateFormat('yyyy-MM-dd HH:mm:ss');

void logWrite(LogRecord record, StringSink sink) {
  // 基本信息
  final header = StringBuffer()
    ..write(_dateFmt.format(record.time))
    ..write(' ')
    ..write('[${record.level.name}]')
    ..write(record.loggerName)
    ..write(': ')
    ..write(record.message);

  // 可选的异常信息
  if (record.error != null) {
    header.write('\nException: ${record.error}');
  }
  if (record.stackTrace != null) {
    header.write('\n${record.stackTrace}');
  }

  sink.writeln(header.toString());
}

Future<File> logFileInit() async {
  final path = p.join(await getAppDocPath(), "last.log");
  final file = File(path);
  try {
    await file.delete();
  } on PathNotFoundException {
    // 忽略日志文件不存在的情况
  }
  return file;
}
