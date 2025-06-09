import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

void showBackupSuccessSnackBar(BuildContext context) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.tr("backup_view.backup_success")),
      backgroundColor: Theme.of(context).colorScheme.primary,
      action: SnackBarAction(
        label: context.tr("ok"),
        onPressed: () {},
        textColor: Theme.of(context).colorScheme.onPrimary,
      ),
    ));

void showBackupCancelSnackBar(BuildContext context) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(context.tr("backup_view.backup_cancel")),
      backgroundColor: Theme.of(context).colorScheme.secondary,
      action: SnackBarAction(
        label: context.tr("ok"),
        onPressed: () {},
        textColor: Theme.of(context).colorScheme.onSecondary,
      ),
    ));
