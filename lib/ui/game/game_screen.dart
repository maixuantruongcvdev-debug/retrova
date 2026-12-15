import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoIcons, CupertinoPageRoute;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'package:orbit_cores/orbit_cores.dart' show GamePads;
import 'package:share_plus/share_plus.dart';

import '../../challenge/challenge.dart';
import '../../challenge/ghost.dart';
import '../../clips/clip_exporter.dart';
import '../../clips/replay_buffer.dart';
import '../../debug/bench.dart';
import '../../app/theme.dart';
import '../../core/achievements.dart';
import '../../core/emulator_core.dart';
import '../../core/core_options.dart';
import '../../core/wfc.dart';
import '../../core/external_input.dart';
import '../../data/cover_maker.dart';
import '../../data/speedrun.dart';
import '../../data/store.dart';
import '../../models/models.dart';
import '../../platform/cloud_sync.dart';
import '../../platform/external_display.dart';
import '../../platform/game_center.dart';
import '../../platform/photos.dart';
import '../../skins/retro_skins.dart';
import '../../skins/skin_view.dart';
import '../achievements/achievements_screen.dart';
import '../cheats/cheats_screen.dart';
import '../widgets/motion.dart';
import '../states/save_states_screen.dart';
import '../../platform/handoff.dart';
import '../../platform/link_cable.dart';
import '../../platform/hinge.dart';
import '../../platform/windows.dart';
import '../challenge/results_sheet.dart';
import '../widgets/dialogs.dart';
import 'controller_pad.dart';
import 'screen_filter.dart';
import 'pause_menu.dart';
import 'speedrun.dart';

/// One player's go in a party: no intro and no results of its own.
class PartyTurn {
  const PartyTurn({required this.seed, this.leader, this.leading});
  final int seed;

  /// Who is in front, and how their run went.
  final String? leader;
  final RunTrace? leading;
}

/// A timed run that is over.
class FinishedRun {
  const FinishedRun({
    required this.score,
    required this.seed,
    required this.trace,
    this.picture,
  });
  final int score;
  final int seed;
  final RunTrace trace;
  final Uint8List? picture;
}

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.game,
    this.loadStateId,
    this.initialState,
    this.featured,
    this.challenge,
    this.turn,
  });
  final Game game;

  final PartyTurn? turn;

  final FeaturedGame? featured;

  final Challenge? challenge;

  final Uint8List? initialState;

  final String? loadStateId;

  @override
  State<GameScreen> createState() => GameScreenState();
}

class GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin
    implements BenchTarget {
  EmulatorCore? _core;
  @override
  EmulatorCore get core => _core!;
  Duration _lastTick = Duration.zero;
  double _frameDebt = 0;

  /// Seconds actually played, pauses left out.
  double _played = 0;

  /// What one frame of this game costs, in milliseconds, smoothed.
  double _frameCost = 0;
  late final _FrameLoop _ticker;
  late OrbitStore store;
  ui.Image? _frame;

  final _frameNote = ValueNotifier<ui.Image?>(null);

  void _setFrame(ui.Image img) {
    final old = _frame;
    _frame = img;
    _frameNote.value = img;
    old?.dispose();
  }

  bool _pausedFlag = false;
  bool get _paused => _pausedFlag;

  set _paused(bool v) {
    _pausedFlag = v;
    if (!_running || benchSeconds > 0) return;
    if (v && _ticker.isActive) {
      _ticker.stop();
    } else if (!v && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  bool _running = false;

  void _run() {
    _running = true;
    _lastTick = Duration.zero;
    if (!_paused && !_ticker.isActive) _ticker.start();
  }

  bool _fastForward = false;
  bool _holdMode = false;
  Set<PadButton> _held = {};
  final Set<PadButton> _holdPick = {};
  Set<PadButton> _live = {};
  ExternalInput _external = ExternalInput.none;
  StreamSubscription<Achievement>? _unlockSub;
  Achievement? _banner;
  Timer? _bannerTimer;
  String? _toast;
  Timer? _toastTimer;
  bool _decoding = false;

  bool get _timed => widget.featured != null;
  late Challenge? _target = widget.challenge;
  int _runFrames = 0;
  int _score = 0;
  bool _runOver = false;

  /// The number of this run, see [Challenge.seed].
  int _seed = 0;
  final _trace = RunTrace();

  /// The run next to one's own: a friend's, the best one so far or the one
  /// that leads the party.
  RunTrace? _ghost;
  String _ghostName = '';
  int _ghostScore = 0;

  /// Frame of a run in which the game is told its number.
  static const _seedFrame = 30;

  final _startedAt = DateTime.now();
  SpeedrunRun? _speedrun;

  ReplayBuffer? _replay;
  final _clipKey = GlobalKey();
  double _stickX = 0, _stickY = 0, _touchX = 0, _touchY = 0;
  bool _touching = false;

  void _setStick(double x, double y) {
    _stickX = x;
    _stickY = y;
    _core?.setStick(x, y);
  }

  void _setTouch(double x, double y, {required bool down}) {
    _touchX = x;
    _touchY = y;
    _touching = down;
    _core?.setTouch(x, y, down: down);
  }

  bool _menuDown = false;
  bool _menuGestureUsed = false;
  Offset? _gestureStart;
  DateTime? _lastTap;
  Timer? _longPress;

  double get _ffSpeed {
    final settings = StoreScope.read(context).settings;
    final wanted = settings.fastForwardFor(widget.game);
    final limit = settings.fastForwardLimit;
    return limit
        ? wanted.clamp(1, widget.game.system.maxFastForward).toDouble()
        : wanted;
  }

  @override
  void initState() {
    super.initState();
    store = StoreScope.read(context);
    current = this;
    if (benchSeconds > 0) Bench.screen = this;
    _ticker = _FrameLoop(_tick);
    _life = AppLifecycleListener(
      onHide: _onHide,
      onShow: _onShow,
      onInactive: _onInactive,
    );
    Hinge.instance.status.addListener(_onHinge);
    Hinge.instance.fold.addListener(_onHinge);
    _unlockSub = RetroAchievements.instance.unlocks.listen(_showUnlock);
    _raSubs = [
      RetroAchievements.instance.notices.listen(
        (t) => showToast(t, duration: const Duration(milliseconds: 3500)),
      ),
      RetroAchievements.instance.resets.listen((_) => _core?.reset()),
    ];
    ExternalDisplay.instance.setActive(true);
    if (!store.settings.statusBarInGame) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
    _boot();
  }

  bool _claimed = false;
  final _coversHeld = CoverMaker.instance.hold();

  Future<void> _boot() async {
    await _coversHeld;
    if (!mounted) return;
    if (!await OrbitWindows.instance.claim(widget.game.system)) {
      if (!mounted) return;
      await inform(
        context,
        'Core In Use',
        '${OrbitWindows.coreKey(widget.game.system)} is already running a '
            'game in another window. Close that game first.',
      );
      if (mounted) await _leave();
      return;
    }
    _claimed = true;
    final romFile = store.romFile(widget.game);
    final rom = await romFile.readAsBytes();
    final system = widget.game.system;
    _inColor = system == GameSystem.gbc && !isOriginalGameBoy(rom);
    final options = coreOptions(
      widget.game,
      rom,
      store.settings,
      wfcDns: system == GameSystem.nds
          ? await wfcDns(store.settings.wfcServer)
          : '',
      n64: system == GameSystem.n64
          ? await store.n64Config()
          : const N64Config(),
    );
    if (!mounted) return;
    final gba = system == GameSystem.nds && widget.game.slot2GameId != null
        ? store.gameById(widget.game.slot2GameId!)
        : null;
    final gbaFile = gba == null ? null : store.romFile(gba);
    final slot2 = gbaFile != null && await gbaFile.exists()
        ? (await gbaFile.readAsBytes(), gbaFile.path)
        : null;
    if (!mounted) return;
    _core = createCore(
      system,
      rom,
      path: romFile.path,
      systemDirectory: store.systemDir.path,
      options: options,
      slot2: slot2,
    );
    if (_core == null) {
      await inform(
        context,
        'Could Not Open Game',
        '"${widget.game.name}" may be damaged or not a '
            '${system.fullName} game. Your saves were not changed.',
      );
      if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
        await _leave();
      }
      return;
    }
    final sav = store.saveFile(widget.game);
    if (!_timed && await sav.exists()) {
      core.importSaveFile(await sav.readAsBytes());
    }
    final ra = RetroAchievements.instance;
    if (!_timed &&
        widget.loadStateId != null &&
        !(ra.hardcore && ra.signedIn)) {
      final s = store.states
          .where((s) => s.id == widget.loadStateId)
          .firstOrNull;
      if (s != null) {
        try {
          core.loadState(await store.stateFile(s).readAsBytes());
        } on FormatException {
          showToast("Couldn't Load State");
        }
      }
    }
    final handed = widget.initialState;
    if (!_timed && handed != null && !(ra.hardcore && ra.signedIn)) {
      try {
        core.loadState(handed);
      } on Exception catch (_) {}
    }
    _syncCheats();
    final client = core.achievements;
    if (client != null && benchSeconds == 0 && !_timed) {
      RetroAchievements.instance.startGame(
        client,
        widget.game.system,
        romFile.path,
        rom,
      );
    }
    widget.game.lastPlayed = DateTime.now();
    store.suspendedGameId = widget.game.id;
    await store.save();
    if (!mounted) return;
    setState(() {});
    core.microphone = system == GameSystem.nds && store.settings.dsMicrophone;
    core
      ..configureAudio(
        respectSilent: store.settings.respectSilentMode,
        mix: store.settings.mixWithOthers,
        pauseOthers: store.settings.pauseOthers,
      )
      ..startAudio();
    if (store.settings.instantReplay || _timed) _replay = ReplayBuffer();
    _syncSpeed();
    if (_timed) {
      if (widget.turn == null) {
        core.pauseAudio();
        final go = await showChallengeIntro(
          context,
          featured: widget.featured!,
          target: _target,
          best: store.settings.bests[widget.featured!.id],
        );
        if (!mounted) return;
        if (go == null) {
          await _leave();
          return;
        }
        _target = go.target;
        core.startAudio();
      }
      _newRun();
      _run();
      return;
    }
    _run();
    Handoff.instance.snapshot = _handOff;
    unawaited(Handoff.instance.advertise(widget.game, rom));
  }

  Future<Uint8List?> _handOff() async {
    if (!mounted || _core == null) return null;
    final data = core.saveState();
    if (!_paused) {
      setState(() => _paused = true);
      core.pauseAudio();
      showToast('Continued on Another Device');
    }
    return data;
  }

  /// Chooses the number of the next run and whose run goes next to it.
  void _newRun() {
    final turn = widget.turn, target = _target;
    final best = store.settings.bests[widget.featured!.id];
    if (turn != null) {
      _seed = turn.seed;
      _ghost = turn.leading;
      _ghostName = turn.leader ?? '';
    } else if (target != null) {
      _seed = target.seed;
      _ghost = target.ghost;
      _ghostName = target.from ?? 'Friend';
    } else {
      _seed = 1 + math.Random().nextInt(255);
      _ghost = best?.trace;
      _ghostName = 'Best';
    }
    _trace.clear();
    _runFrames = 0;
    _score = 0;
    _ghostScore = 0;
    _runOver = false;
  }

  /// A timed run is the same for everyone, so it never goes slower.
  double get _speed => _timed || _online || _fastForward || _linkSeen == 2
      ? 1
      : store.settings.gameSpeed;

  void _syncSpeed() => _core?.audioSpeed = _speed;

  static const _directions = {
    PadButton.up,
    PadButton.down,
    PadButton.left,
    PadButton.right,
  };
  Set<PadButton> _fingers = const {};

  /// Buttons that stay down until the next tap.
  Set<PadButton> _stuck = const {};
  bool _letGo = false;

  void _onButtons(Set<PadButton> now) {
    if (_holdMode) setState(() => _holdPick.addAll(now));
    final before = _fingers;
    _fingers = {...now};
    final s = store.settings;
    if (!s.tapHoldPad && !s.tapHoldButtons) {
      _live = now;
      return;
    }
    final stuck = {..._stuck};
    if (s.tapHoldPad) {
      final ways = now.intersection(_directions);
      final were = before.intersection(_directions);
      final last = stuck.intersection(_directions);
      if (were.isEmpty && ways.isNotEmpty) {
        // The same way again lets go.
        _letGo = ways.length == last.length && last.containsAll(ways);
      }
      if (ways.isNotEmpty) {
        stuck.removeAll(_directions);
        if (!_letGo) stuck.addAll(ways);
      }
    }
    if (s.tapHoldButtons) {
      for (final b in now.difference(before).difference(_directions)) {
        if (b == PadButton.start || b == PadButton.select) continue;
        if (!stuck.remove(b)) stuck.add(b);
      }
    }
    bool sticks(PadButton b) => _directions.contains(b)
        ? s.tapHoldPad
        : s.tapHoldButtons && b != PadButton.start && b != PadButton.select;
    _live = {
      for (final b in now)
        if (!sticks(b)) b,
      ...stuck,
    };
    if (stuck.length != _stuck.length || !stuck.containsAll(_stuck)) {
      setState(() => _stuck = stuck);
      _latchedNow = null;
    }
  }

  Set<PadButton>? _latchedNow;

  /// What the pad shows as pressed without a finger on it. The same object
  /// until it changes, as the pad starts to move when it gets another.
  Set<PadButton> get _latched =>
      _latchedNow ??= _stuck.isEmpty ? _held : {..._held, ..._stuck};

  int _turboFrames = 0;

  /// Takes the buttons that fire by themselves out every few frames.
  Set<PadButton> _fire(Set<PadButton> pressed, int frames) {
    final turbo = store.settings.turbo;
    if (_timed || turbo.isEmpty) return pressed;
    _turboFrames += frames;
    if ((_turboFrames ~/ 3).isEven) return pressed;
    return {
      for (final b in pressed)
        if (!turbo.contains(b.name)) b,
    };
  }

  bool _foldSleep = false;

  void _onHinge() {
    if (!mounted) return;
    setState(() {});
    if (_core == null || !widget.game.system.hasDualScreen) return;
    final closed = Hinge.instance.status.value == HingeStatus.closed;
    if (closed && !_paused && !_online) {
      _foldSleep = true;
      setState(() => _paused = true);
      core.pauseAudio();
    } else if (!closed && _foldSleep) {
      _foldSleep = false;
      setState(() => _paused = false);
      core.startAudio();
    }
  }

  void _syncCheats() => core.setCheats(
    _timed ||
            RetroAchievements.instance.hardcore &&
                !RetroAchievements.instance.hardcoreUnsupported
        ? const []
        : store.cheatsFor(widget.game.id).where((c) => c.enabled).toList(),
  );

  void _tick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (benchSeconds > 0) Bench.elapsed(dt);
    if (_paused) return;
    _played += dt.clamp(0, 0.1);
    _frameDebt = (_frameDebt + dt.clamp(0, 0.1) * core.fps * _speed).clamp(
      0,
      4,
    );
    var due = _frameDebt.floor();
    if (due == 0) return;
    // Two frames of a heavy game miss the next refresh, so two are due again
    // and it stays at half the picture rate. One at a time gets it out.
    if (due == 2 && !_fastForward && _frameCost > 6.5 && _frameCost < 13) {
      due = 1;
    }
    _frameDebt -= due;
    var frames = due * (_fastForward && !_timed ? _ffSpeed.round() : 1);
    _pollExternal();
    final pressed = _fire({
      ..._live,
      ..._held,
      ..._external.buttons,
      if (benchSeconds > 0) ...Bench.input,
    }, frames);
    core.setPressed(pressed);
    final bench = benchSeconds > 0 ? (Stopwatch()..start()) : null;
    if (_timed) {
      frames = math.min(frames, _runLength - _runFrames);
    }
    final replay = _replay;
    final input = replay == null
        ? null
        : FrameInput(
            buttons: FrameInput.mask(pressed),
            stickX: _stickX,
            stickY: _stickY,
            touchX: _touchX,
            touchY: _touchY,
            touching: _touching,
          );
    final clock = Stopwatch()..start();
    for (var i = 0; i < frames; i++) {
      if (_timed && _runFrames + i == _seedFrame) _seedRun();
      if (replay != null) replay.record(core, input!);
      core.runFrame();
    }
    _speedrun?.tick(frames);
    if (frames > 0) {
      final cost = clock.elapsedMicroseconds / 1000 / frames;
      _frameCost += (cost - _frameCost) * 0.1;
    }
    if (_timed) _scoreRun(frames);
    if (core.supportsLink) _watchLink();
    _mirror();
    RetroAchievements.instance.poll();
    _checkOnline();
    _present();
    if (bench != null) Bench.ran(frames, bench.elapsedMicroseconds);
  }

  int get _runLength => (widget.featured!.seconds * core.fps).round();

  void _seedRun() {
    final at = widget.featured!.seedAt;
    if (at == null || _seed == 0) return;
    core.systemRam[at] = _seed;
    // A replay cannot repeat this write, so it starts after it.
    _replay?.clear();
  }

  void _scoreRun(int frames) {
    _runFrames += frames;
    // Memory holds anything until the game has cleared it.
    final score = _runFrames <= _seedFrame
        ? 0
        : widget.featured!.score.read(core.systemRam);
    _trace.add(_runFrames, score);
    final ghost = _ghost?.at(_runFrames) ?? 0;
    final left = (_runLength - _runFrames + core.fps - 1) ~/ core.fps;
    final before =
        (_runLength - _runFrames + frames + core.fps - 1) ~/ core.fps;
    if (score != _score || left != before || ghost != _ghostScore) {
      setState(() {
        _score = score;
        _ghostScore = ghost;
      });
    }
    if (_runFrames >= _runLength && !_runOver) {
      _runOver = true;
      unawaited(_finishRun());
    }
  }

  Future<void> _finishRun() async {
    setState(() => _paused = true);
    core.pauseAudio();
    final featured = widget.featured!;
    final picture = await _thumbnail();
    if (!mounted) return;
    final run = FinishedRun(
      score: _score,
      seed: _seed,
      trace: _trace.copy(),
      picture: picture,
    );
    if (widget.turn != null) {
      await _leave(run);
      return;
    }
    final settings = store.settings;
    final before = settings.bests[featured.id];
    if (_score > (before?.score ?? 0)) {
      settings.bests[featured.id] = BestRun(
        score: _score,
        seed: _seed,
        trace: run.trace,
      );
      await store.save();
      if (!mounted) return;
    }
    unawaited(
      GameCenter.instance.ran(
        store,
        featured,
        _score,
        won: _target != null && _score > _target!.score,
      ),
    );
    final again = await showChallengeResults(
      context,
      featured: featured,
      run: run,
      target: _target,
      ghost: _ghost,
      ghostName: _ghostName,
      best: before?.score,
      clip: _replay == null ? null : _saveClip,
    );
    if (!mounted) return;
    if (again) {
      core.reset();
      _replay?.clear();
      setState(() {
        _newRun();
        _paused = false;
      });
      core.startAudio();
    } else {
      await _leave();
    }
  }

  int _linkSeen = 0;

  void _watchLink() {
    final state = core.linkState;
    if (state == _linkSeen) return;
    if (state == 2) showToast('Linked', confirmation: true);
    if (state == 3) showToast('Link Cable Disconnected');
    _linkSeen = state;
    _syncSpeed();
  }

  Future<void> _linkMenu() async {
    final link = LinkCable.instance;
    final state = core.linkState;
    if (state == 1 || state == 2) {
      final picked = await showActionSheet(
        context,
        title: state == 2
            ? 'Linked'
            : link.code == null
            ? 'Joining…'
            : 'Room ${link.code}',
        actions: [
          if (state == 1 && link.code != null)
            const SheetAction('share', 'Share Room'),
          const SheetAction('off', 'Disconnect', destructive: true),
        ],
      );
      if (picked == 'share') await _shareRoom(link.code!);
      if (picked == 'off') await link.close(core);
      return;
    }
    final picked = await showActionSheet(
      context,
      title: 'Link Cable',
      message: 'Both players open the same game, on the same Wi-Fi.',
      actions: const [
        SheetAction('host', 'Host Room'),
        SheetAction('join', 'Join Room'),
      ],
    );
    if (!mounted) return;
    if (picked == 'host') await _hostRoom();
    if (picked == 'join' && mounted) {
      final code = await promptText(
        context,
        'Join Room',
        hint: '4-digit code',
        action: 'Join',
      );
      if (code != null && code.trim().isNotEmpty) await joinRoom(code);
    }
  }

  Future<void> _shareRoom(String code) => SharePlus.instance.share(
    ShareParams(
      text:
          'Link up with me in Retrova: open ${widget.game.name}, then Link '
          'Cable › Join Room › $code\n${LinkCable.linkFor(code)}',
    ),
  );

  Future<void> _hostRoom() async {
    final code = await LinkCable.instance.host(core);
    if (!mounted) return;
    if (code == null) {
      await inform(
        context,
        "Couldn't Open a Room",
        'Check Wi-Fi and try again.',
      );
      return;
    }
    await _shareRoom(code);
  }

  Future<void> joinRoom(String code) async {
    final progress = ValueNotifier<double>(0.3);
    final route = showProgressOverlay(context, 'Finding Room $code', progress);
    final ok = await LinkCable.instance.join(core, code);
    if (ok) {
      for (var i = 0; i < 40 && core.linkState != 2; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 125));
        progress.value = 0.3 + i / 60;
      }
    }
    if (!mounted) return;
    Navigator.of(context).removeRoute(route);
    progress.dispose();
    if (core.linkState != 2) {
      await LinkCable.instance.close(core);
      if (mounted) {
        await inform(
          context,
          "Couldn't Find Room $code",
          'Check the code, and that both phones are on the same Wi-Fi.',
        );
      }
    }
  }

  bool _clipping = false;

  Future<void> _saveClip() async {
    final replay = _replay;
    if (replay == null || _clipping) return;
    if (replay.available < core.fps) {
      showToast('Play a little longer first');
      return;
    }
    // The clock belongs to the run that is over, not to the clip.
    setState(() => _clipping = true);
    final progress = ValueNotifier<double>(0);
    final route = showProgressOverlay(context, 'Saving Clip', progress);
    final path =
        '${store.exportsDir.path}/${widget.game.name}-${DateTime.now().millisecondsSinceEpoch}.mp4';
    final keep = _frame;
    String? saved;
    try {
      saved = await ClipExporter.export(
        core: core,
        buffer: replay,
        path: path,
        render: _renderForClip,
        progress: (p) => progress.value = p,
      );
    } finally {
      _clipping = false;
      if (mounted) {
        setState(() {});
        Navigator.of(context).removeRoute(route);
      }
      progress.dispose();
    }
    if (!mounted) return;
    if (keep != null) _present();
    if (saved == null) {
      showToast("Couldn't Save Clip");
      return;
    }
    await showClipReady(
      context,
      path: saved,
      challenge: _timed
          ? Challenge(
              game: widget.featured!.index,
              score: _score,
              seconds: widget.featured!.seconds,
              seed: _seed,
              ghost: _trace.copy(),
              from: store.settings.playerName.isEmpty
                  ? null
                  : store.settings.playerName,
            )
          : null,
      album: store.settings.screenshotAlbum ? 'Retrova' : null,
    );
  }

  Future<ui.Image?> _renderForClip() async {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      Uint8List.fromList(core.frameBuffer),
      core.width,
      core.height,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    final img = await done.future;
    if (!mounted) return null;
    _setFrame(img);
    await WidgetsBinding.instance.endOfFrame;
    final boundary =
        _clipKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null || !boundary.hasSize) return null;
    return boundary.toImage(pixelRatio: 1080 / boundary.size.width);
  }

  @override
  Future<void> benchExit() => _exitToLibrary();

  static GameScreenState? current;

  /// How long the game that closed last was played.
  static Duration lastSession = Duration.zero;

  Future<void> close() => _exitToLibrary();

  @visibleForTesting
  bool get pausedForTest => _paused;

  @visibleForTesting
  Set<PadButton> get externalForTest => _external.buttons;

  bool _online = false;

  void _checkOnline() {
    final online = core.onlineSession;
    if (online == _online) return;
    _online = online;
    if (online) {
      _fastForward = false;
    }
    _syncSpeed();
    showToast(online ? 'Online Play Started' : 'Online Play Ended');
  }

  List<StreamSubscription<Object?>> _raSubs = const [];

  bool _blockedHardcore() {
    if (!RetroAchievements.instance.hardcoreActive) return false;
    showToast('Not available in Hardcore mode');
    return true;
  }

  bool _blockedOnline() {
    if (!_online) return false;
    showToast('Not available while playing online');
    return true;
  }

  static const _background = MethodChannel('orbit/background');
  late final AppLifecycleListener _life;
  Timer? _backgroundLoop;
  bool _resumeWithMenu = false;

  void _onInactive() {
    if (_core == null || _paused || _online) return;
    if (!store.settings.pauseWhenInactive) return;
    if (MediaQuery.sizeOf(context).shortestSide < 600) return;
    _openPauseMenu();
  }

  Future<void> _note() async {
    if (!store.settings.journal || benchSeconds > 0) return;
    await store.journal.add(
      widget.game,
      start: _startedAt,
      played: Duration(seconds: _played.round()),
      png: await _thumbnail(),
    );
  }

  void _onHide() {
    if (_core == null) return;
    unawaited(_note());
    if (_online) {
      _keepPlayingInBackground();
      return;
    }
    if (_paused) {
      unawaited(saveState(StateKind.auto));
      return;
    }
    _resumeWithMenu = true;
    setState(() => _paused = true);
    core.pauseAudio();
    unawaited(saveState(StateKind.auto));
  }

  void _onShow() {
    _stopBackgroundLoop();
    if (_resumeWithMenu) {
      _resumeWithMenu = false;
      setState(() => _paused = false);
      core.startAudio();
      _openPauseMenu();
    }
  }

  void _keepPlayingInBackground() {
    unawaited(_background.invokeMethod<double>('begin').catchError((_) => 0.0));
    final clock = Stopwatch()..start();
    var debt = 0.0;
    var last = Duration.zero;
    _backgroundLoop?.cancel();
    _backgroundLoop = Timer.periodic(const Duration(milliseconds: 8), (t) {
      final now = clock.elapsed;
      debt += (now - last).inMicroseconds / 1e6 * core.fps;
      last = now;
      while (debt >= 1) {
        core.runFrame();
        debt -= 1;
      }
      if (now > const Duration(seconds: 30) || !core.onlineSession) {
        _stopBackgroundLoop();
        _resumeWithMenu = true;
        _paused = true;
        core.pauseAudio();
      }
    });
  }

  void _stopBackgroundLoop() {
    if (_backgroundLoop == null) return;
    _backgroundLoop?.cancel();
    _backgroundLoop = null;
    unawaited(_background.invokeMethod<void>('end').catchError((_) {}));
  }

  void _pollExternal() {
    final before = _external;
    final names = [for (var i = 0; i < GamePads.count; i++) GamePads.name(i)];
    final pads = assignPads(store.settings.controllers, names);
    final controller = pads[0] != null;
    if (controller != _controllerMode && mounted) {
      setState(() => _controllerMode = controller);
    }
    final system = widget.game.system;
    final maps = store.settings.inputMaps;
    final padMap = maps['pad.${system.name}'];
    _external = readExternalInput(
      system,
      pad: pads[0],
      padMap: padMap,
      keyMap: maps['key.${system.name}'],
    );
    for (final a in _external.actions.difference(before.actions)) {
      _skinAction(a, true);
    }
    for (final a in before.actions.difference(_external.actions)) {
      _skinAction(a, false);
    }
    if (_external.stickX != before.stickX ||
        _external.stickY != before.stickY) {
      _setStick(_external.stickX, _external.stickY);
    }
    var menu = _external.menu && !before.menu;
    for (var port = 1; port < 4; port++) {
      final pad = pads[port];
      final input = pad == null
          ? ExternalInput.none
          : readPlayerInput(system, pad, padMap: padMap);
      final last = _others[port] ?? ExternalInput.none;
      if (input.buttons.length != last.buttons.length ||
          !input.buttons.containsAll(last.buttons)) {
        core.setPlayerPressed(port, input.buttons);
      }
      if (input.stickX != last.stickX || input.stickY != last.stickY) {
        core.setPlayerStick(port, input.stickX, input.stickY);
      }
      if (input.menu && !last.menu) menu = true;
      _others[port] = input;
    }
    if (menu) _openPauseMenu();
  }

  final Map<int, ExternalInput> _others = {};

  bool _controllerMode = false;

  Offset? _dragOffset;

  String _offsetKey(bool landscape) =>
      '${widget.game.system.name}.${landscape ? 'landscape' : 'portrait'}';

  Offset _savedOffset(bool landscape) {
    final v = store.settings.screenOffsets[_offsetKey(landscape)];
    return v == null || v.length < 2 ? Offset.zero : Offset(v[0], v[1]);
  }

  Widget _controllerLayout(
    BuildContext context,
    Widget screen,
    bool landscape,
  ) {
    final size = MediaQuery.sizeOf(context);
    final saved = _savedOffset(landscape);
    final offset =
        _dragOffset ?? Offset(saved.dx * size.width, saved.dy * size.height);
    return Stack(
      children: [
        Positioned.fill(
          child: SafeArea(
            minimum: EdgeInsets.only(top: landscape ? _barRoom : 0),
            child: Center(
              child: Transform.translate(
                offset: offset,
                child: GestureDetector(
                  onLongPressStart: (_) {
                    HapticFeedback.mediumImpact();
                    setState(() => _dragOffset = offset);
                  },
                  onLongPressMoveUpdate: (d) => setState(
                    () => _dragOffset = Offset(
                      (offset.dx + d.offsetFromOrigin.dx).clamp(
                        -size.width / 2,
                        size.width / 2,
                      ),
                      (offset.dy + d.offsetFromOrigin.dy).clamp(
                        -size.height / 2,
                        size.height / 2,
                      ),
                    ),
                  ),
                  onLongPressEnd: (_) {
                    final o = _dragOffset ?? offset;
                    store.settings.screenOffsets[_offsetKey(landscape)] = [
                      o.dx / size.width,
                      o.dy / size.height,
                    ];
                    store.save();
                    setState(() => _dragOffset = null);
                  },
                  onDoubleTap: () {
                    store.settings.screenOffsets.remove(_offsetKey(landscape));
                    store.save();
                    setState(() => _dragOffset = null);
                  },
                  child: AnimatedScale(
                    scale: _dragOffset == null ? 1 : 0.97,
                    duration: const Duration(milliseconds: 120),
                    child: AspectRatio(aspectRatio: _aspect, child: screen),
                  ),
                ),
              ),
            ),
          ),
        ),
        ..._overlays(context),
        Positioned(
          top: MediaQuery.paddingOf(context).top + 8,
          right: MediaQuery.paddingOf(context).right + 12,
          child: _CornerMenuButton(onTap: _openPauseMenu),
        ),
      ],
    );
  }

  void _mirror() {
    final topOnly =
        widget.game.system.hasDualScreen && store.settings.airplayTopScreenOnly;
    ExternalDisplay.instance.show(
      core.frameAddress,
      core.width,
      topOnly ? core.height ~/ 2 : core.height,
      fill: store.settings.airplayFullScreen,
    );
  }

  void _skinAction(String action, bool down) {
    switch (action) {
      case 'fastForward':
        if (down && _blockedOnline()) return;
        setState(() => _fastForward = down);
        _syncSpeed();
      case 'toggleFastForward' when down:
        toggleFastForward();
      case 'quickSave' when down:
        quickSave();
      case 'quickLoad' when down:
        quickLoad();
      case 'screenshot' when down:
        takeScreenshot();
      case 'split' when down:
        _split();
      case 'microphone' || 'blow':
        _core?.micBlow = down;
    }
  }

  void _present() {
    if (_decoding) return;
    _decoding = true;
    ui.decodeImageFromPixels(
      Uint8List.fromList(core.frameBuffer),
      core.width,
      core.height,
      ui.PixelFormat.rgba8888,
      (img) {
        _decoding = false;
        if (!mounted) return;
        _setFrame(img);
      },
    );
  }

  @override
  void dispose() {
    if (current == this) current = null;
    lastSession = Duration(seconds: _played.round());
    _frameNote.dispose();
    if (_core?.supportsLink ?? false) unawaited(LinkCable.instance.close(core));
    _life.dispose();
    Hinge.instance.status.removeListener(_onHinge);
    Hinge.instance.fold.removeListener(_onHinge);
    if (Handoff.instance.snapshot == _handOff) {
      Handoff.instance.snapshot = null;
      unawaited(Handoff.instance.stop());
    }
    _stopBackgroundLoop();
    _ticker.dispose();
    ExternalDisplay.instance.hide();
    ExternalDisplay.instance.setActive(false);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _unlockSub?.cancel();
    for (final sub in _raSubs) {
      sub.cancel();
    }
    _bannerTimer?.cancel();
    if (_core?.achievements != null) RetroAchievements.instance.endGame();
    _core?.dispose();
    CoverMaker.instance.release();
    if (_claimed) unawaited(OrbitWindows.instance.release(widget.game.system));
    _toastTimer?.cancel();
    _longPress?.cancel();
    _frame?.dispose();
    super.dispose();
  }

  double get _aspect {
    final c = _core;
    if (c == null || c.height == 0) {
      return widget.game.system.screenSize.aspectRatio;
    }
    return c.width / c.height;
  }

  void _showUnlock(Achievement a) {
    HapticFeedback.mediumImpact();
    _bannerTimer?.cancel();
    setState(() => _banner = a);
    _bannerTimer = Timer(
      const Duration(seconds: 4),
      () => mounted ? setState(() => _banner = null) : null,
    );
  }

  void showToast(
    String text, {
    bool confirmation = false,
    Duration duration = const Duration(milliseconds: 1400),
  }) {
    if (confirmation && !store.settings.toastNotifications) return;
    _toastTimer?.cancel();
    setState(() => _toast = text);
    _toastTimer = Timer(
      duration,
      () => mounted ? setState(() => _toast = null) : null,
    );
  }

  Future<Uint8List?> _thumbnail() async {
    final img = _frame;
    if (img == null) return null;
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  Future<SaveState> saveState(StateKind kind) async {
    return store.addState(
      widget.game.id,
      kind,
      core.saveState(),
      await _thumbnail(),
    );
  }

  Future<bool> loadState(SaveState s) async {
    _replay?.clear();
    _speedrun?.practice ??= 'A state was loaded';
    await saveState(StateKind.auto);
    try {
      core.loadState(await store.stateFile(s).readAsBytes());
    } on FormatException {
      showToast("Couldn't Load State");
      return false;
    } on FileSystemException {
      showToast("Couldn't Load State");
      return false;
    }
    _present();
    return true;
  }

  Future<void> quickSave() async {
    if (_blockedOnline()) return;
    await saveState(StateKind.quick);
    HapticFeedback.mediumImpact();
    showToast('Quick Saved', confirmation: true);
  }

  Future<void> quickLoad() async {
    if (_blockedOnline() || _blockedHardcore()) return;
    final q = store
        .statesFor(widget.game.id, kind: StateKind.quick)
        .firstOrNull;
    if (q == null) {
      showToast('No Quick Save yet');
      return;
    }
    if (!await loadState(q)) return;
    HapticFeedback.mediumImpact();
    showToast('Quick Loaded', confirmation: true);
  }

  void toggleFastForward() {
    if (_blockedOnline()) return;
    setState(() => _fastForward = !_fastForward);
    _syncSpeed();
    showToast(
      _fastForward
          ? 'Fast Forward ${_ffSpeed.toStringAsFixed(0)}×'
          : 'Normal Speed',
    );
  }

  Future<void> takeScreenshot() async {
    final png = await _thumbnail();
    if (png == null) return;
    final f = File(
      '${store.exportsDir.path}/${widget.game.name}-${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await f.writeAsBytes(png);
    final saved = await savePhoto(
      f.path,
      album: store.settings.screenshotAlbum ? 'Retrova' : null,
    );
    if (!mounted) return;
    if (saved) {
      await f.delete();
      showToast('Screenshot Saved', confirmation: true);
    } else {
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path)]));
    }
  }

  Future<void> _exitToLibrary() async {
    if (_core == null) return;
    if (_timed) {
      if (mounted) await _leave();
      return;
    }
    await saveState(StateKind.auto);
    await CoverMaker.instance.keepFrame(store, widget.game, _frame);
    await store.saveFile(widget.game).writeAsBytes(core.exportSaveFile());
    if (mounted) await _leave();
    if (benchSeconds == 0) unawaited(CloudSync.instance.syncIfEnabled(store));
  }

  Future<void> _leave([FinishedRun? run]) async {
    if (_core != null) await _note();
    if (!mounted) return;
    final windows = OrbitWindows.instance;
    if (windows.isGameWindow && !Navigator.of(context).canPop()) {
      await windows.close();
    } else {
      Navigator.of(context).pop(run);
    }
  }

  EdgeInsets Function(Size)? _menuInsets() {
    final size = MediaQuery.sizeOf(context);
    final landscape = size.width > size.height;
    if (_foldAcross(context)) {
      final fold = _foldY(context);
      return (_) => EdgeInsets.only(top: fold + 8);
    }
    final skin = _controllerMode
        ? store.controllerSkinFor(widget.game, landscape: landscape)
        : store.skinFor(widget.game.system, landscape: landscape);
    final rep = skin?.forOrientation(
      landscape: landscape,
      large: Hinge.instance.unfolded,
    );
    if (rep?.menuInsets == null) return null;
    return rep!.menuInsetsFor;
  }

  Future<void> _openPauseMenu() async {
    final online = _online;
    if (!online) {
      setState(() => _paused = true);
      core.pauseAudio();
    }
    final action = await showPauseMenu(
      context,
      game: widget.game,
      fastForward: _fastForward,
      holding: _held.isNotEmpty,
      placement: store.settings.pausePlacement,
      background: _frame,
      achievements: RetroAchievements.instance.gameTitle != null,
      challenge: _timed,
      clips: _replay != null,
      link: core.supportsLink && !_timed ? core.linkState : null,
      speedrun: _speedrun != null,
      menuInsets: _menuInsets(),
    );
    if (!mounted) return;
    switch (action) {
      case PauseAction.saveState when _blockedOnline():
        break;
      case PauseAction.saveState:
        await Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => SaveStatesScreen(
              game: widget.game,
              mode: StatesMode.save,
              host: this,
            ),
          ),
        );
      case PauseAction.newState when _blockedOnline():
        break;
      case PauseAction.newState:
        await saveState(StateKind.manual);
        HapticFeedback.mediumImpact();
        showToast('State Saved', confirmation: true);
      case PauseAction.loadPicked when _blockedOnline() || _blockedHardcore():
        break;
      case PauseAction.loadPicked:
        final picked = store
            .statesFor(widget.game.id)
            .where((s) => s.id == pickedStateId)
            .firstOrNull;
        if (picked != null &&
            !store.isCompatible(picked) &&
            !await confirm(
              context,
              'Incompatible Save State',
              'This state was made with ${picked.core ?? 'an earlier core'} '
                  '${picked.coreVersion}, so it may not load correctly.',
              action: 'Load Anyway',
            )) {
          break;
        }
        if (picked != null && await loadState(picked)) {
          showToast('State Loaded', confirmation: true);
        }
      case PauseAction.loadState when _blockedOnline() || _blockedHardcore():
        break;
      case PauseAction.loadState:
        await Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => SaveStatesScreen(
              game: widget.game,
              mode: StatesMode.load,
              host: this,
            ),
          ),
        );
      case PauseAction.cheats when _blockedOnline() || _blockedHardcore():
        break;
      case PauseAction.cheats:
        await Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (_) => CheatsScreen(game: widget.game, core: core),
          ),
        );
        _syncCheats();
      case PauseAction.fastForward:
        if (!_blockedOnline()) toggleFastForward();
      case PauseAction.fastForwardSpeed:
        _fastForward = true;
        showToast('Fast Forward ${_ffSpeed.toStringAsFixed(0)}×');
      case PauseAction.gameSpeed:
        _fastForward = false;
        final speed = store.settings.gameSpeed;
        if (speed < 1) _speedrun?.practice ??= 'Played in slow motion';
        showToast(speed == 1 ? 'Normal Speed' : 'Slow Motion $speed×');
      case PauseAction.speedrun when _blockedOnline():
        break;
      case PauseAction.speedrun:
        await _speedrunMenu();
      case PauseAction.holdButtons:
        if (_held.isNotEmpty) {
          _latchedNow = null;
          setState(() => _held = {});
          showToast('Released held buttons');
        } else {
          setState(() => _holdMode = true);
        }
      case PauseAction.achievements:
        await Navigator.push(
          context,
          CupertinoPageRoute<void>(builder: (_) => const AchievementsScreen()),
        );
      case PauseAction.screenshot:
        await takeScreenshot();
      case PauseAction.saveClip:
        await _saveClip();
      case PauseAction.linkCable:
        await _linkMenu();
      case PauseAction.exit:
        await _exitToLibrary();
        return;
      case PauseAction.resume:
      case null:
        break;
    }
    if (!mounted) return;
    setState(() => _paused = false);
    _syncSpeed();
    if (!online) core.startAudio();
  }

  Future<void> _speedrunMenu() async {
    final go = await showSpeedrun(context, widget.game, run: _speedrun);
    if (!mounted || go == null) return;
    if (go == SpeedrunChoice.stop) {
      setState(() => _speedrun = null);
      return;
    }
    final plan = store.settings.speedruns[widget.game.id]!;
    plan.attempts++;
    await store.save();
    if (!mounted) return;
    if (go == SpeedrunChoice.reset) {
      core.reset();
      _replay?.clear();
    }
    final cheats = store.cheatsFor(widget.game.id).any((c) => c.enabled);
    setState(() {
      _speedrun = SpeedrunRun(plan, core.fps)
        ..practice = cheats
            ? 'Cheats are on'
            : store.settings.gameSpeed < 1
            ? 'Played in slow motion'
            : null;
    });
  }

  void _split() {
    final run = _speedrun;
    if (run == null || run.done) return;
    run.split();
    HapticFeedback.mediumImpact();
    setState(() {});
    unawaited(store.save());
  }

  void _onMenuDown() {
    _menuDown = true;
    _menuGestureUsed = false;
    if (_holdMode) {
      setState(() {
        _held = {..._holdPick};
        _latchedNow = null;
        _holdPick.clear();
        _holdMode = false;
      });
      _menuGestureUsed = true;
      showToast(
        _held.isEmpty
            ? 'Nothing held'
            : 'Holding ${_held.map((b) => b.label).join(' + ')}',
      );
    }
  }

  void _onMenuUp() {
    _menuDown = false;
    _longPress?.cancel();
    if (!_menuGestureUsed) _openPauseMenu();
  }

  bool get _gesturesOn => store.settings.menuGestures && _menuDown;

  void _gesturePointerDown(PointerDownEvent e) {
    if (!_gesturesOn) return;
    _gestureStart = e.localPosition;
    _longPress?.cancel();
    _longPress = Timer(const Duration(milliseconds: 600), () {
      _menuGestureUsed = true;
      _gestureStart = null;
      quickLoad();
    });
  }

  void _gesturePointerMove(PointerMoveEvent e) {
    final start = _gestureStart;
    if (!_gesturesOn || start == null) return;
    if ((e.localPosition.dx - start.dx).abs() > 60) {
      _longPress?.cancel();
      _gestureStart = null;
      _menuGestureUsed = true;
      toggleFastForward();
    }
  }

  void _gesturePointerUp(PointerUpEvent e) {
    if (!_gesturesOn || _gestureStart == null) return;
    _longPress?.cancel();
    _gestureStart = null;
    final now = DateTime.now();
    if (_lastTap != null &&
        now.difference(_lastTap!) < const Duration(milliseconds: 350)) {
      _lastTap = null;
      _menuGestureUsed = true;
      quickSave();
    } else {
      _lastTap = now;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = StoreScope.of(context).settings;
    ScreenFilters.help = settings.colorHelp;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _openPauseMenu();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: RepaintBoundary(
          key: _clipKey,
          child: _TouchDots(
            enabled: store.settings.showTouches,
            child: ValueListenableBuilder(
              valueListenable: ExternalDisplay.instance.connected,
              builder: (context, onTV, _) => OrientationBuilder(
                builder: (context, o) {
                  final landscape = o == Orientation.landscape;
                  final gestures = Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: _gesturePointerDown,
                    onPointerMove: _gesturePointerMove,
                    onPointerUp: _gesturePointerUp,
                    child: const SizedBox.expand(),
                  );
                  final skin = _controllerMode && !onTV
                      ? store.controllerSkinFor(
                          widget.game,
                          landscape: landscape,
                        )
                      : store.skinFor(widget.game.system, landscape: landscape);
                  if (skin != null) {
                    return Stack(
                      children: [
                        Positioned.fill(
                          child: ValueListenableBuilder(
                            valueListenable: _frameNote,
                            builder: (context, frame, _) => SkinView(
                              skin: skin,
                              landscape: landscape,
                              large: Hinge.instance.unfolded,
                              frame: onTV ? null : frame,
                              aspect: _aspect,
                              opacity: settings.skinOpacity,
                              haptics: settings.buttonHaptics,
                              stickHaptics: settings.stickHaptics,
                              filter: _filterName(settings),
                              debug: settings.skinDebugging,
                              reverseScreens: settings.reverseScreens,
                              onChanged: _onButtons,
                              onMenuDown: _onMenuDown,
                              onMenuUp: _onMenuUp,
                              onStick: (x, y) => _setStick(x, y),
                              onTouch: (x, y, down) =>
                                  _setTouch(x, y, down: down),
                              onAction: _skinAction,
                              screenOverlay: gestures,
                            ),
                          ),
                        ),
                        if (onTV)
                          const IgnorePointer(child: Center(child: _OnTV())),
                        ..._overlays(context),
                      ],
                    );
                  }
                  final dsOnTV = onTV && widget.game.system.hasDualScreen;
                  final screen = dsOnTV
                      ? AspectRatio(
                          aspectRatio: _aspect * 2,
                          child: _TouchScreen(
                            onTouch: (x, y, down) =>
                                _setTouch(x, 0.5 + y / 2, down: down),
                            child: _BottomScreen(frame: _frameNote),
                          ),
                        )
                      : onTV
                      ? const _OnTV()
                      : Listener(
                          onPointerDown: _gesturePointerDown,
                          onPointerMove: _gesturePointerMove,
                          onPointerUp: _gesturePointerUp,
                          child: widget.game.system.hasDualScreen
                              ? AspectRatio(
                                  aspectRatio: _aspect,
                                  child: _TouchScreen(
                                    onTouch: (x, y, down) => _setTouch(
                                      x,
                                      settings.reverseScreens
                                          ? (y + 0.5) % 1.0
                                          : y,
                                      down: down,
                                    ),
                                    child: _GameView(
                                      frame: _frameNote,
                                      aspect: _aspect,
                                      filter: _filterName(settings),
                                      swapHalves: settings.reverseScreens,
                                    ),
                                  ),
                                )
                              : _GameView(
                                  frame: _frameNote,
                                  aspect: _aspect,
                                  filter: _filterName(settings),
                                ),
                        );
                  if (_controllerMode && !onTV) {
                    return _controllerLayout(context, screen, landscape);
                  }
                  final fold = _foldAcross(context) && !onTV;
                  final ds = widget.game.system.hasDualScreen;
                  final padHeight = _padHeight(
                    context,
                    fold: fold ? _foldY(context) : null,
                  );
                  final bigTop =
                      ds &&
                      !fold &&
                      !landscape &&
                      !onTV &&
                      settings.dsLargeTop &&
                      Hinge.instance.unfolded;
                  final pad = ControllerPad(
                    system: widget.game.system,
                    landscape: landscape || bigTop,
                    opacity: settings.skinOpacity,
                    haptics: settings.buttonHaptics,
                    stickHaptics: settings.stickHaptics,
                    theme: skinIdFor(settings, widget.game),
                    latched: _holdMode ? _holdPick : _latched,
                    highlightLatched: true,
                    oneHand: landscape || bigTop || fold
                        ? OneHand.off
                        : settings.oneHand,
                    onChanged: _onButtons,
                    onMenuDown: _onMenuDown,
                    onMenuUp: _onMenuUp,
                    onStick: (x, y) => _setStick(x, y),
                  );
                  if (bigTop) {
                    final size = MediaQuery.sizeOf(context);
                    final insets = MediaQuery.paddingOf(context);
                    final split =
                        insets.top +
                        math.min(
                          (size.width - insets.horizontal) / (_aspect * 2),
                          size.height * 0.55,
                        );
                    return _foldLayout(context, screen, pad, split: split);
                  }
                  final retro = onTV
                      ? null
                      : RetroSkin.byId(skinIdFor(settings, widget.game));
                  if (retro != null) {
                    final rect = _retroScreenRect(
                      context,
                      retro,
                      landscape: landscape,
                      padHeight: padHeight,
                    );
                    final light =
                        !(retro.tv && !landscape) &&
                        retro.shell.computeLuminance() > 0.45;
                    return AnnotatedRegion<SystemUiOverlayStyle>(
                      value: light
                          ? SystemUiOverlayStyle.dark
                          : SystemUiOverlayStyle.light,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: RetroShellPainter(
                                  skin: retro,
                                  screen: rect,
                                  landscape: landscape,
                                  deckTop: landscape
                                      ? null
                                      : MediaQuery.sizeOf(context).height -
                                            padHeight,
                                ),
                              ),
                            ),
                          ),
                          Positioned.fromRect(
                            rect: rect,
                            child: retro.tv && !landscape
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: screen,
                                  )
                                : screen,
                          ),
                          if (retro.tv)
                            Positioned.fromRect(
                              rect: rect,
                              child: const IgnorePointer(
                                child: RepaintBoundary(
                                  child: CustomPaint(
                                    painter: CrtGlassPainter(),
                                  ),
                                ),
                              ),
                            ),
                          if (!_booted)
                            Positioned.fromRect(
                              rect: rect,
                              child: RetroBoot(
                                skin: retro,
                                onDone: () => setState(() => _booted = true),
                              ),
                            ),
                          if (landscape)
                            Positioned.fill(child: SafeArea(child: pad))
                          else
                            Positioned(
                              left: MediaQuery.paddingOf(context).left,
                              right: MediaQuery.paddingOf(context).right,
                              bottom: 0,
                              height: padHeight,
                              child: pad,
                            ),
                          ..._overlays(context),
                        ],
                      ),
                    );
                  }
                  return Stack(
                    children: [
                      if (landscape)
                        Positioned.fromRect(
                          rect: dsOnTV
                              ? Offset.zero & MediaQuery.sizeOf(context)
                              : Rect.fromLTRB(
                                  _landscapeArea(context).left,
                                  _barRoom,
                                  _landscapeArea(context).right,
                                  MediaQuery.sizeOf(context).height,
                                ),
                          child: Center(
                            child: _landscapeBox(context, screen, dsOnTV),
                          ),
                        )
                      else
                        Positioned(
                          left: MediaQuery.paddingOf(context).left,
                          right: MediaQuery.paddingOf(context).right,
                          top: MediaQuery.paddingOf(context).top + _barRoom,
                          bottom: padHeight,
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: dsOnTV
                                ? screen
                                : AspectRatio(
                                    aspectRatio: _aspect,
                                    child: screen,
                                  ),
                          ),
                        ),
                      if (landscape)
                        Positioned.fill(child: SafeArea(child: pad))
                      else
                        Positioned(
                          left: MediaQuery.paddingOf(context).left,
                          right: MediaQuery.paddingOf(context).right,
                          bottom: 0,
                          height: padHeight,
                          child: pad,
                        ),
                      ..._overlays(context),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool _booted = false;

  /// Whether this is a Game Boy Color game.
  bool _inColor = false;

  String _filterName(OrbitSettings s) {
    const green = 'Original Game Boy', color = 'Handheld LCD';
    final system = widget.game.system;
    if (s.screenFilters.containsKey(system.name) || s.screenFilter != 'Off') {
      final chosen = s.filterFor(system);
      // Signal is played by colour, so it is never shown in green.
      return chosen == green && CoverMaker.drawn(widget.game) ? color : chosen;
    }
    final name =
        RetroSkin.byId(skinIdFor(s, widget.game))?.defaultFilter ?? 'Off';
    return name == green && _inColor ? color : name;
  }

  Rect _retroScreenRect(
    BuildContext context,
    RetroSkin skin, {
    required bool landscape,
    required double padHeight,
  }) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final si = skin.screenInsets;
    final area = landscape
        ? _landscapeArea(context)
        : Rect.fromLTRB(
            pad.left + si.left,
            pad.top + math.max(si.top, _barRoom),
            size.width - pad.right - si.right,
            size.height - padHeight - si.bottom,
          );
    var w = area.width, h = w / _aspect;
    if (h > area.height) {
      h = area.height;
      w = h * _aspect;
    }
    return Rect.fromLTWH(
      area.center.dx - w / 2,
      landscape ? area.center.dy - h / 2 : area.top,
      w,
      h,
    );
  }

  /// Room kept free above the picture for the clock of a run, so that it never
  /// covers the score the game itself shows there.
  double get _barRoom => _timed || _speedrun != null ? 42 : 0;

  Rect _landscapeArea(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final safe = Size(size.width - pad.horizontal, size.height - pad.vertical);
    final side = landscapeSide(safe);
    if (side == null) {
      return Rect.fromLTRB(
        pad.left,
        math.max(22, pad.top + _barRoom),
        size.width - pad.right,
        size.height - 22,
      );
    }
    return Rect.fromLTRB(
      pad.left + side,
      math.max(22, pad.top + _barRoom),
      size.width - pad.right - side,
      size.height - 22,
    );
  }

  Widget _landscapeBox(BuildContext context, Widget screen, bool raw) {
    if (raw) return screen;
    final area = _landscapeArea(context);
    var w = area.width, h = w / _aspect;
    if (h > area.height) {
      h = area.height;
      w = h * _aspect;
    }
    return SizedBox(width: w, height: h, child: screen);
  }

  double _foldY(BuildContext context) =>
      Hinge.instance.fold.value?.center.dy ??
      MediaQuery.sizeOf(context).height / 2;

  double _padHeight(BuildContext context, {double? fold}) {
    final size = MediaQuery.sizeOf(context);
    if (fold != null) return size.height - fold;
    final phone = size.height * 0.46;
    if (size.shortestSide < 600) return phone;
    final picture =
        (size.width - MediaQuery.paddingOf(context).horizontal) / _aspect;
    final rest = size.height - MediaQuery.paddingOf(context).top - picture;
    return rest.clamp(300.0, math.min(440.0, phone));
  }

  Size? _foldCheckedFor;

  bool _foldAcross(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    if (_foldCheckedFor != size) {
      _foldCheckedFor = size;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => Hinge.instance.refresh(),
      );
    }
    if (!Hinge.instance.unfolded) return false;
    final f = Hinge.instance.fold.value;
    return f == null ? size.height > size.width : f.width > f.height;
  }

  Widget _foldLayout(
    BuildContext context,
    Widget screen,
    Widget pad, {
    double? split,
  }) {
    final size = MediaQuery.sizeOf(context);
    final f = Hinge.instance.fold.value;
    final fold = split ?? (f != null ? f.center.dy : size.height / 2);
    final insets = MediaQuery.paddingOf(context);
    final top = insets.top;
    final ds = widget.game.system.hasDualScreen;
    final reversed = store.settings.reverseScreens;
    Widget dsScreen({required bool lower}) {
      final view = AspectRatio(
        aspectRatio: _aspect * 2,
        child: _BottomScreen(frame: _frameNote, top: !lower),
      );
      if (!lower) {
        return Listener(
          onPointerDown: _gesturePointerDown,
          onPointerMove: _gesturePointerMove,
          onPointerUp: _gesturePointerUp,
          child: view,
        );
      }
      return AspectRatio(
        aspectRatio: _aspect * 2,
        child: _TouchScreen(
          onTouch: (x, y, down) => _setTouch(x, 0.5 + y / 2, down: down),
          child: _BottomScreen(frame: _frameNote),
        ),
      );
    }

    return Stack(
      children: [
        Positioned(
          left: insets.left,
          right: insets.right,
          top: top + _barRoom,
          height: fold - top - _barRoom,
          child: Center(
            child: ds
                ? dsScreen(lower: reversed)
                : AspectRatio(aspectRatio: _aspect, child: screen),
          ),
        ),
        if (ds)
          Positioned(
            left: insets.left,
            right: insets.right,
            top: fold,
            bottom: 0,
            child: Center(
              child: FractionallySizedBox(
                heightFactor: 0.72,
                child: dsScreen(lower: !reversed),
              ),
            ),
          ),
        Positioned(
          left: insets.left,
          right: insets.right,
          top: fold,
          bottom: 0,
          child: ds
              ? SafeArea(top: false, left: false, right: false, child: pad)
              : pad,
        ),
        ..._overlays(context),
      ],
    );
  }

  List<Widget> _overlays(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top + 8;
    final banner = _banner;
    return [
      if (_timed && _core != null && !_clipping)
        Positioned(
          top: top - 6,
          left: 0,
          right: 0,
          child: IgnorePointer(child: Center(child: _RunBar(this))),
        ),
      if (_speedrun != null && _core != null && !_clipping)
        Positioned(
          top: top - 6,
          left: 0,
          right: 0,
          child: Center(
            child: SpeedrunBar(
              run: _speedrun!,
              frame: _frameNote,
              onSplit: _split,
            ),
          ),
        ),
      Positioned(
        left: 16,
        right: 16,
        top: top,
        child: HudSlot(
          child: banner == null
              ? null
              : Glass(
                  key: ValueKey(banner),
                  radius: 20,
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      AchievementBadge(banner.badgeUrl),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Achievement Unlocked',
                              style: TextStyle(
                                fontSize: 12,
                                color: OrbitColors.glow,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              banner.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${banner.points} pts',
                        style: const TextStyle(color: OrbitColors.textDim),
                      ),
                    ],
                  ),
                ),
        ),
      ),
      Positioned(
        left: 24,
        right: 24,
        top: MediaQuery.sizeOf(context).height * 0.18,
        child: HudSlot(
          from: const Offset(0, 0.08),
          child: _holdMode ? const _HoldBanner() : null,
        ),
      ),
      Positioned(
        top: top,
        right: 12,
        child: HudSlot(
          from: const Offset(0.3, 0),
          child: !_fastForward
              ? null
              : Glass(
                  key: const ValueKey('ff'),
                  blur: false,
                  radius: 14,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  child: Text(
                    '${_ffSpeed.toStringAsFixed(0)}× ▶▶',
                    style: const TextStyle(
                      color: OrbitColors.glow,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: top + 32,
        child: Center(
          child: HudSlot(
            child: _toast == null
                ? null
                : Glass(
                    key: ValueKey(_toast),
                    radius: 18,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    child: Text(
                      _toast!,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
          ),
        ),
      ),
    ];
  }
}

class _OnTV extends StatelessWidget {
  const _OnTV();

  @override
  Widget build(BuildContext context) => const Column(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(CupertinoIcons.tv, size: 44, color: OrbitColors.textDim),
      SizedBox(height: 10),
      Text(
        'Playing on TV',
        style: TextStyle(
          color: OrbitColors.textDim,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );
}

class _GameView extends StatelessWidget {
  const _GameView({
    required this.frame,
    required this.aspect,
    this.filter = 'Off',
    this.swapHalves = false,
  });
  final ValueListenable<ui.Image?> frame;
  final double aspect;
  final String filter;

  final bool swapHalves;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: aspect,
    child: RepaintBoundary(
      child: ValueListenableBuilder(
        valueListenable: frame,
        builder: (context, f, _) => _picture(f),
      ),
    ),
  );

  Widget _picture(ui.Image? f) {
    return SizedBox.expand(
      child: f == null
          ? const ColoredBox(color: Colors.black)
          : ScreenFilter(
              filter: filter,
              rows: f.height,
              columns: f.width,
              child: swapHalves
                  ? CustomPaint(painter: _SwappedPainter(f))
                  : RawImage(
                      image: f,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.none,
                    ),
            ),
    );
  }
}

class _SwappedPainter extends CustomPainter {
  _SwappedPainter(this.image);
  final ui.Image image;

  @override
  void paint(Canvas canvas, Size size) {
    final w = image.width.toDouble(), h = image.height / 2;
    final paint = Paint()..filterQuality = FilterQuality.none;
    final half = Size(size.width, size.height / 2);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, h, w, h),
      Offset.zero & half,
      paint,
    );
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, w, h),
      Offset(0, half.height) & half,
      paint,
    );
  }

  @override
  bool shouldRepaint(_SwappedPainter old) => old.image != image;
}

class _TouchDots extends StatefulWidget {
  const _TouchDots({required this.enabled, required this.child});
  final bool enabled;
  final Widget child;

  @override
  State<_TouchDots> createState() => _TouchDotsState();
}

class _TouchDotsState extends State<_TouchDots> {
  final Map<int, Offset> _points = {};

  void _set(PointerEvent e, bool down) => setState(
    () =>
        down ? _points[e.pointer] = e.localPosition : _points.remove(e.pointer),
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) => _set(e, true),
      onPointerMove: (e) => _set(e, true),
      onPointerUp: (e) => _set(e, false),
      onPointerCancel: (e) => _set(e, false),
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          IgnorePointer(
            child: CustomPaint(painter: _DotsPainter(_points.values.toList())),
          ),
        ],
      ),
    );
  }
}

class _DotsPainter extends CustomPainter {
  _DotsPainter(this.points);
  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = const Color(0x55FFFFFF);
    final ring = Paint()
      ..color = const Color(0xCCFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final p in points) {
      canvas.drawCircle(p, 22, fill);
      canvas.drawCircle(p, 22, ring);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => true;
}

class _BottomScreen extends StatelessWidget {
  const _BottomScreen({required this.frame, this.top = false});
  final ValueListenable<ui.Image?> frame;

  final bool top;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ValueListenableBuilder(
      valueListenable: frame,
      builder: (context, f, _) => f == null
          ? const ColoredBox(color: Colors.black)
          : CustomPaint(painter: _HalfPainter(f, top), size: Size.infinite),
    ),
  );
}

class _HalfPainter extends CustomPainter {
  _HalfPainter(this.image, this.top);
  final ui.Image image;
  final bool top;

  @override
  void paint(Canvas canvas, Size size) {
    final h = image.height / 2;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, top ? 0 : h, image.width.toDouble(), h),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.none,
    );
  }

  @override
  bool shouldRepaint(_HalfPainter old) => old.image != image || old.top != top;
}

class _TouchScreen extends StatelessWidget {
  const _TouchScreen({required this.onTouch, required this.child});
  final void Function(double x, double y, bool down) onTouch;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    void send(PointerEvent e, bool down) {
      final size = context.size;
      if (size == null || size.isEmpty) return;
      onTouch(
        e.localPosition.dx / size.width,
        e.localPosition.dy / size.height,
        down,
      );
    }

    return Listener(
      onPointerDown: (e) => send(e, true),
      onPointerMove: (e) => send(e, true),
      onPointerUp: (e) => send(e, false),
      onPointerCancel: (e) => send(e, false),
      child: child,
    );
  }
}

class _HoldBanner extends StatelessWidget {
  const _HoldBanner();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Glass(
        radius: 22,
        padding: const EdgeInsets.all(18),
        child: const Column(
          children: [
            OIcon(
              'pin.fill',
              fallback: CupertinoIcons.pin_fill,
              color: OrbitColors.glow,
              size: 28,
            ),
            SizedBox(height: 8),
            Text(
              'Press the buttons to hold',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 4),
            Text(
              'Tap MENU when you are done.',
              style: TextStyle(color: OrbitColors.textDim),
            ),
          ],
        ),
      ),
    );
  }
}

class _RunBar extends StatelessWidget {
  const _RunBar(this.state);
  final GameScreenState state;

  @override
  Widget build(BuildContext context) {
    final fps = state.core.fps;
    // The length in frames is rounded and may be a little over.
    final left = math.min(
      ((state._runLength - state._runFrames) / fps).ceil(),
      state.widget.featured!.seconds,
    );
    final clock = '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}';
    const style = TextStyle(
      fontSize: 17,
      fontWeight: FontWeight.w700,
      color: OrbitColors.text,
      fontFeatures: [ui.FontFeature.tabularFigures()],
      decoration: TextDecoration.none,
    );
    Widget line() => Container(
      width: 1,
      height: 16,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: const Color(0x40FFFFFF),
    );
    final ghost = state._ghost;
    final name = state._ghostName;
    return Semantics(
      label:
          '$left seconds left, score ${state._score}'
          '${ghost == null ? '' : ', $name ${state._ghostScore}'}',
      excludeSemantics: true,
      child: Glass(
        blur: false,
        radius: 18,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              clock,
              style: style.copyWith(
                color: left <= 10 ? const Color(0xFFFFC83D) : OrbitColors.text,
              ),
            ),
            line(),
            Text(groupDigits(state._score), style: style),
            if (ghost != null) ...[
              line(),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 96),
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(
                    fontSize: 14,
                    color: OrbitColors.textDim,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                groupDigits(state._ghostScore),
                style: style.copyWith(color: OrbitColors.ghost),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FrameLoop {
  _FrameLoop(this.onTick);
  final void Function(Duration elapsed) onTick;

  static const _gap = Duration(milliseconds: 12);

  bool _active = false;
  int _run = 0;
  Duration? _origin;
  Timer? _wait;
  final _clock = Stopwatch();

  bool get isActive => _active;

  void start() {
    if (_active) return;
    _active = true;
    _origin = null;
    _request(++_run);
  }

  void stop() {
    _active = false;
    _run++;
    _wait?.cancel();
  }

  void dispose() => stop();

  void _request(int run) {
    SchedulerBinding.instance.scheduleFrameCallback((stamp) {
      if (!_active || run != _run) return;
      _clock
        ..reset()
        ..start();
      final origin = _origin ??= stamp;
      onTick(stamp - origin);
      if (!_active || run != _run) return;
      final left = _gap - _clock.elapsed;
      _wait = Timer(left.isNegative ? Duration.zero : left, () {
        if (_active && run == _run) _request(run);
      });
    });
  }
}

class _CornerMenuButton extends StatelessWidget {
  const _CornerMenuButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Game Menu',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: 44,
        child: Center(
          child: Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0x33FFFFFF),
            ),
            child: const Icon(
              CupertinoIcons.line_horizontal_3,
              size: 17,
              color: Color(0x99FFFFFF),
            ),
          ),
        ),
      ),
    ),
  );
}
