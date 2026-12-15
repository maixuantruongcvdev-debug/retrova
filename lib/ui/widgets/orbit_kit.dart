import 'dart:async';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';

import '../../app/theme.dart';
import 'motion.dart';

abstract final class Kit {
  static const card = Color(0xFF111114);
  static const cardHi = Color(0xFF1A1A1F);
  static const hair = Color(0x1FFFFFFF);
  static const dim = Color(0x99EBEBF5);
  static const faint = Color(0x59EBEBF5);

  static String ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) return '${d.inHours} h ago';
    if (d.inDays < 7) return '${d.inDays} d ago';
    return '${t.day}/${t.month}/${t.year % 100}';
  }

  static String clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';

  static String day(DateTime t) {
    final now = DateTime.now();
    final a = DateTime(now.year, now.month, now.day);
    final b = DateTime(t.year, t.month, t.day);
    final n = a.difference(b).inDays;
    if (n == 0) return 'Today';
    if (n == 1) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final y = t.year == now.year ? '' : ' ${t.year}';
    return '${t.day} ${months[t.month - 1]}$y';
  }
}

class OrbitCard extends StatelessWidget {
  const OrbitCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.radius = 22,
    this.highlight = false,
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double radius;

  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final box = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: padding,
      decoration: BoxDecoration(
        color: Kit.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: highlight ? const Color(0x809B6BFF) : const Color(0x14FFFFFF),
          width: highlight ? 1 : 0.5,
        ),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return _Press(onTap: onTap!, child: box);
  }
}

class _Press extends StatefulWidget {
  const _Press({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => setState(() => _down = true),
    onTapCancel: () => setState(() => _down = false),
    onTapUp: (_) => setState(() => _down = false),
    onTap: widget.onTap,
    child: AnimatedScale(
      scale: _down ? 0.98 : 1,
      duration: const Duration(milliseconds: 120),
      child: AnimatedOpacity(
        opacity: _down ? 0.75 : 1,
        duration: const Duration(milliseconds: 120),
        child: widget.child,
      ),
    ),
  );
}

class OrbitChip extends StatelessWidget {
  const OrbitChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? CupertinoColors.white : const Color(0x14FFFFFF),
            borderRadius: BorderRadius.circular(17),
            border: selected
                ? null
                : Border.all(color: const Color(0x29FFFFFF), width: 0.5),
          ),
          child: Text(
            count == null ? label : '$label  $count',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? CupertinoColors.black : const Color(0xB3EBEBF5),
            ),
          ),
        ),
      ),
    ),
  );
}

class OrbitAction extends StatelessWidget {
  const OrbitAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.filled = true,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    if (PlatformInfo.isIOS26OrHigher() &&
        (ModalRoute.of(context)?.isCurrent ?? true)) {
      return Semantics(
        button: true,
        label: label,
        child: SizedBox(
          height: 52,
          width: double.infinity,
          child: AdaptiveButton(
            onPressed: onTap,
            label: label,
            color: filled ? OrbitColors.glow : null,
            textColor: CupertinoColors.white,
            style: filled
                ? AdaptiveButtonStyle.prominentGlass
                : AdaptiveButtonStyle.glass,
            size: AdaptiveButtonSize.large,
            useSmoothRectangleBorder: false,
          ),
        ),
      );
    }
    return _flutter();
  }

  Widget _flutter() => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: _Press(
      onTap: onTap,
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: filled ? OrbitColors.glow : const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            if (filled)
              const BoxShadow(
                color: Color(0x669B6BFF),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 19, color: CupertinoColors.white),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: CupertinoColors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class WithAction extends StatelessWidget {
  const WithAction({super.key, required this.child, this.action});
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: child),
      Positioned(
        left: 20,
        right: 20,
        bottom: MediaQuery.paddingOf(context).bottom + 12,
        child: HudSlot(
          from: const Offset(0, 0.6),
          child: action == null
              ? null
              : KeyedSubtree(key: const ValueKey('action'), child: action!),
        ),
      ),
    ],
  );
}

class KitLabel extends StatelessWidget {
  const KitLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 22, 22, 10),
    child: Semantics(
      header: true,
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: CupertinoColors.white,
                letterSpacing: -0.3,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

class KitGlyph extends StatelessWidget {
  const KitGlyph(
    this.symbol,
    this.fallback, {
    super.key,
    this.on = false,
    this.size = 40,
  });
  final String symbol;
  final IconData fallback;
  final bool on;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 220),
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: on ? OrbitColors.glow : null,
    ),
    child: OIcon(
      symbol,
      fallback: fallback,
      size: size * (on ? 0.45 : 0.55),
      color: on ? CupertinoColors.white : const Color(0xE6FFFFFF),
    ),
  );
}

class KitRow extends StatelessWidget {
  const KitRow({
    super.key,
    required this.symbol,
    required this.fallback,
    required this.title,
    this.value,
    this.onTap,
    this.trailing,
    this.selected = false,
  });
  final String symbol;
  final IconData fallback;
  final String title;
  final String? value;
  final VoidCallback? onTap;
  final Widget? trailing;

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? const Color(0x669B6BFF) : const Color(0x00000000),
            borderRadius: BorderRadius.circular(17),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  KitGlyph(symbol, fallback, size: 34),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        color: CupertinoColors.white,
                      ),
                    ),
                  ),
                  if (v != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 125),
                      child: Text(
                        v,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, color: Kit.dim),
                      ),
                    ),
                  if (trailing != null)
                    trailing!
                  else if (onTap != null) ...[
                    const SizedBox(width: 6),
                    const Icon(
                      CupertinoIcons.chevron_right,
                      size: 14,
                      color: Kit.faint,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class KitGroup extends StatelessWidget {
  const KitGroup({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: OrbitCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Container(
                height: 0.5,
                margin: const EdgeInsets.only(left: 62),
                color: Kit.hair,
              ),
            children[i],
          ],
        ],
      ),
    ),
  );
}

class KitSection extends StatelessWidget {
  const KitSection({
    super.key,
    this.header,
    this.footer,
    required this.children,
  });
  final Widget? header;
  final Widget? footer;
  final List<Widget> children;

  static const _note = TextStyle(
    fontSize: 13,
    height: 1.35,
    letterSpacing: -0.08,
    color: Kit.dim,
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Semantics(
              header: true,
              child: DefaultTextStyle.merge(style: _note, child: header!),
            ),
          ),
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: OrbitCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Container(
                      height: 0.5,
                      margin: EdgeInsets.only(left: _inset(children[i])),
                      color: Kit.hair,
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: DefaultTextStyle.merge(style: _note, child: footer!),
          ),
      ],
    ),
  );

  static double _inset(Widget row) =>
      row is KitTile && row.leading != null ? 58 : 16;
}

class KitTile extends StatelessWidget {
  const KitTile({
    super.key,
    this.leading,
    this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.selected = false,
  });
  final Widget? leading;
  final Widget? title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    selected: selected,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        color: selected ? const Color(0x339B6BFF) : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (title != null)
                    DefaultTextStyle.merge(
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w400,
                        letterSpacing: -0.41,
                        color: CupertinoColors.white,
                      ),
                      child: title!,
                    ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    DefaultTextStyle.merge(
                      style: const TextStyle(
                        fontSize: 14,
                        letterSpacing: -0.15,
                        color: Kit.dim,
                      ),
                      child: subtitle!,
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
      ),
    ),
  );
}

class KitEmpty extends StatelessWidget {
  const KitEmpty({
    super.key,
    required this.symbol,
    required this.fallback,
    required this.title,
    required this.message,
  });
  final String symbol;
  final IconData fallback;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84,
            height: 84,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [Color(0x559B6BFF), Color(0x009B6BFF)],
              ),
            ),
            child: OIcon(
              symbol,
              fallback: fallback,
              size: 40,
              color: OrbitColors.glow,
              hierarchical: true,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: CupertinoColors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Kit.dim, fontSize: 15),
          ),
        ],
      ),
    ),
  );
}

class KitHeader extends StatelessWidget {
  const KitHeader(
    this.title, {
    super.key,
    this.subtitle,
    this.leading,
    this.trailing,
  });
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final sub = subtitle;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (leading != null || trailing != null)
            Row(children: [?leading, const Spacer(), ?trailing]),
          const SizedBox(height: 6),
          Semantics(
            header: true,
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                height: 1.1,
                color: CupertinoColors.white,
              ),
            ),
          ),
          if (sub != null) ...[
            const SizedBox(height: 4),
            Text(sub, style: const TextStyle(fontSize: 15, color: Kit.dim)),
          ],
        ],
      ),
    );
  }
}

class KitMeter extends StatelessWidget {
  const KitMeter(this.value, {super.key});
  final double value;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: Container(
      height: 6,
      color: const Color(0x1AFFFFFF),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: value.clamp(0.0, 1.0),
        heightFactor: 1,
        child: const ColoredBox(color: OrbitColors.glow),
      ),
    ),
  );
}

class KitSegments extends StatelessWidget {
  const KitSegments({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: AdaptiveSegmentedControl(
      labels: labels,
      selectedIndex: selected,
      onValueChanged: onChanged,
    ),
  );
}

/// Ignores touches for a moment after it appears, so that somebody still
/// pressing the game's buttons when the time runs out presses nothing here.
class TouchPause extends StatefulWidget {
  const TouchPause({super.key, this.active = true, required this.child});
  final bool active;
  final Widget child;

  @override
  State<TouchPause> createState() => _TouchPauseState();
}

class _TouchPauseState extends State<TouchPause> {
  late bool _on = widget.active;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (!_on) return;
    _timer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _on = false);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AbsorbPointer(absorbing: _on, child: widget.child);
}
