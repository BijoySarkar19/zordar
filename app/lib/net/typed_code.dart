import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';

import 'join_code.dart';

/// A match code short enough to read aloud and type: 12 letters and digits.
///
/// It holds the end of the host's address, one of 16 ports, a secret and a
/// check for typing mistakes. The start of the address is left out, because
/// both phones are on the same network and so share it.
class TypedCode {
  const TypedCode(this.host, this.port, this.secret);

  /// The last 12 bits of the host's address.
  final int host;
  final int port, secret;

  static const firstPort = 28600, ports = 16;
  static const _secretBits = 39;

  /// No I, L, O or U, which are easy to mistake.
  static const _letters = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

  static int newSecret() {
    final r = Random.secure();
    return r.nextInt(1 << 20) << 19 | r.nextInt(1 << 19);
  }

  /// Null when the host could not get one of the 16 ports.
  static TypedCode? of(String address, int port, int secret) {
    if (port < firstPort || port >= firstPort + ports) return null;
    final b = InternetAddress(address).rawAddress;
    return TypedCode((b[2] & 15) << 8 | b[3], port, secret);
  }

  /// In groups of four, such as K7PX-3MQD-9T2A.
  String get text {
    final body = host << 43 | (port - firstPort) << _secretBits | secret;
    final all = body << 5 | body % 29;
    final s = [
      for (var i = 11; i >= 0; i--) _letters[all >> (i * 5) & 31],
    ].join();
    return '${s.substring(0, 4)}-${s.substring(4, 8)}-${s.substring(8)}';
  }

  /// The letters that count, with look-alikes corrected.
  static String clean(String text) => text
      .toUpperCase()
      .replaceAll('O', '0')
      .replaceAll(RegExp('[IL]'), '1')
      .replaceAll('U', 'V')
      .replaceAll(RegExp('[^$_letters]'), '');

  /// Null when it is not a whole code, or has a typing mistake.
  static TypedCode? read(String text) {
    final s = clean(text);
    if (s.length != 12) return null;
    var all = 0;
    for (var i = 0; i < 12; i++) {
      all = all << 5 | _letters.indexOf(s[i]);
    }
    final body = all >> 5;
    if (body % 29 != (all & 31)) return null;
    return TypedCode(
      body >> 43,
      firstPort + (body >> _secretBits & (ports - 1)),
      body & (1 << _secretBits) - 1,
    );
  }

  /// Finds the host from this phone's [own] addresses. Null with no network.
  Future<JoinCode?> open(List<String> own) async {
    final addresses = {
      for (final a in own.where(isLocalAddress))
        _onSameNetwork(InternetAddress(a).rawAddress),
    };
    if (addresses.isEmpty) return null;
    return JoinCode(
      addresses: addresses.take(4).toList(),
      port: port,
      key: await matchKey(secret),
    );
  }

  String _onSameNetwork(Uint8List own) =>
      '${own[0]}.${own[1]}.${own[2] & 240 | host >> 8}.${host & 255}';

  /// The match key. It is slow to work out on purpose, so that someone who
  /// listens to the network cannot try every secret. It runs beside the screen
  /// to keep animations smooth.
  static Future<Uint8List> matchKey(int secret) => Isolate.run(() async {
    final key =
        await DartPbkdf2(
          macAlgorithm: DartHmac(const DartSha256()),
          iterations: 30000,
          bits: 128,
        ).deriveKeyFromPassword(
          password: '$secret',
          nonce: 'zordar match'.codeUnits,
        );
    return Uint8List.fromList(await key.extractBytes());
  });
}
