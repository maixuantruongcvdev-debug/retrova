import 'dart:async';
import 'dart:io';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_info.dart';
import 'app/theme.dart';
import 'challenge/play_now.dart';
import 'core/achievements.dart';
import 'data/cover_maker.dart';
import 'data/store.dart';
import 'debug/bench.dart';
import 'platform/app_store.dart';
import 'platform/cloud_sync.dart';
import 'platform/external_display.dart';
import 'platform/game_center.dart';
import 'platform/home_widget.dart';
import 'platform/handoff.dart';
import 'platform/hinge.dart';
import 'platform/home_shortcuts.dart';
import 'platform/library_export.dart';
import 'platform/windows.dart';
import 'ui/game/game_screen.dart';
import 'ui/settings/skin_gallery.dart';
import 'ui/game/screen_filter.dart';
import 'ui/library/library_screen.dart';
import 'ui/welcome/splash.dart';
import 'ui/welcome/welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
  final store = await OrbitStore.open();
  ScreenFilters.directory = Directory('${store.root.path}/filters');
  await AppStore.instance.init();
  final windows = OrbitWindows.instance;
  await windows.init();
  await Hinge.instance.init();
  final gameId = windows.initialGameId;
  if (gameId != null) {
    ExternalDisplay.instance.enabled = false;
    await RetroAchievements.instance.init();
    RetroAchievements.instance.hardcore = store.settings.achievementsHardcore;
    runApp(OrbitApp(store: store, initialRoute: '/play/$gameId'));
    return;
  }
  await ExternalDisplay.instance.init();
  await RetroAchievements.instance.init();
  RetroAchievements.instance.hardcore = store.settings.achievementsHardcore;
  AppLifecycleListener(
    onHide: () => CoverMaker.instance.hidden = true,
    onResume: () async {
      CoverMaker.instance.hidden = false;
      unawaited(AppStore.instance.check());
      await store.importDropped();
      await CloudSync.instance.syncIfEnabled(store);
    },
  );
  final navigator = GlobalKey<NavigatorState>();
  LicenseRegistry.addLicense(_coreLicenses);
  await refreshFeatured(store);
  const open = String.fromEnvironment('ORBIT_OPEN');
  if (benchSeconds == 0) CoverMaker.instance.start(store);
  runApp(
    OrbitApp(
      store: store,
      navigatorKey: navigator,
      initialRoute: kDebugMode && open.isNotEmpty ? '/play/$open' : null,
    ),
  );
  if (benchSeconds == 0) unawaited(AppStore.instance.check());
  if (benchSeconds == 0) unawaited(GameCenter.instance.start(store));
  await HomeShortcuts.instance.init(store, navigator);
  HomeWidget.instance.init(store);
  await Handoff.instance.init(store, navigator);
  LibraryExport.instance.openSkin = openSkinPage;
  await LibraryExport.instance.init(store, navigator: navigator);
  if (benchSeconds == 0) {
    unawaited(CloudSync.instance.syncIfEnabled(store));
  }
  if (benchSeconds > 0) unawaited(Bench.run(store, navigator));
}

Stream<LicenseEntry> _coreLicenses() async* {
  for (final e in coreLicenses.entries) {
    yield LicenseEntryWithLineBreaks([
      e.value,
    ], await rootBundle.loadString('assets/licenses/${e.key}.txt'));
  }
  // Written by tool/make_notices.py: libraries compiled into the cores.
  final notices = await rootBundle.loadString(
    'assets/licenses/third_party.txt',
  );
  for (final notice in notices.split('\n${'-' * 80}\n')) {
    final end = notice.indexOf('\n\n');
    yield LicenseEntryWithLineBreaks([
      notice.substring(0, end),
    ], notice.substring(end + 2));
  }
}

class OrbitApp extends StatelessWidget {
  const OrbitApp({
    super.key,
    required this.store,
    this.navigatorKey,
    this.initialRoute,
  });
  final OrbitStore store;
  final GlobalKey<NavigatorState>? navigatorKey;
  final String? initialRoute;

  @override
  Widget build(BuildContext context) {
    return StoreScope(
      store: store,
      child: _fitted(
        AdaptiveApp(
          title: 'Retrova',
          navigatorKey: navigatorKey,
          initialRoute: initialRoute,
          themeMode: ThemeMode.dark,
          cupertinoLightTheme: orbitCupertinoTheme,
          cupertinoDarkTheme: orbitCupertinoTheme,
          materialLightTheme: buildOrbitMaterialTheme(),
          materialDarkTheme: buildOrbitMaterialTheme(),
          onGenerateInitialRoutes: (name) => [
            _route(RouteSettings(name: name)),
            if (initialRoute == null && benchSeconds == 0) ...[
              if (!store.settings.welcomed) welcomeRoute(),
              splashRoute(),
            ],
          ],
          onGenerateRoute: _route,
        ),
      ),
    );
  }

  /// Follows the reader's text size up to where the layouts still hold. Sits
  /// above the app widget, which copies the outer MediaQuery over anything set
  /// in its builder.
  static Widget _fitted(Widget app) =>
      MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child: app);

  Route<dynamic> _route(RouteSettings settings) {
    final parts = Uri.parse(settings.name ?? '/').pathSegments;
    final game = parts.length == 2 && parts[0] == 'play'
        ? store.gameById(parts[1])
        : null;
    if (game != null) {
      return CupertinoPageRoute(builder: (_) => GameScreen(game: game));
    }
    return CupertinoPageRoute(builder: (_) => const LibraryScreen());
  }
}
