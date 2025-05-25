import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<String> getAppDocPath() async {
  final docsDir = await getApplicationDocumentsDirectory();
  return p.join(docsDir.path, "RestLite");
}

String resticPath = p.join(Directory.current.path, 'bin', 'restic.exe');

Future<String> nodesPath = () async {
  final basePath = await getAppDocPath();
  return p.join(basePath, "data");
}();
