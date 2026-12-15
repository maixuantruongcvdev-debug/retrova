// ignore_for_file: non_constant_identifier_names
import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'host_api.dart';

@Native<Void Function(Pointer<Utf8>)>()
external void orbit_set_system_dir(Pointer<Utf8> a0);

@Native<Bool Function(Pointer<Uint8>, Size, Pointer<Utf8>)>()
external bool orbit_load(Pointer<Uint8> a0, int a1, Pointer<Utf8> a2);

@Native<Bool Function(Pointer<Uint8>, Size, Pointer<Utf8>, Pointer<Uint8>, Size, Pointer<Utf8>)>()
external bool orbit_load_slot2(Pointer<Uint8> a0, int a1, Pointer<Utf8> a2, Pointer<Uint8> a3, int a4, Pointer<Utf8> a5);

@Native<Void Function()>()
external void orbit_unload();

@Native<Void Function()>()
external void orbit_reset();

@Native<Void Function(Uint32)>(isLeaf: true)
external void orbit_set_pad(int a0);

@Native<Void Function(UnsignedInt, Uint32)>(isLeaf: true)
external void orbit_set_port_pad(int a0, int a1);

@Native<Void Function(UnsignedInt, UnsignedInt, Int16, Int16)>(isLeaf: true)
external void orbit_set_port_analog(int a0, int a1, int a2, int a3);

@Native<Void Function(Int16, Int16, Bool)>(isLeaf: true)
external void orbit_set_pointer(int a0, int a1, bool a2);

@Native<Void Function(UnsignedInt, Int16, Int16)>(isLeaf: true)
external void orbit_set_analog(int a0, int a1, int a2);

@Native<Void Function()>()
external void orbit_run_frame();

@Native<Pointer<Uint8> Function()>(isLeaf: true)
external Pointer<Uint8> orbit_frame();

@Native<Int Function()>(isLeaf: true)
external int orbit_frame_width();

@Native<Int Function()>(isLeaf: true)
external int orbit_frame_height();

@Native<Double Function()>(isLeaf: true)
external double orbit_fps();

@Native<Double Function()>(isLeaf: true)
external double orbit_sample_rate();

@Native<Void Function()>()
external void orbit_audio_start();

@Native<Void Function()>()
external void orbit_audio_pause();

@Native<Void Function(Bool)>(isLeaf: true)
external void orbit_audio_set_muted(bool a0);

@Native<Void Function(Float)>()
external void orbit_audio_set_volume(double a0);

@Native<Void Function(Double)>()
external void orbit_audio_set_speed(double a0);

@Native<Void Function(Bool)>()
external void orbit_audio_respect_silent_mode(bool a0);

@Native<Void Function(Bool, Bool, Bool)>()
external void orbit_audio_session(bool a0, bool a1, bool a2);

@Native<Void Function(Bool)>()
external void orbit_set_microphone(bool a0);

@Native<Void Function(Pointer<Int16>, Size)>(isLeaf: true)
external void orbit_mic_push(Pointer<Int16> a0, int a1);

@Native<Void Function(Bool)>(isLeaf: true)
external void orbit_mic_blow(bool a0);

@Native<Size Function()>()
external int orbit_state_size();

@Native<Bool Function(Pointer<Uint8>, Size)>()
external bool orbit_state_save(Pointer<Uint8> a0, int a1);

@Native<Bool Function(Pointer<Uint8>, Size)>()
external bool orbit_state_load(Pointer<Uint8> a0, int a1);

@Native<Pointer<Uint8> Function()>(isLeaf: true)
external Pointer<Uint8> orbit_save_ram();

@Native<Size Function()>(isLeaf: true)
external int orbit_save_ram_size();

@Native<Pointer<Uint8> Function()>(isLeaf: true)
external Pointer<Uint8> orbit_rtc();

@Native<Size Function()>(isLeaf: true)
external int orbit_rtc_size();

@Native<Pointer<Uint8> Function()>(isLeaf: true)
external Pointer<Uint8> orbit_system_ram();

@Native<Size Function()>(isLeaf: true)
external int orbit_system_ram_size();

@Native<Void Function(Bool)>(isLeaf: true)
external void orbit_audio_capture(bool a0);

@Native<Pointer<Int16> Function()>(isLeaf: true)
external Pointer<Int16> orbit_audio_capture_data();

@Native<Size Function()>(isLeaf: true)
external int orbit_audio_capture_frames();

@Native<Void Function()>(isLeaf: true)
external void orbit_audio_capture_free();

@Native<Int Function(Int)>()
external int orbit_link_host(int a0);

@Native<Bool Function(Pointer<Utf8>, Int)>()
external bool orbit_link_join(Pointer<Utf8> a0, int a1);

@Native<Void Function()>()
external void orbit_link_close();

@Native<Int Function()>(isLeaf: true)
external int orbit_link_state();

@Native<Int Function()>(isLeaf: true)
external int orbit_link_port();

@Native<Void Function()>()
external void orbit_cheats_reset();

@Native<Void Function(UnsignedInt, Pointer<Utf8>)>()
external void orbit_cheat_add(int a0, Pointer<Utf8> a1);

@Native<Bool Function(Uint32, Pointer<Utf8>, Pointer<Uint8>, Size)>()
external bool orbit_ra_begin(int a0, Pointer<Utf8> a1, Pointer<Uint8> a2, int a3);

@Native<Void Function(Pointer<NativeFunction<Void Function(Int32)>>)>()
external void orbit_ra_init(Pointer<NativeFunction<Void Function(Int32)>> a0);

@Native<Pointer<Utf8> Function(Int32)>(isLeaf: true)
external Pointer<Utf8> orbit_ra_request_url(int a0);

@Native<Pointer<Utf8> Function(Int32)>(isLeaf: true)
external Pointer<Utf8> orbit_ra_request_post(int a0);

@Native<Pointer<Utf8> Function(Int32)>(isLeaf: true)
external Pointer<Utf8> orbit_ra_request_content_type(int a0);

@Native<Void Function(Int32, Pointer<Utf8>, Size, Int)>()
external void orbit_ra_http_done(int a0, Pointer<Utf8> a1, int a2, int a3);

@Native<Pointer<Utf8> Function()>()
external Pointer<Utf8> orbit_ra_user_agent_clause();

@Native<Void Function(Pointer<Utf8>, Pointer<Utf8>)>()
external void orbit_ra_login_password(Pointer<Utf8> a0, Pointer<Utf8> a1);

@Native<Void Function(Pointer<Utf8>, Pointer<Utf8>)>()
external void orbit_ra_login_token(Pointer<Utf8> a0, Pointer<Utf8> a1);

@Native<Void Function()>()
external void orbit_ra_logout();

@Native<Void Function(Bool)>()
external void orbit_ra_set_hardcore(bool a0);

@Native<Void Function()>()
external void orbit_ra_unload_game();

@Native<Void Function()>()
external void orbit_ra_idle();

@Native<Void Function()>()
external void orbit_ra_reset();

@Native<Pointer<Utf8> Function()>(isLeaf: true)
external Pointer<Utf8> orbit_ra_next_event();

@Native<Pointer<Utf8> Function()>()
external Pointer<Utf8> orbit_ra_achievements();

@Native<Void Function(Pointer<Utf8>, Pointer<Utf8>)>()
external void orbit_set_option(Pointer<Utf8> a0, Pointer<Utf8> a1);

@Native<Int32 Function()>(isLeaf: true)
external int orbit_wfc_state();

const api = HostApi(
  setSystemDir: orbit_set_system_dir,
  load: orbit_load,
  loadSlot2: orbit_load_slot2,
  unload: orbit_unload,
  reset: orbit_reset,
  setPad: orbit_set_pad,
  setPortPad: orbit_set_port_pad,
  setPortAnalog: orbit_set_port_analog,
  setPointer: orbit_set_pointer,
  setAnalog: orbit_set_analog,
  runFrame: orbit_run_frame,
  frame: orbit_frame,
  frameWidth: orbit_frame_width,
  frameHeight: orbit_frame_height,
  fps: orbit_fps,
  sampleRate: orbit_sample_rate,
  audioStart: orbit_audio_start,
  audioPause: orbit_audio_pause,
  audioSetMuted: orbit_audio_set_muted,
  audioSetVolume: orbit_audio_set_volume,
  audioSetSpeed: orbit_audio_set_speed,
  audioRespectSilentMode: orbit_audio_respect_silent_mode,
  audioSession: orbit_audio_session,
  setMicrophone: orbit_set_microphone,
  micPush: orbit_mic_push,
  micBlow: orbit_mic_blow,
  stateSize: orbit_state_size,
  stateSave: orbit_state_save,
  stateLoad: orbit_state_load,
  saveRam: orbit_save_ram,
  saveRamSize: orbit_save_ram_size,
  rtc: orbit_rtc,
  rtcSize: orbit_rtc_size,
  systemRam: orbit_system_ram,
  systemRamSize: orbit_system_ram_size,
  audioCapture: orbit_audio_capture,
  audioCaptureData: orbit_audio_capture_data,
  audioCaptureFrames: orbit_audio_capture_frames,
  audioCaptureFree: orbit_audio_capture_free,
  linkHost: orbit_link_host,
  linkJoin: orbit_link_join,
  linkClose: orbit_link_close,
  linkState: orbit_link_state,
  linkPort: orbit_link_port,
  cheatsReset: orbit_cheats_reset,
  cheatAdd: orbit_cheat_add,
  raBegin: orbit_ra_begin,
  raInit: orbit_ra_init,
  raRequestUrl: orbit_ra_request_url,
  raRequestPost: orbit_ra_request_post,
  raRequestContentType: orbit_ra_request_content_type,
  raHttpDone: orbit_ra_http_done,
  raUserAgentClause: orbit_ra_user_agent_clause,
  raLoginPassword: orbit_ra_login_password,
  raLoginToken: orbit_ra_login_token,
  raLogout: orbit_ra_logout,
  raSetHardcore: orbit_ra_set_hardcore,
  raUnloadGame: orbit_ra_unload_game,
  raIdle: orbit_ra_idle,
  raReset: orbit_ra_reset,
  raNextEvent: orbit_ra_next_event,
  raAchievements: orbit_ra_achievements,
  setOption: orbit_set_option,
  wfcState: orbit_wfc_state,
);
