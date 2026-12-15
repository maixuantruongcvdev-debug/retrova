# Retrova

A retro game library and player for iPhone and iPad, written in Flutter.
It plays game files the user already owns. No commercial games are included,
and no console system files have to be added. As in the upstream projects,
melonDS starts DS games with the free DraStic replacement BIOS, and bsnes
contains the 64-byte start-up program (IPL) of the SNES sound chip.

## Build

Requires Flutter (Dart 3) and Xcode.

```sh
flutter pub get
flutter build ios
```

The emulator cores are compiled from source by
`packages/orbit_cores/hook/build.dart` during the build. The files, defines and
flags of each core are listed in `packages/orbit_cores/hook/cores/*.json`.
Nothing is downloaded as a prebuilt binary.

The three games included, Signal, Comet and Echo, were made for Retrova. They
are built from `tool/games` with `python3 tool/games/make.py`.

Set your own team and bundle identifier in Xcode to run it on a device.

## License

Copyright (C) 2026 MxT APP

Retrova as a whole is licensed under the GNU Affero General Public License,
version 3. See [LICENSE](LICENSE). The cores and libraries belong to their
authors and keep their own licenses:

| Core | Systems | License | Upstream | Changed files |
| --- | --- | --- | --- | --- |
| mGBA 0.10.5 | GB, GBC, GBA | MPL-2.0 | https://github.com/mgba-emu/mgba | `src/platform/libretro/libretro.c` |
| Nestopia UE (`d613c2c`) | NES | GPL-2.0-or-later | https://github.com/libretro/nestopia | none |
| bsnes (`63ee22f`) | SNES | GPL-3.0-only | https://github.com/libretro/bsnes | `bsnes/sfc/coprocessor/icd/icd.cpp`, `bsnes/sfc/coprocessor/icd/icd.hpp`, `bsnes/target-libretro/program.cpp`, `bsnes/target-libretro/libretro.cpp`; removed `bsnes/sfc/coprocessor/icd/boot-roms.cpp` |
| ClownMDEmu (`3f64db7`) | Genesis / Mega Drive | AGPL-3.0-or-later | https://github.com/Clownacy/clownmdemu-libretro | none |
| melonDS 0.9.3 | DS | GPL-3.0-or-later | https://github.com/libretro/melonDS | `src/SPI.cpp`, `src/Wifi.cpp`, `src/libretro/libretro.cpp`, `src/libretro/platform.cpp`; added `src/libretro/orbit_lan.cpp`, `src/libretro/LAN_Socket.h` |
| libslirp 4.8.0 (in melonDS) | | BSD-3-Clause | https://gitlab.freedesktop.org/slirp/libslirp | `src/libslirp.h`; added `glib/` |
| Mupen64Plus-Next (`8623e49`) | N64 | GPL-2.0-or-later, parts GPL-3.0 | https://github.com/libretro/mupen64plus-libretro-nx | `custom/mupen64plus-core/plugin/audio_libretro/audio_backend_libretro.c`, `libretro/libretro.c`, `mupen64plus-core/src/device/rcp/ai/ai_controller.c` |
| rcheevos 12.5.0 (`5a109c7`) | achievements | MIT | https://github.com/RetroAchievements/rcheevos | none |

Each changed file says so on its first line.

The notices of every library inside the cores are in `assets/licenses/` and are
shown in the app under Settings, About Retrova, Open-Source Licenses. After
updating a core, run `python3 tool/make_notices.py` to refresh them.

Product and console names are trademarks of their owners. Retrova is not
affiliated with or endorsed by them.
