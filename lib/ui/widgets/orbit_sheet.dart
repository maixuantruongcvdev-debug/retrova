import 'package:flutter/cupertino.dart';

typedef SheetPageBuilder = Widget Function(
  BuildContext context,
  ScrollController controller,
);

Future<T?> showOrbitSheet<T>({
  required BuildContext context,
  required SheetPageBuilder scrollableBuilder,
  bool useNestedNavigation = false,
  bool fullWidth = false,
}) {
  return Navigator.of(context, rootNavigator: true).push<T>(
    CupertinoPageRoute<T>(
      fullscreenDialog: true,
      builder: (_) => _SheetHost(
        nested: useNestedNavigation,
        fullWidth: fullWidth,
        builder: scrollableBuilder,
      ),
    ),
  );
}

abstract final class OrbitSheetRoute {
  static void popSheet<T>(BuildContext context, [T? result]) {
    final host = context.findAncestorStateOfType<_SheetHostState>();
    Navigator.of(host?.context ?? context).pop<T>(result);
  }
}

class _SheetHost extends StatefulWidget {
  const _SheetHost({
    required this.nested,
    required this.builder,
    this.fullWidth = false,
  });
  final bool nested;

  final bool fullWidth;
  final SheetPageBuilder builder;

  @override
  State<_SheetHost> createState() => _SheetHostState();
}

class _SheetHostState extends State<_SheetHost> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: CupertinoColors.black,
    child: SafeArea(
      bottom: false,
      child: widget.fullWidth ? _page() : _readable(context, _page()),
    ),
  );

  static Widget _readable(BuildContext context, Widget page) {
    final width = MediaQuery.sizeOf(context).width;
    if (width <= 720) return page;
    return Align(
      alignment: Alignment.topCenter,
      child: SizedBox(width: 720, child: page),
    );
  }

  Widget _page() {
    if (!widget.nested) {
      return Builder(builder: (c) => widget.builder(c, _scroll));
    }
    return NavigatorPopHandler(
      onPopWithResult: (_) => _nav.currentState?.maybePop(),
      child: Navigator(
        key: _nav,
        onGenerateRoute: (_) => CupertinoPageRoute<void>(
          builder: (c) => widget.builder(c, _scroll),
        ),
      ),
    );
  }

  final _nav = GlobalKey<NavigatorState>();
}
