import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

void showBackupSuccessSnackBar(BuildContext context) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.tr("backup_view.backup_success")),
      backgroundColor: Theme.of(context).colorScheme.primary,
      duration: const Duration(seconds: 2),
    ));

void showBackupCancelSnackBar(BuildContext context) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.tr("backup_view.backup_cancel")),
      backgroundColor: Theme.of(context).colorScheme.secondary,
      duration: const Duration(seconds: 2),
    ));
