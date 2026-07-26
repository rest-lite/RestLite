import 'package:rest_lite/task/task_manager.dart';

late final TaskManager taskManager;

void init(int maxConcurrency) {
  taskManager = TaskManager(maxConcurrency);
}
