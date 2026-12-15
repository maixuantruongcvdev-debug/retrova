import 'package:flutter/material.dart';

import '../challenge/ghost.dart';
import '../data/rating_moment.dart';
import '../data/speedrun.dart';

enum GameSystem {
  nes(
    'NES',
    'Nintendo Entertainment System',
    ['nes'],
    Color(0xFFE85D5D),
    ['Game Genie (6)', 'Game Genie (8)'],
  ),
  snes(
    'SNES',
    'Super Nintendo',
    ['sfc', 'smc'],
    Color(0xFF9B8CFF),
    ['Game Genie', 'Pro Action Replay'],
  ),
  n64(
    'N64',
    'Nintendo 64',
    ['n64', 'z64', 'v64'],
    Color(0xFF3DDC97),
    ['GameShark'],
  ),
  gbc(
    'GB / GBC',
    'Game Boy & Game Boy Color',
    ['gb', 'gbc'],
    Color(0xFF7DD3FC),
    ['GameShark', 'Game Genie'],
  ),
  gba(
    'GBA',
    'Game Boy Advance',
    ['gba'],
    Color(0xFFFFB547),
    ['Action Replay', 'GameShark', 'Code Breaker'],
  ),
  nds('DS', 'Nintendo DS', ['nds'], Color(0xFFF472B6), ['Action Replay']),
  genesis(
    'Genesis',
    'Sega Genesis / Mega Drive',
    ['md', 'gen', 'smd', 'bin'],
    Color(0xFF60A5FA),
    ['Game Genie'],
  );

  const GameSystem(
    this.shortName,
    this.fullName,
    this.extensions,
    this.tint,
    this.cheatFormats,
  );

  final String shortName;
  final String fullName;
  final List<String> extensions;
  final Color tint;
  final List<String> cheatFormats;

  static GameSystem? forExtension(String ext) {
    final e = ext.toLowerCase();
    for (final s in values) {
      if (s.extensions.contains(e)) return s;
    }
    return null;
  }

  List<PadButton> get faceButtons => switch (this) {
    GameSystem.nes || GameSystem.gbc => [PadButton.b, PadButton.a],
    GameSystem.gba => [PadButton.b, PadButton.a],
    GameSystem.snes ||
    GameSystem.nds => [PadButton.y, PadButton.x, PadButton.b, PadButton.a],
    GameSystem.genesis => [PadButton.a, PadButton.b, PadButton.c],
    GameSystem.n64 => [PadButton.b, PadButton.a, PadButton.z],
  };

  bool get hasShoulders =>
      this == GameSystem.gba ||
      this == GameSystem.snes ||
      this == GameSystem.nds ||
      this == GameSystem.n64;
  bool get hasDualScreen => this == GameSystem.nds;
  bool get hasStick => this == GameSystem.n64;

  double get maxFastForward => switch (this) {
    GameSystem.n64 || GameSystem.nds => 3,
    _ => 4,
  };

  String get pageTitle => switch (this) {
    GameSystem.nes => 'NES',
    GameSystem.snes => 'Super Nintendo',
    GameSystem.n64 => 'Nintendo 64',
    GameSystem.gbc => 'Game Boy Color',
    GameSystem.gba => 'Game Boy Advance',
    GameSystem.nds => 'Nintendo DS',
    GameSystem.genesis => 'Sega Genesis',
  };

  String get pageSymbol => switch (this) {
    GameSystem.gbc || GameSystem.gba => 'gamecontroller',
    GameSystem.nds => 'rectangle.split.1x2',
    _ => 'gamecontroller.fill',
  };

  Size get screenSize => switch (this) {
    GameSystem.gbc => const Size(160, 144),
    GameSystem.gba => const Size(240, 160),
    GameSystem.nds => const Size(256, 192),
    _ => const Size(256, 224),
  };

  String get coreLabel => this == GameSystem.genesis ? 'ClownMDEmu' : coreName;

  String get coreName => switch (this) {
    GameSystem.nes => 'Nestopia',
    GameSystem.snes => 'bsnes',
    GameSystem.n64 => 'Mupen64Plus',
    GameSystem.gbc || GameSystem.gba => 'mGBA',
    GameSystem.nds => 'melonDS',
    GameSystem.genesis => 'clownmdemu',
  };

  String get coreDeveloper => switch (this) {
    GameSystem.nes => 'Martin Freij, R. Belmont, R. Danbrook',
    GameSystem.snes => 'byuu, bsnes team',
    GameSystem.n64 => 'Mupen64Plus and GLideN64 teams',
    GameSystem.gbc || GameSystem.gba => 'endrift',
    GameSystem.nds => 'Arisotura, melonDS team',
    GameSystem.genesis => 'Clownacy',
  };

  String get coreVersion => switch (this) {
    GameSystem.nes => '1.52',
    GameSystem.snes => '115',
    GameSystem.n64 => '2.6 Next',
    GameSystem.gbc || GameSystem.gba => '0.10.5',
    GameSystem.nds => '0.9.3',
    GameSystem.genesis => '1.6',
  };

  String get coreClause =>
      '${coreName.replaceAll(' ', '_')}/${coreVersion.replaceAll(' ', '_')}';

  String get coreLicense => switch (this) {
    GameSystem.nes || GameSystem.n64 => 'GPL-2.0',
    GameSystem.snes || GameSystem.nds => 'GPL-3.0',
    GameSystem.gbc || GameSystem.gba => 'MPL-2.0',
    GameSystem.genesis => 'AGPL-3.0',
  };

  String get coreSource => switch (this) {
    GameSystem.nes => 'https://github.com/libretro/nestopia',
    GameSystem.snes => 'https://github.com/libretro/bsnes',
    GameSystem.n64 => 'https://github.com/libretro/mupen64plus-libretro-nx',
    GameSystem.gbc || GameSystem.gba => 'https://github.com/mgba-emu/mgba',
    GameSystem.nds => 'https://github.com/libretro/melonds',
    GameSystem.genesis => 'https://github.com/Clownacy/clownmdemu-libretro',
  };

  List<BiosFile> get biosFiles => switch (this) {
    GameSystem.nds => const [
      BiosFile('bios7.bin', 'ARM7 BIOS', {16384}),
      BiosFile('bios9.bin', 'ARM9 BIOS', {4096}),
      BiosFile('firmware.bin', 'Firmware', {131072, 262144, 524288}),
    ],
    _ => const [],
  };
}

enum PadButton {
  up,
  down,
  left,
  right,
  a,
  b,
  c,
  x,
  y,
  z,
  l,
  r,
  start,
  select,
  menu,
  cUp,
  cDown,
  cLeft,
  cRight,
}

extension PadButtonLabel on PadButton {
  String get label => switch (this) {
    PadButton.start => 'START',
    PadButton.select => 'SELECT',
    PadButton.menu => 'MENU',
    PadButton.cUp => '▲',
    PadButton.cDown => '▼',
    PadButton.cLeft => '◀',
    PadButton.cRight => '▶',
    _ => name.toUpperCase(),
  };
}

class Game {
  Game({
    required this.id,
    required this.name,
    required this.system,
    required this.fileName,
    required this.addedAt,
    this.lastPlayed,
    this.favorite = false,
    this.artworkPath,
    this.fastForwardSpeed,
    this.skinId,
    this.previewStateId,
    this.controllerSkinId,
    this.n64Gles2 = false,
    this.slot2GameId,
  });

  final String id;
  String name;
  final GameSystem system;
  final String fileName;
  final DateTime addedAt;
  DateTime? lastPlayed;
  bool favorite;
  String? artworkPath;
  double? fastForwardSpeed;
  String? skinId;
  String? previewStateId;

  String? controllerSkinId;

  bool n64Gles2;

  String? slot2GameId;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'system': system.name,
    'fileName': fileName,
    'addedAt': addedAt.toIso8601String(),
    'lastPlayed': lastPlayed?.toIso8601String(),
    'favorite': favorite,
    'artworkPath': artworkPath,
    'fastForwardSpeed': fastForwardSpeed,
    'skinId': skinId,
    'previewStateId': previewStateId,
    'controllerSkinId': controllerSkinId,
    'n64Gles2': n64Gles2,
    'slot2GameId': slot2GameId,
  };

  factory Game.fromJson(Map<String, dynamic> j) => Game(
    id: j['id'],
    name: j['name'],
    system: GameSystem.values.byName(j['system']),
    fileName: j['fileName'],
    addedAt: DateTime.parse(j['addedAt']),
    lastPlayed: j['lastPlayed'] == null
        ? null
        : DateTime.parse(j['lastPlayed']),
    favorite: j['favorite'] ?? false,
    artworkPath: j['artworkPath'],
    fastForwardSpeed: (j['fastForwardSpeed'] as num?)?.toDouble(),
    skinId: j['skinId'],
    previewStateId: j['previewStateId'],
    controllerSkinId: j['controllerSkinId'],
    n64Gles2: j['n64Gles2'] ?? false,
    slot2GameId: j['slot2GameId'],
  );
}

enum StateKind { auto, quick, manual }

class SaveState {
  SaveState({
    required this.id,
    required this.gameId,
    required this.kind,
    required this.createdAt,
    this.name,
    this.locked = false,
    this.coreVersion,
    this.core,
  });

  final String id;
  final String gameId;
  StateKind kind;

  String? coreVersion;

  String? core;
  final DateTime createdAt;
  String? name;
  bool locked;

  Map<String, dynamic> toJson() => {
    'id': id,
    'gameId': gameId,
    'kind': kind.name,
    'createdAt': createdAt.toIso8601String(),
    'name': name,
    'locked': locked,
    'coreVersion': coreVersion,
    'core': core,
  };

  factory SaveState.fromJson(Map<String, dynamic> j) => SaveState(
    id: j['id'],
    gameId: j['gameId'],
    kind: StateKind.values.byName(j['kind']),
    createdAt: DateTime.parse(j['createdAt']),
    coreVersion: j['coreVersion'],
    core: j['core'],
    name: j['name'],
    locked: j['locked'] ?? false,
  );
}

class Cheat {
  Cheat({
    required this.id,
    required this.gameId,
    required this.name,
    required this.code,
    required this.format,
    required this.createdAt,
    this.enabled = true,
    this.iconCodePoint,
  });

  final String id;
  final String gameId;
  String name;
  String code;
  String format;
  final DateTime createdAt;
  DateTime? modifiedAt;
  bool enabled;
  int? iconCodePoint;

  Map<String, dynamic> toJson() => {
    'id': id,
    'gameId': gameId,
    'name': name,
    'code': code,
    'format': format,
    'createdAt': createdAt.toIso8601String(),
    'modifiedAt': modifiedAt?.toIso8601String(),
    'enabled': enabled,
    'icon': iconCodePoint,
  };

  factory Cheat.fromJson(Map<String, dynamic> j) =>
      Cheat(
          id: j['id'],
          gameId: j['gameId'],
          name: j['name'],
          code: j['code'],
          format: j['format'],
          createdAt: DateTime.parse(j['createdAt']),
          enabled: j['enabled'] ?? true,
          iconCodePoint: j['icon'],
        )
        ..modifiedAt = j['modifiedAt'] == null
            ? null
            : DateTime.parse(j['modifiedAt']);
}

enum PauseButtonPlacement { top, bottom }

/// On which side of the screen all buttons are, for playing with one thumb.
enum OneHand {
  off('Off'),
  left('Left'),
  right('Right');

  const OneHand(this.label);
  final String label;
}

/// Shifts colours that are hard to tell apart.
enum ColorHelp {
  off('Off'),
  red('Red is weak'),
  green('Green is weak'),
  blue('Blue is weak');

  const ColorHelp(this.label);
  final String label;
}

class OrbitSettings {
  bool buttonHaptics = true;
  bool stickHaptics = true;
  bool menuGestures = true;
  bool respectSilentMode = false;
  bool mixWithOthers = false;
  bool pauseOthers = false;
  bool airplayFullScreen = true;
  bool airplayTopScreenOnly = true;
  double skinOpacity = 0.7;
  bool contextPreviews = true;
  bool showFavorites = true;
  bool showRecent = true;
  bool fastForwardLimit = true;
  PauseButtonPlacement pausePlacement = PauseButtonPlacement.bottom;
  bool recentShortcuts = true;
  bool syncEnabled = false;

  String? syncBookmark;
  String? syncFolderName;

  DateTime? lastSync;
  String wfcServer = 'None';
  String appIcon = 'Retrova';
  String skinTheme = 'Neon';

  Map<String, String> systemSkins = {};
  String librarySort = 'name';
  Map<int, String> controllers = {1: 'Touch Screen'};

  Map<String, String> customSkins = {};

  String screenFilter = 'Off';
  bool showTouches = false;
  bool statusBarInGame = false;

  bool pauseWhenInactive = true;

  bool dsMicrophone = true;

  bool screenshotAlbum = false;
  bool libraryExport = false;
  bool toastNotifications = true;
  bool skinDebugging = false;
  bool reverseScreens = false;

  bool dsLargeTop = true;

  bool instantReplay = false;

  String playerName = '';

  Map<String, Map<String, String>> inputMaps = {};

  Map<String, double> systemFastForward = {};

  Map<String, String> screenFilters = {};

  Map<String, List<double>> screenOffsets = {};

  Map<String, String> controllerSkins = {};

  String gbPalette = 'Grayscale';

  bool achievementsHardcore = false;

  /// The best run of each challenge, by its id.
  Map<String, BestRun> bests = {};

  List<String> partyPlayers = [];

  /// Opened once by the player. Before that nothing asks for Game Center.
  bool gameCenter = false;

  /// Speed of every game: 1, 0.75 or 0.5.
  double gameSpeed = 1;

  /// Names of the buttons that fire again and again while held.
  Set<String> turbo = {};

  bool tapHoldPad = false;
  bool tapHoldButtons = false;

  OneHand oneHand = OneHand.off;

  ColorHelp colorHelp = ColorHelp.off;

  bool journal = true;

  /// By game.
  Map<String, SpeedrunPlan> speedruns = {};

  /// The welcome tour was finished or skipped.
  bool welcomed = false;

  RatingMoment rating = RatingMoment();

  String filterFor(GameSystem s) => screenFilters[s.name] ?? screenFilter;

  double fastForwardFor(Game g) =>
      g.fastForwardSpeed ?? systemFastForward[g.system.name] ?? 3;

  Map<String, dynamic> toJson() => {
    'buttonHaptics': buttonHaptics,
    'stickHaptics': stickHaptics,
    'menuGestures': menuGestures,
    'respectSilentMode': respectSilentMode,
    'mixWithOthers': mixWithOthers,
    'pauseOthers': pauseOthers,
    'airplayFullScreen': airplayFullScreen,
    'airplayTopScreenOnly': airplayTopScreenOnly,
    'skinOpacity': skinOpacity,
    'contextPreviews': contextPreviews,
    'showFavorites': showFavorites,
    'showRecent': showRecent,
    'fastForwardLimit': fastForwardLimit,
    'pausePlacement': pausePlacement.name,
    'recentShortcuts': recentShortcuts,
    'syncEnabled': syncEnabled,
    'syncBookmark': syncBookmark,
    'syncFolderName': syncFolderName,
    'lastSync': lastSync?.toIso8601String(),
    'wfcServer': wfcServer,
    'appIcon': appIcon,
    'skinTheme': skinTheme,
    'systemSkins': systemSkins,
    'librarySort': librarySort,
    'controllers': controllers.map((k, v) => MapEntry('$k', v)),
    'customSkins': customSkins,
    'screenFilter': screenFilter,
    'showTouches': showTouches,
    'statusBarInGame': statusBarInGame,
    'pauseWhenInactive': pauseWhenInactive,
    'dsMicrophone': dsMicrophone,
    'screenshotAlbum': screenshotAlbum,
    'libraryExport': libraryExport,
    'toastNotifications': toastNotifications,
    'skinDebugging': skinDebugging,
    'reverseScreens': reverseScreens,
    'dsLargeTop': dsLargeTop,
    'instantReplay': instantReplay,
    'playerName': playerName,
    'inputMaps': inputMaps,
    'systemFastForward': systemFastForward,
    'screenFilters': screenFilters,
    'screenOffsets': screenOffsets,
    'controllerSkins': controllerSkins,
    'gbPalette': gbPalette,
    'achievementsHardcore': achievementsHardcore,
    'bests': bests.map((k, v) => MapEntry(k, v.toJson())),
    'partyPlayers': partyPlayers,
    'gameCenter': gameCenter,
    'gameSpeed': gameSpeed,
    'turbo': turbo.toList(),
    'tapHoldPad': tapHoldPad,
    'tapHoldButtons': tapHoldButtons,
    'oneHand': oneHand.name,
    'colorHelp': colorHelp.name,
    'journal': journal,
    'speedruns': speedruns.map((k, v) => MapEntry(k, v.toJson())),
    'welcomed': welcomed,
    'rating': rating.toJson(),
  };

  static OrbitSettings fromJson(Map<String, dynamic> j) {
    final s = OrbitSettings();
    s.buttonHaptics = j['buttonHaptics'] ?? s.buttonHaptics;
    s.stickHaptics = j['stickHaptics'] ?? s.stickHaptics;
    s.menuGestures = j['menuGestures'] ?? s.menuGestures;
    s.respectSilentMode = j['respectSilentMode'] ?? s.respectSilentMode;
    s.mixWithOthers = j['mixWithOthers'] ?? s.mixWithOthers;
    s.pauseOthers = j['pauseOthers'] ?? s.pauseOthers;
    s.airplayFullScreen = j['airplayFullScreen'] ?? s.airplayFullScreen;
    s.airplayTopScreenOnly =
        j['airplayTopScreenOnly'] ?? s.airplayTopScreenOnly;
    s.skinOpacity = (j['skinOpacity'] as num?)?.toDouble() ?? s.skinOpacity;
    s.contextPreviews = j['contextPreviews'] ?? s.contextPreviews;
    s.showFavorites = j['showFavorites'] ?? s.showFavorites;
    s.showRecent = j['showRecent'] ?? s.showRecent;
    s.fastForwardLimit = j['fastForwardLimit'] ?? s.fastForwardLimit;
    s.pausePlacement = PauseButtonPlacement.values.byName(
      j['pausePlacement'] ?? s.pausePlacement.name,
    );
    s.recentShortcuts = j['recentShortcuts'] ?? s.recentShortcuts;
    s.syncEnabled = j['syncEnabled'] ?? s.syncEnabled;
    s.syncBookmark = j['syncBookmark'];
    s.syncFolderName = j['syncFolderName'];
    s.lastSync = j['lastSync'] == null ? null : DateTime.parse(j['lastSync']);
    s.wfcServer = j['wfcServer'] ?? s.wfcServer;
    s.appIcon = j['appIcon'] ?? s.appIcon;
    s.skinTheme = j['skinTheme'] ?? s.skinTheme;
    s.systemSkins = Map<String, String>.from(j['systemSkins'] ?? const {});
    s.librarySort = j['librarySort'] ?? s.librarySort;
    final c = j['controllers'] as Map<String, dynamic>?;
    if (c != null) {
      s.controllers = c.map((k, v) => MapEntry(int.parse(k), v as String));
    }
    s.customSkins = Map<String, String>.from(
      (j['customSkins'] as Map?) ?? const {},
    );
    s.screenFilter = j['screenFilter'] ?? s.screenFilter;
    s.showTouches = j['showTouches'] ?? s.showTouches;
    s.statusBarInGame = j['statusBarInGame'] ?? s.statusBarInGame;
    s.pauseWhenInactive = j['pauseWhenInactive'] ?? s.pauseWhenInactive;
    s.dsMicrophone = j['dsMicrophone'] ?? s.dsMicrophone;
    s.screenshotAlbum = j['screenshotAlbum'] ?? s.screenshotAlbum;
    s.libraryExport = j['libraryExport'] ?? s.libraryExport;
    s.toastNotifications = j['toastNotifications'] ?? s.toastNotifications;
    s.skinDebugging = j['skinDebugging'] ?? s.skinDebugging;
    s.reverseScreens = j['reverseScreens'] ?? s.reverseScreens;
    s.dsLargeTop = j['dsLargeTop'] ?? s.dsLargeTop;
    s.instantReplay = j['instantReplay'] ?? s.instantReplay;
    s.playerName = j['playerName'] ?? s.playerName;
    s.inputMaps = {
      for (final e in ((j['inputMaps'] as Map?) ?? const {}).entries)
        e.key as String: Map<String, String>.from(e.value as Map),
    };
    s.systemFastForward = {
      for (final e in ((j['systemFastForward'] as Map?) ?? const {}).entries)
        e.key as String: (e.value as num).toDouble(),
    };
    s.screenFilters = Map<String, String>.from(
      (j['screenFilters'] as Map?) ?? const {},
    );
    s.screenOffsets = {
      for (final e in ((j['screenOffsets'] as Map?) ?? const {}).entries)
        e.key as String: [
          for (final v in e.value as List) (v as num).toDouble(),
        ],
    };
    s.controllerSkins = Map<String, String>.from(
      (j['controllerSkins'] as Map?) ?? const {},
    );
    s.gbPalette = j['gbPalette'] ?? s.gbPalette;
    s.achievementsHardcore =
        j['achievementsHardcore'] ?? s.achievementsHardcore;
    s.bests = {
      for (final e in ((j['bests'] as Map?) ?? const {}).entries)
        e.key as String: BestRun.fromJson(
          Map<String, dynamic>.from(e.value as Map),
        ),
    };
    s.partyPlayers = List<String>.from(j['partyPlayers'] ?? const []);
    s.gameCenter = j['gameCenter'] ?? s.gameCenter;
    s.gameSpeed = (j['gameSpeed'] as num?)?.toDouble() ?? s.gameSpeed;
    s.turbo = Set<String>.from(j['turbo'] ?? const []);
    s.tapHoldPad = j['tapHoldPad'] ?? s.tapHoldPad;
    s.tapHoldButtons = j['tapHoldButtons'] ?? s.tapHoldButtons;
    s.oneHand = OneHand.values.asNameMap()[j['oneHand']] ?? s.oneHand;
    s.colorHelp = ColorHelp.values.asNameMap()[j['colorHelp']] ?? s.colorHelp;
    s.journal = j['journal'] ?? s.journal;
    s.speedruns = {
      for (final e in ((j['speedruns'] as Map?) ?? const {}).entries)
        e.key as String: SpeedrunPlan.fromJson(
          Map<String, dynamic>.from(e.value as Map),
        ),
    };
    s.welcomed = j['welcomed'] ?? s.welcomed;
    s.rating = RatingMoment.fromJson(j['rating'] ?? const {});
    return s;
  }
}

class BiosFile {
  const BiosFile(this.fileName, this.title, this.sizes);
  final String fileName;
  final String title;

  final Set<int> sizes;
}
