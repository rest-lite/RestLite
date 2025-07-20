import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<String> getAppDocPath() async {
  final docsDir = await getApplicationDocumentsDirectory();
  final restLiteDir = Directory(p.join(docsDir.path, "RestLite"));
  if (!await restLiteDir.exists()) {
    await restLiteDir.create(recursive: true);
  }
  return restLiteDir.path;
}

String resticPath = p.join(Directory.current.path, 'bin',
    Platform.isWindows ? 'restic.exe' : 'restic');

Future<String> nodesPath = () async {
  final basePath = await getAppDocPath();
  return p.join(basePath, "data");
}();
