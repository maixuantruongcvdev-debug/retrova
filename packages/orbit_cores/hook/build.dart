import 'dart:convert';
import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

const cores = ['mgba', 'nestopia', 'clownmdemu', 'bsnes', 'melonds', 'mupen64plus'];

const onlyOn = {
  'mupen64plus': [OS.iOS],
};

void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final os = input.config.code.targetOS;
    final apple = os == OS.iOS || os == OS.macOS;
    final arch = input.config.code.targetArchitecture;
    final inputs = <String, BuildInput>{};
    BuildInput inputFor(String job) => inputs[job] ??= BuildInput(
          Map<String, Object?>.from(input.json)
            ..['out_dir_shared'] = input.outputDirectoryShared.resolve('$job/').toFilePath(),
        );
    String archive(String job) => inputFor(job).outputDirectory.resolve(os.staticlibFileName(job)).toFilePath();

    final jobs = <(String, CBuilder)>[];
    jobs.add((
      'orbit_host',
      CBuilder.library(
        name: 'orbit_host',
        sources: ['src/orbit_host.c', 'src/orbit_link.c', 'src/orbit_cheevos.c', ..._rcheevosSources(input.packageRoot)],
        includes: ['src', '$_rc/include', '$_rc/src/libretro'],
        defines: {
          'RC_CLIENT_SUPPORTS_HASH': null,
          'RC_HASH_NO_ENCRYPTED': null,
          'md5_init': 'rc_md5_init',
          'md5_append': 'rc_md5_append',
          'md5_finish': 'rc_md5_finish',
        },
        std: 'c11',
        flags: ['-Wno-everything'],
        linkModePreference: LinkModePreference.static,
      ),
    ));
    final pieces = <String, List<String>>{};
    final usesCpp = <String, bool>{};
    final linkFlags = <String, List<String>>{};
    final targets = [for (final c in cores) if (onlyOn[c]?.contains(os) ?? true) c];
    for (final core in targets) {
      final spec = jsonDecode(
        File.fromUri(input.packageRoot.resolve('hook/cores/$core.json')).readAsStringSync(),
      ) as Map<String, dynamic>;
      if (core == 'melonds') _addMelonNet(spec);
      pieces[core] = [];
      linkFlags[core] = ((spec['link'] as List?) ?? const []).cast<String>();
      for (final lang in ['c', 'cxx', 'slirp']) {
        final s = spec[lang] as Map<String, dynamic>?;
        if (s == null) continue;
        final sources = [
          for (final src in (s['sources'] as List).cast<String>())
            if (arch == Architecture.arm64 || !src.contains('/Neon/'))
              src
            else if (src.endsWith('3DMathNeon.cpp'))
              src.replaceFirst('/Neon/3DMathNeon.cpp', '/3DMath.cpp'),
        ];
        if (sources.isEmpty) continue;
        if (lang == 'cxx') usesCpp[core] = true;
        final chunkSize = (sources.length / Platform.numberOfProcessors).ceil();
        for (var i = 0; i * chunkSize < sources.length; i++) {
          final name = '${core}_${lang}_$i';
          pieces[core]!.add(name);
          jobs.add((
            name,
            CBuilder.library(
              name: name,
              sources: sources.skip(i * chunkSize).take(chunkSize).toList(),
              includes: (s['includes'] as List).cast<String>(),
              defines: {
                for (final MapEntry(:key, :value) in (s['defines'] as Map).cast<String, String?>().entries)
                  if (arch == Architecture.arm64 || !_neonDefines.contains(key)) key: value,
              },
              std: s['std'] as String?,
              language: lang == 'cxx' ? Language.cpp : Language.c,
              flags: [...(s['flags'] as List).cast<String>(), '-Wno-everything'],
              linkModePreference: LinkModePreference.static,
            ),
          ));
        }
      }
    }
    await _pool(
      jobs.map((j) => () async {
            final a = File(archive(j.$1));
            if (a.existsSync()) a.deleteSync();
            await j.$2.run(input: inputFor(j.$1), output: output);
          }),
      Platform.numberOfProcessors,
    );

    await CBuilder.library(
      name: 'orbit_input',
      assetName: 'src/input_bindings.dart',
      sources: ['src/orbit_input.c'],
      includes: ['src'],
      std: 'c11',
      flags: [if (apple) ...['-framework', 'GameController', '-framework', 'CoreFoundation', '-lobjc']],
    ).run(input: inputFor('orbit_input'), output: output);

    for (final core in targets) {
      final cpp = usesCpp[core] ?? false;
      await CBuilder.library(
        name: 'orbit_$core',
        assetName: 'src/${core}_bindings.dart',
        sources: [cpp ? 'src/link_stub.cpp' : 'src/link_stub.c'],
        language: cpp ? Language.cpp : Language.c,
        flags: [
          for (final piece in ['orbit_host', ...pieces[core]!])
            if (apple) '-Wl,-force_load,${archive(piece)}' else ...['-Wl,--whole-archive', archive(piece), '-Wl,--no-whole-archive'],
          if (apple) ...['-framework', 'AudioToolbox', '-framework', 'CoreFoundation', '-lobjc'],
          if (os == OS.iOS) ...['-framework', 'AVFAudio', '-framework', 'OpenGLES'],
          ...linkFlags[core]!,
        ],
      ).run(input: input, output: output);
    }
  });
}

const _slirp = 'third_party/melonds/src/net/libslirp';

void _addMelonNet(Map<String, dynamic> spec) {
  final cxx = spec['cxx'] as Map<String, dynamic>;
  (cxx['sources'] as List).add('third_party/melonds/src/libretro/orbit_lan.cpp');
  (cxx['defines'] as Map)['HAVE_SLIRP'] = null;
  (cxx['includes'] as List).add('$_slirp/src');
  spec['slirp'] = {
    'sources': [
      for (final f in const [
        'arp_table', 'bootp', 'cksum', 'dhcpv6', 'dnssearch', 'if', 'ip6_icmp',
        'ip6_input', 'ip6_output', 'ip_icmp', 'ip_input', 'ip_output', 'mbuf',
        'misc', 'ncsi', 'ndp_table', 'sbuf', 'slirp', 'socket', 'state', 'stream',
        'tcp_input', 'tcp_output', 'tcp_subr', 'tcp_timer', 'tftp', 'udp6', 'udp',
        'util', 'version', 'vmstate',
      ])
        '$_slirp/src/$f.c',
      '$_slirp/glib/glib.c',
    ],
    'defines': {'LIBSLIRP_STATIC_BUILD': null, 'BUILDING_LIBSLIRP': null, 'G_LOG_DOMAIN': '"Slirp"'},
    'includes': ['$_slirp/glib', '$_slirp/src'],
    'std': 'gnu11',
    'flags': <String>[],
  };
  spec['link'] = [...((spec['link'] as List?) ?? const []), '-lresolv'];
}

const _rc = 'third_party/rcheevos';

List<String> _rcheevosSources(Uri root) => [
      for (final dir in ['api', 'client', 'hash', 'runtime', 'util', 'libretro'])
        for (final f in Directory.fromUri(root.resolve('$_rc/src/$dir/')).listSync()..sort((a, b) => a.path.compareTo(b.path)))
          if (f.path.endsWith('.c') && !f.path.endsWith('/aes.c') && !f.path.endsWith('rc_hash_encrypted.c'))
            '$_rc/src/$dir/${f.uri.pathSegments.last}',
    ];

const _neonDefines = {'HAVE_NEON', '__ARM_NEON__', '__NEON_OPT', 'USE_SSE2NEON'};

Future<void> _pool(Iterable<Future<void> Function()> tasks, int width) async {
  final queue = tasks.toList();
  var next = 0;
  Future<void> worker() async {
    while (next < queue.length) {
      await queue[next++]();
    }
  }

  await Future.wait([for (var i = 0; i < width; i++) worker()]);
}
