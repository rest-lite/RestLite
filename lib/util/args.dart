import 'package:args/args.dart';

class Args {
  String? resticPath;
  Args(this.resticPath);
}

Args parseArgs(List<String> args) {
  final parser = ArgParser()
    // 添加名为 restic-path 的可选参数
    ..addOption(
      'restic-path', // 参数完整名称
      abbr: 'r', // 可选缩写，如 -r
    );

  final results = parser.parse(args);

  final resticPath = results['restic-path'] as String?;
  return Args(resticPath);
}
