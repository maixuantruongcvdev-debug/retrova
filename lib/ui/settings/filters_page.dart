part of 'settings_screen.dart';

class FiltersPage extends StatelessWidget {
  const FiltersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    return _Page(
      title: 'Custom Filters',
      children: [
        AdaptiveFormSection.insetGrouped(
          footer: const Text(
            'Import a PNG to lay over the screen, or a JSON filter with any of '
            '"scanlines", "grid" and "vignette" (0–1), "colorMatrix" (20 numbers) '
            'and "overlay" (a PNG next to it).',
          ),
          children: [
            for (final system in GameSystem.values)
              _nav(
                context,
                system.fullName,
                'camera.filters',
                CupertinoIcons.color_filter,
                SystemFilterPage(system: system),
                value: ScreenFilters.label(s.filterFor(system)),
              ),
          ],
        ),
      ],
    );
  }
}

class SystemFilterPage extends StatefulWidget {
  const SystemFilterPage({super.key, required this.system});
  final GameSystem system;

  @override
  State<SystemFilterPage> createState() => _SystemFilterPageState();
}

class _SystemFilterPageState extends State<SystemFilterPage> {
  Future<void> _import() async {
    final store = StoreScope.read(context);
    final picked = await FilePicker.pickFiles(type: FileType.any);
    final path = picked.firstOrNull?.path;
    if (path == null) return;
    final lower = path.toLowerCase();
    if (!lower.endsWith('.png') && !lower.endsWith('.json')) {
      if (mounted) {
        await inform(
          context,
          'Unsupported File',
          'Choose a .png or .json filter.',
        );
      }
      return;
    }
    final file = File(path);
    if (lower.endsWith('.json') && FilterSpec.fromFile(file) == null) {
      if (mounted) {
        await inform(
          context,
          'Invalid Filter',
          'This JSON file is not a filter Retrova can read.',
        );
      }
      return;
    }
    final dir =
        ScreenFilters.directory ?? Directory('${store.root.path}/filters');
    await dir.create(recursive: true);
    final name = file.uri.pathSegments.last;
    await file.copy('${dir.path}/$name');
    ScreenFilters.forgetFiles();
    store.settings.screenFilters[widget.system.name] = 'file:$name';
    await store.save();
    if (mounted) setState(() {});
  }

  Future<void> _delete(String value) async {
    final store = StoreScope.read(context);
    final dir = ScreenFilters.directory;
    if (dir == null) return;
    final f = File('${dir.path}/${value.substring(5)}');
    if (await f.exists()) await f.delete();
    ScreenFilters.forgetFiles();
    store.settings.screenFilters.removeWhere((_, v) => v == value);
    if (store.settings.screenFilter == value) {
      store.settings.screenFilter = 'Off';
    }
    await store.save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context).settings;
    final system = widget.system;
    final current = s.filterFor(system);
    AdaptiveListTile option(String value) => AdaptiveListTile(
      title: Text(ScreenFilters.label(value)),
      trailing: current == value ? _checkmark : null,
      onTap: () => _set(context, (s) => s.screenFilters[system.name] = value),
    );
    final imported = ScreenFilters.imported();
    return _Page(
      title: system.shortName,
      children: [
        AdaptiveFormSection.insetGrouped(
          header: const Text('PRESETS'),
          children: [
            option('Off'),
            for (final p in ScreenFilters.presetsFor(system).keys) option(p),
            for (final p in ScreenFilters.generic.keys) option(p),
          ],
        ),
        AdaptiveFormSection.insetGrouped(
          header: const Text('IMPORTED'),
          footer: imported.isEmpty
              ? null
              : const Text('Touch and hold an imported filter to delete it.'),
          children: [
            for (final f in imported)
              AdaptiveListTile(
                title: GestureDetector(
                  onLongPress: () async {
                    final ok = await confirm(
                      context,
                      'Delete ${ScreenFilters.label(f)}?',
                      'Systems using it go back to no filter.',
                      action: 'Delete',
                      destructive: true,
                    );
                    if (ok) await _delete(f);
                  },
                  child: Text(ScreenFilters.label(f)),
                ),
                trailing: current == f ? _checkmark : null,
                onTap: () =>
                    _set(context, (s) => s.screenFilters[system.name] = f),
              ),
            AdaptiveListTile(
              title: const Text(
                'Import Filter…',
                style: TextStyle(color: OrbitColors.glow),
              ),
              onTap: _import,
            ),
          ],
        ),
      ],
    );
  }
}
