// ignore_for_file: non_constant_identifier_names
import 'dart:ffi';

import 'package:ffi/ffi.dart';

@Native<Int Function()>()
external int orbit_pad_count();

@Native<Pointer<Utf8> Function(Int)>(symbol: 'orbit_pad_name')
external Pointer<Utf8> _padName(int index);

@Native<Uint32 Function(Int)>()
external int orbit_pad_buttons(int index);

@Native<Float Function(Int, Int)>()
external double orbit_pad_axis(int index, int axis);

String orbitPadName(int index) => _padName(index).toDartString();
