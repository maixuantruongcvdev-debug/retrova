/// Retrova on the App Store.
const appStoreId = '6846832528';

/// The installed version, read from the app itself when it starts.
String appVersion = '1.0.0';

/// Public address of the complete source code of this app, cores included.
/// The GPL and AGPL cores require it. While it is empty the app neither shows a
/// source link nor calls itself open source.
const sourceCodeUrl =
    'https://github.com/maixuantruongcvdev-debug/retrova';

const legalese =
    'Copyright © 2026 MxT APP. Retrova is licensed under the GNU Affero General Public License, '
    'version 3. It comes with no warranty. The emulator cores and libraries '
    'listed here belong to their authors and keep their own licenses.';

/// File in assets/licenses/ and the name shown for it.
const coreLicenses = {
  'mgba': 'mGBA (Game Boy, Game Boy Color, Game Boy Advance)',
  'nestopia': 'Nestopia UE (NES)',
  'bsnes': 'bsnes (Super Nintendo)',
  'clownmdemu': 'ClownMDEmu (Sega Genesis / Mega Drive)',
  'melonds': 'melonDS (Nintendo DS)',
  'mupen64plus': 'Mupen64Plus-Next (Nintendo 64)',
  'rcheevos': 'rcheevos (RetroAchievements)',
};
