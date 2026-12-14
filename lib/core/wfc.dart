import 'dart:io';

const wfcServers = {
  'Wiimmfi': '167.235.229.36',
  'WiiLink WFC': '5.161.56.11',
  'AltWFC': '172.104.88.237',
};

Future<String> wfcDns(String server) async {
  if (server == 'None' || server.isEmpty) return '';
  final known = wfcServers[server];
  if (known != null) return known;
  if (InternetAddress.tryParse(server)?.type == InternetAddressType.IPv4) {
    return server;
  }
  try {
    final found = await InternetAddress.lookup(
      server,
      type: InternetAddressType.IPv4,
    ).timeout(const Duration(seconds: 3));
    return found.isEmpty ? '' : found.first.address;
  } on Object {
    return '';
  }
}
