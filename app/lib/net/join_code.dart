import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'protocol.dart';

/// What the host's code holds: where to connect, and the key for this match.
class JoinCode {
  const JoinCode({
    required this.addresses,
    required this.port,
    required this.key,
    this.version = protocolVersion,
    this.typed,
  });

  final List<String> addresses;
  final int port;
  final Uint8List key;
  final int version;

  /// The same host with the key of its next match.
  JoinCode withKey(String text) => JoinCode(
    addresses: addresses,
    port: port,
    key: base64Url.decode(text),
    version: version,
  );

  /// The short form to type by hand. Only the host has it.
  final String? typed;

  static Uint8List newKey() {
    final r = Random.secure();
    return Uint8List.fromList(List.generate(16, (_) => r.nextInt(256)));
  }

  String encode() =>
      'ZORDAR:$version:${addresses.join(',')}:$port:'
      '${base64Url.encode(key).replaceAll('=', '')}';

  static JoinCode? parse(String text) {
    final p = text.trim().split(':');
    if (p.length != 5 || p[0] != 'ZORDAR') return null;
    final version = int.tryParse(p[1]), port = int.tryParse(p[3]);
    final addresses = p[2].split(',');
    if (version == null || port == null || port < 1 || port > 65535) {
      return null;
    }
    // Only local addresses, so a code cannot send anyone to the internet.
    if (addresses.isEmpty ||
        addresses.length > 4 ||
        !addresses.every(isLocalAddress)) {
      return null;
    }
    try {
      final key = base64Url.decode(base64Url.normalize(p[4]));
      if (key.length != 16) return null;
      return JoinCode(
        addresses: addresses,
        port: port,
        key: key,
        version: version,
      );
    } on FormatException {
      return null;
    }
  }
}

bool isLocalAddress(String text) {
  final a = InternetAddress.tryParse(text);
  if (a == null || a.type != InternetAddressType.IPv4) return false;
  final b = a.rawAddress;
  return b[0] == 10 ||
      b[0] == 127 ||
      (b[0] == 172 && b[1] >= 16 && b[1] < 32) ||
      (b[0] == 192 && b[1] == 168) ||
      (b[0] == 169 && b[1] == 254);
}

/// This phone's own addresses, with its own hotspot first, then Wi-Fi.
Future<List<String>> localAddresses() async {
  final all = await NetworkInterface.list(type: InternetAddressType.IPv4);
  int rank(String name) {
    final n = name.toLowerCase();
    if (RegExp('^(ap|swlan|softap|bridge)').hasMatch(n)) return 0;
    if (RegExp('^(wlan|en|wl)').hasMatch(n)) return 1;
    if (RegExp('^(rmnet|ccmni|pdp|tun|dummy|v4-)').hasMatch(n)) return 3;
    return 2;
  }

  final sorted = all.where((i) => rank(i.name) < 3).toList()
    ..sort((a, b) => rank(a.name).compareTo(rank(b.name)));
  return [
    for (final i in sorted)
      for (final a in i.addresses)
        if (!a.isLoopback && isLocalAddress(a.address)) a.address,
  ].take(4).toList();
}
