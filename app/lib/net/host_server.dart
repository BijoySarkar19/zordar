import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../match/host_session.dart';
import 'join_code.dart';
import 'secure_link.dart';
import 'typed_code.dart';

/// Listens on the local network and passes each phone to the host session.
class HostServer {
  HostServer._(this._server, this.session, this._newSecret);

  static const _maxOpen = 24;

  final ServerSocket _server;
  final HostSession session;
  final int Function() _newSecret;

  /// What this match's code holds. Both change for every match.
  late Uint8List key;
  late int _secret;
  final Set<SecureLink> _open = {};

  int get port => _server.port;

  /// [newSecret] can leave out the ones this phone has used before.
  static Future<HostServer> start(
    HostSession session, {
    int Function() newSecret = TypedCode.newSecret,
  }) async {
    final host = HostServer._(await _bind(), session, newSecret);
    await host.renew();
    final server = host._server;
    server.listen(host._accept, onError: (_) {});
    return host;
  }

  /// Makes a new code. The old one stops working, and phones that are already
  /// connected stay.
  Future<void> renew() async {
    final secret = _newSecret();
    key = await TypedCode.matchKey(secret);
    _secret = secret;
    session.key = base64Url.encode(key);
  }

  /// Uses one of the few ports that fit in the code people type. If all are
  /// taken, any port will do, and friends can still scan.
  static Future<ServerSocket> _bind() async {
    final start = Random().nextInt(TypedCode.ports);
    for (var i = 0; i < TypedCode.ports; i++) {
      try {
        return await ServerSocket.bind(
          InternetAddress.anyIPv4,
          TypedCode.firstPort + (start + i) % TypedCode.ports,
        );
      } on SocketException {
        continue;
      }
    }
    return ServerSocket.bind(InternetAddress.anyIPv4, 0);
  }

  void _accept(Socket socket) {
    if (_open.length >= _maxOpen ||
        !isLocalAddress(socket.remoteAddress.address)) {
      socket.destroy();
      return;
    }
    final link = SecureLink(socket, key, isHost: true);
    _open.add(link);
    session.connect(link, onClosed: () => _open.remove(link));
  }

  Future<JoinCode?> code() async {
    final addresses = await localAddresses();
    if (addresses.isEmpty) return null;
    return JoinCode(
      addresses: addresses,
      port: port,
      key: key,
      typed: TypedCode.of(addresses.first, port, _secret)?.text,
    );
  }

  Future<void> stop() async {
    await _server.close();
    await session.close();
  }
}

/// Connects to the first of the host's addresses that answers.
Future<Link> connectToHost(JoinCode code) async {
  Object? last;
  for (final address in code.addresses) {
    try {
      final socket = await Socket.connect(
        address,
        code.port,
        timeout: const Duration(seconds: 3),
      );
      return SecureLink(socket, code.key, isHost: false);
    } on SocketException catch (e) {
      last = e;
    }
  }
  throw last ?? const SocketException('No address');
}
