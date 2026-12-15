import 'dart:ffi';

import 'package:ffi/ffi.dart';

class HostApi {
  const HostApi({
    required this.setSystemDir,
    required this.load,
    required this.loadSlot2,
    required this.unload,
    required this.reset,
    required this.setPad,
    required this.setPortPad,
    required this.setPortAnalog,
    required this.setPointer,
    required this.setAnalog,
    required this.runFrame,
    required this.frame,
    required this.frameWidth,
    required this.frameHeight,
    required this.fps,
    required this.sampleRate,
    required this.audioStart,
    required this.audioPause,
    required this.audioSetMuted,
    required this.audioSetVolume,
    required this.audioSetSpeed,
    required this.audioRespectSilentMode,
    required this.audioSession,
    required this.setMicrophone,
    required this.micPush,
    required this.micBlow,
    required this.stateSize,
    required this.stateSave,
    required this.stateLoad,
    required this.saveRam,
    required this.saveRamSize,
    required this.rtc,
    required this.rtcSize,
    required this.systemRam,
    required this.systemRamSize,
    required this.audioCapture,
    required this.audioCaptureData,
    required this.audioCaptureFrames,
    required this.audioCaptureFree,
    required this.linkHost,
    required this.linkJoin,
    required this.linkClose,
    required this.linkState,
    required this.linkPort,
    required this.cheatsReset,
    required this.cheatAdd,
    required this.raBegin,
    required this.raInit,
    required this.raRequestUrl,
    required this.raRequestPost,
    required this.raRequestContentType,
    required this.raHttpDone,
    required this.raUserAgentClause,
    required this.raLoginPassword,
    required this.raLoginToken,
    required this.raLogout,
    required this.raSetHardcore,
    required this.raUnloadGame,
    required this.raIdle,
    required this.raReset,
    required this.raNextEvent,
    required this.raAchievements,
    required this.setOption,
    required this.wfcState,
  });

  final void Function(Pointer<Utf8>) setSystemDir;
  final bool Function(Pointer<Uint8>, int, Pointer<Utf8>) load;
  final bool Function(Pointer<Uint8>, int, Pointer<Utf8>, Pointer<Uint8>, int, Pointer<Utf8>) loadSlot2;
  final void Function() unload;
  final void Function() reset;
  final void Function(int) setPad;
  final void Function(int, int) setPortPad;
  final void Function(int, int, int, int) setPortAnalog;
  final void Function(int, int, bool) setPointer;
  final void Function(int, int, int) setAnalog;
  final void Function() runFrame;
  final Pointer<Uint8> Function() frame;
  final int Function() frameWidth;
  final int Function() frameHeight;
  final double Function() fps;
  final double Function() sampleRate;
  final void Function() audioStart;
  final void Function() audioPause;
  final void Function(bool) audioSetMuted;
  final void Function(double) audioSetVolume;
  final void Function(double) audioSetSpeed;
  final void Function(bool) audioRespectSilentMode;
  final void Function(bool, bool, bool) audioSession;
  final void Function(bool) setMicrophone;
  final void Function(Pointer<Int16>, int) micPush;
  final void Function(bool) micBlow;
  final int Function() stateSize;
  final bool Function(Pointer<Uint8>, int) stateSave;
  final bool Function(Pointer<Uint8>, int) stateLoad;
  final Pointer<Uint8> Function() saveRam;
  final int Function() saveRamSize;
  final Pointer<Uint8> Function() rtc;
  final int Function() rtcSize;
  final Pointer<Uint8> Function() systemRam;
  final int Function() systemRamSize;
  final void Function(bool) audioCapture;
  final Pointer<Int16> Function() audioCaptureData;
  final int Function() audioCaptureFrames;
  final void Function() audioCaptureFree;
  final int Function(int) linkHost;
  final bool Function(Pointer<Utf8>, int) linkJoin;
  final void Function() linkClose;
  final int Function() linkState;
  final int Function() linkPort;
  final void Function() cheatsReset;
  final void Function(int, Pointer<Utf8>) cheatAdd;
  final bool Function(int, Pointer<Utf8>, Pointer<Uint8>, int) raBegin;
  final void Function(Pointer<NativeFunction<Void Function(Int32)>>) raInit;
  final Pointer<Utf8> Function(int) raRequestUrl;
  final Pointer<Utf8> Function(int) raRequestPost;
  final Pointer<Utf8> Function(int) raRequestContentType;
  final void Function(int, Pointer<Utf8>, int, int) raHttpDone;
  final Pointer<Utf8> Function() raUserAgentClause;
  final void Function(Pointer<Utf8>, Pointer<Utf8>) raLoginPassword;
  final void Function(Pointer<Utf8>, Pointer<Utf8>) raLoginToken;
  final void Function() raLogout;
  final void Function(bool) raSetHardcore;
  final void Function() raUnloadGame;
  final void Function() raIdle;
  final void Function() raReset;
  final Pointer<Utf8> Function() raNextEvent;
  final Pointer<Utf8> Function() raAchievements;
  final void Function(Pointer<Utf8>, Pointer<Utf8>) setOption;
  final int Function() wfcState;
}
