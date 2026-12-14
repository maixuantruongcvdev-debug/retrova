import 'dart:async';

import 'package:flutter/cupertino.dart';

import '../../app/theme.dart';
import '../widgets/orbit_kit.dart';
import '../../data/games_database.dart';
import '../../models/models.dart';
import '../../ui/widgets/orbit_sheet.dart';

Future<DatabaseEntry?> pickFromGamesDatabase(
  BuildContext context,
  GamesDatabase db,
  Game game,
) => showOrbitSheet<DatabaseEntry>(
  context: context,
  scrollableBuilder: (_, _) =>
      GamesDatabasePage(db: db, system: game.system, query: game.name),
);

class GamesDatabasePage extends StatefulWidget {
  const GamesDatabasePage({
    super.key,
    required this.db,
    required this.system,
    required this.query,
  });

  final GamesDatabase db;
  final GameSystem system;
  final String query;

  @override
  State<GamesDatabasePage> createState() => _GamesDatabasePageState();
}

class _GamesDatabasePageState extends State<GamesDatabasePage> {
  late final _field = TextEditingController(text: _clean(widget.query));
  List<DatabaseEntry>? _results;
  String? _error;
  Timer? _debounce;
  int _generation = 0;

  static String _clean(String name) => name
      .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ')
      .replaceAll('_', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  @override
  void initState() {
    super.initState();
    _search(_field.text);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _field.dispose();
    super.dispose();
  }

  Future<void> _search(String q) async {
    final gen = ++_generation;
    setState(() {
      _results = null;
      _error = null;
    });
    try {
      final r = await widget.db.search(widget.system, q);
      if (mounted && gen == _generation) setState(() => _results = r);
    } on Exception {
      if (mounted && gen == _generation) {
        setState(
          () => _error =
              'The Games Database could not be reached. '
              'Check your internet connection and try again.',
        );
      }
    }
  }

  void _changed(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(q));
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.black,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SizedBox(height: 14),
            const KitHeader(
              'Find Artwork',
              subtitle: 'Box art from the Games Database',
              trailing: SheetCloseButton(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: CupertinoSearchTextField(
                controller: _field,
                onChanged: _changed,
                onSubmitted: _search,
                autofocus: false,
                borderRadius: BorderRadius.circular(18),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                backgroundColor: Kit.card,
              ),
            ),
            Expanded(
              child: _error != null
                  ? _Message(_error!)
                  : results == null
                  ? const Center(child: CupertinoActivityIndicator())
                  : results.isEmpty
                  ? const _Message('No Results')
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 14,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.72,
                          ),
                      itemCount: results.length,
                      itemBuilder: (context, i) => _Cover(entry: results[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.entry});
  final DatabaseEntry entry;

  @override
  Widget build(BuildContext context) {
    final name = entry.title.replaceAll('_', ' ');
    return Semantics(
      button: true,
      label: name,
      excludeSemantics: true,
      child: OrbitCard(
        onTap: () => Navigator.of(context).pop(entry),
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ColoredBox(
                  color: Kit.cardHi,
                  child: SizedBox.expand(
                    child: Image.network(
                      entry.url.toString(),
                      fit: BoxFit.contain,
                      cacheWidth: 360,
                      loadingBuilder: (_, child, progress) => progress == null
                          ? child
                          : const Center(child: CupertinoActivityIndicator()),
                      errorBuilder: (_, _, _) => const Icon(
                        CupertinoIcons.photo,
                        color: OrbitColors.textDim,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 2),
              child: Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                  color: CupertinoColors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: OrbitColors.textDim, fontSize: 16),
      ),
    ),
  );
}
