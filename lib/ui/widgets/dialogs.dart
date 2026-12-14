import 'dart:async';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';

import '../../app/theme.dart';

class SheetAction {
  const SheetAction(
    this.id,
    this.label, {
    this.destructive = false,
    this.selected = false,
  });
  final String id;
  final String label;
  final bool destructive;

  final bool selected;
}

Future<String?> showActionSheet(
  BuildContext context, {
  required String title,
  String? message,
  required List<SheetAction> actions,
}) {
  return showCupertinoModalPopup<String>(
    context: context,
    builder: (ctx) => CupertinoActionSheet(
      title: Text(title),
      message: message == null ? null : Text(message),
      actions: [
        for (final a in actions)
          CupertinoActionSheetAction(
            isDestructiveAction: a.destructive,
            isDefaultAction: a.selected,
            onPressed: () => Navigator.of(ctx).pop(a.id),
            child: a.selected
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(a.label),
                      const SizedBox(width: 8),
                      const Icon(CupertinoIcons.checkmark_alt, size: 20),
                    ],
                  )
                : Text(a.label),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.of(ctx).pop(),
        child: const Text('Cancel'),
      ),
    ),
  );
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message, {
  required String action,
  bool destructive = false,
  String? symbol,
}) {
  final done = Completer<bool>();
  AdaptiveAlertDialog.show(
    context: context,
    title: title,
    message: message,
    icon: symbol,
    actions: [
      AlertAction(
        title: 'Cancel',
        style: AlertActionStyle.cancel,
        onPressed: () => done.complete(false),
      ),
      AlertAction(
        title: action,
        style: destructive
            ? AlertActionStyle.destructive
            : AlertActionStyle.primary,
        onPressed: () => done.complete(true),
      ),
    ],
  ).then((_) {
    if (!done.isCompleted) done.complete(false);
  });
  return done.future;
}

Future<void> inform(
  BuildContext context,
  String title,
  String message, {
  String? symbol,
}) {
  return AdaptiveAlertDialog.show(
    context: context,
    title: title,
    message: message,
    icon: symbol,
    actions: [
      AlertAction(
        title: 'OK',
        style: AlertActionStyle.primary,
        onPressed: () {},
      ),
    ],
  );
}

Future<String?> promptText(
  BuildContext context,
  String title, {
  String initial = '',
  String hint = 'Name',
  String action = 'Save',
  String? message,
}) {
  return AdaptiveAlertDialog.inputShow(
    context: context,
    title: title,
    message: message,
    input: AdaptiveAlertDialogInput(placeholder: hint, initialValue: initial),
    actions: [
      AlertAction(
        title: 'Cancel',
        style: AlertActionStyle.cancel,
        onPressed: () {},
      ),
      AlertAction(
        title: action,
        style: AlertActionStyle.primary,
        onPressed: () {},
      ),
    ],
  );
}

class Choice<T> {
  const Choice(this.label, this.value, {this.selected = false});
  final String label;
  final T value;
  final bool selected;
}

class ChoiceButton<T> extends StatelessWidget {
  const ChoiceButton({
    super.key,
    required this.label,
    required this.items,
    required this.onSelected,
    this.title,
  });

  final String label;
  final String? title;
  final List<Choice<T>> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    if (PlatformInfo.isIOS26OrHigher() &&
        (ModalRoute.of(context)?.isCurrent ?? true)) {
      return AdaptivePopupMenuButton.text<T>(
        label: label,
        tint: OrbitColors.glow,
        shrinkWrap: true,
        items: [
          for (final c in items)
            AdaptivePopupMenuItem<T>(
              label: c.label,
              selected: c.selected,
              value: c.value,
            ),
        ],
        onSelected: (i, _) => onSelected(items[i].value),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        final picked = await showActionSheet(
          context,
          title: title ?? label,
          actions: [
            for (var i = 0; i < items.length; i++)
              SheetAction('$i', items[i].label, selected: items[i].selected),
          ],
        );
        if (picked != null) onSelected(items[int.parse(picked)].value);
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(color: OrbitColors.glow)),
          const SizedBox(width: 4),
          const Icon(
            CupertinoIcons.chevron_up_chevron_down,
            size: 14,
            color: OrbitColors.glow,
          ),
        ],
      ),
    );
  }
}
