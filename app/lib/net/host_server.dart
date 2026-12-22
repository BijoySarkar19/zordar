import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../match/host_session.dart';
import 'join_code.dart';
import 'secure_link.dart';

/// Listens on the local network and passes each phone to the host session.
class HostServer {
  HostServer._(this._server, this.session, this.key);

  static const _maxOpen = 24;

  final ServerSocket _server;
  final HostSession session;
  final Uint8List key;
  final Set<SecureLink> _open = {};

  int get port => _server.port;

  static Future<HostServer> start(HostSession session) async {
    final server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    final host = HostServer._(server, session, JoinCode.newKey());
    server.listen(host._accept, onError: (_) {});
    return host;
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
    return JoinCode(addresses: addresses, port: port, key: key);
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
