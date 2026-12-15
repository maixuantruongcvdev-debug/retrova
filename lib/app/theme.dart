import 'dart:io' show Platform;
import 'dart:ui';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:sf_symbols/sf_symbols.dart';

import '../ui/widgets/orbit_sheet.dart';

class OrbitColors {
  static const space = Color(0xFF000000);
  static const spaceRaised = Color(0xFF1C1C1E);
  static const glow = Color(0xFF9B6BFF);
  static const glowDeep = Color(0xFF5B3BFF);
  static const spark = Color(0xFFFF5FD2);

  /// Another player's run next to one's own.
  static const ghost = Color(0xFF7FD8FF);
  static const danger = Color(0xFFFF453A);
  static const text = Color(0xFFFFFFFF);
  static const textDim = Color(0x99EBEBF5);

  static const orbitGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [glow, glowDeep],
  );
}

const orbitCupertinoTheme = CupertinoThemeData(
  brightness: Brightness.dark,
  primaryColor: OrbitColors.glow,
  scaffoldBackgroundColor: CupertinoColors.black,
  barBackgroundColor: Color(0xCC1C1C1E),
);

ThemeData buildOrbitMaterialTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: OrbitColors.glow,
      brightness: Brightness.dark,
      primary: OrbitColors.glow,
      secondary: OrbitColors.spark,
    ),
    scaffoldBackgroundColor: Colors.black,
  );
}

class OIcon extends StatelessWidget {
  const OIcon(
    this.symbol, {
    super.key,
    required this.fallback,
    this.size = 20,
    this.color,
    this.hierarchical = false,
  });
  final String symbol;
  final IconData fallback;
  final double size;
  final Color? color;

  final bool hierarchical;

  @override
  Widget build(BuildContext context) {
    final c = color ?? CupertinoColors.white;
    if (!Platform.isIOS) return Icon(fallback, size: size, color: c);
    return hierarchical
        ? SfSymbol.hierarchical(
            name: symbol,
            color: c,
            size: size,
            weight: FontWeight.w600,
          )
        : SfSymbol(name: symbol, color: c, size: size, weight: FontWeight.w600);
  }
}

class SettingsIcon extends StatelessWidget {
  const SettingsIcon(
    this.symbol,
    this.fallback, {
    super.key,
    this.destructive = false,
  });
  final String symbol;
  final IconData fallback;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: destructive ? OrbitColors.danger : OrbitColors.glow,
      ),
      child: OIcon(symbol, fallback: fallback, size: 15),
    );
  }
}

class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 20,
    this.padding = EdgeInsets.zero,
    this.blur = true,
  });
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;

  /// Off for what stays over a running game: blurring sixty pictures a second
  /// takes an older iPhone the time it needs for the game.
  final bool blur;

  @override
  Widget build(BuildContext context) {
    if (!blur) {
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          color: const Color(0xFF2C2A33),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: const Color(0x33FFFFFF), width: 0.5),
        ),
        child: child,
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: const Color(0x33FFFFFF),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: const Color(0x33FFFFFF), width: 0.5),
          ),
          child: DefaultTextStyle(
            style: const TextStyle(
              color: CupertinoColors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

double toolbarInset(BuildContext context) =>
    MediaQuery.paddingOf(context).top + 60;

class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.symbol,
    required this.fallback,
    required this.label,
    required this.onTap,
    this.size = 44,
    this.iconSize,
    this.native = true,
  });
  final String symbol;
  final IconData fallback;
  final String label;
  final VoidCallback onTap;
  final double size;
  final double? iconSize;

  final bool native;

  @override
  Widget build(BuildContext context) {
    final glyph = iconSize ?? size * 0.4;
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    if (native && PlatformInfo.isIOS26OrHigher() && onTop) {
      return Semantics(
        button: true,
        label: label,
        child: SizedBox(
          width: size,
          height: size,
          child: AdaptiveButton.sfSymbol(
            useSmoothRectangleBorder: false,
            onPressed: onTap,
            sfSymbol: SFSymbol(
              symbol,
              size: glyph,
              color: CupertinoColors.white,
            ),
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x33767680),
            border: Border.all(color: const Color(0x1FFFFFFF), width: 0.5),
          ),
          alignment: Alignment.center,
          child: OIcon(
            symbol,
            fallback: fallback,
            size: glyph,
            color: CupertinoColors.white,
          ),
        ),
      ),
    );
  }
}

class SheetCloseButton extends StatelessWidget {
  const SheetCloseButton({super.key});

  @override
  Widget build(BuildContext context) => GlassIconButton(
    symbol: 'xmark',
    fallback: CupertinoIcons.xmark,
    label: 'Close',
    iconSize: 16,
    size: 44,
    onTap: () => OrbitSheetRoute.popSheet(context),
  );
}

class SheetBackButton extends StatelessWidget {
  const SheetBackButton({super.key});

  @override
  Widget build(BuildContext context) =>
      !(Navigator.maybeOf(context)?.canPop() ?? true)
      ? const SizedBox.shrink()
      : GlassIconButton(
          symbol: 'chevron.left',
          fallback: CupertinoIcons.chevron_left,
          label: 'Back',
          iconSize: 17,
          size: 44,
          onTap: () => Navigator.of(context).maybePop(),
        );
}

CupertinoNavigationBar sheetPageBar(String title, {Widget? trailing}) =>
    CupertinoNavigationBar(
      leading: const Align(
        alignment: Alignment.centerLeft,
        widthFactor: 1,
        child: SheetBackButton(),
      ),
      middle: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: trailing,
      backgroundColor: const Color(0xFF111113),
      border: null,
      automaticallyImplyLeading: false,
      transitionBetweenRoutes: false,
    );

CupertinoNavigationBar sheetNavigationBar(String title) =>
    CupertinoNavigationBar(
      leading: const Align(
        alignment: Alignment.centerLeft,
        widthFactor: 1,
        child: SheetCloseButton(),
      ),
      middle: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      backgroundColor: const Color(0xFF111113),
      border: null,
      automaticallyImplyLeading: false,
      transitionBetweenRoutes: false,
    );
