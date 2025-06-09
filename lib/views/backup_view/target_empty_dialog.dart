import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

Future<void> showTargetEmptyDialog(BuildContext context) => showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title:
              Text(context.tr("backup_view.backup_target_empty_dialog_title")),
          content: SingleChildScrollView(
            child: ListBody(
              children: <Widget>[
                Text(context.tr("backup_view.backup_target_empty_dialog_text")),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: Text(context.tr("confirm")),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
