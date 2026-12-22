import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../match/match_engine.dart';

/// One side of a conversation between a player and the host.
abstract class Link {
  /// Messages that arrived and could be read. Closes when the link ends.
  Stream<Json> get messages;
  void send(Json m);
  Future<void> close();
}

/// Two links joined together, for the host's own player and for tests.
class LocalLink implements Link {
  LocalLink._();

  static (LocalLink, LocalLink) pair() {
    final a = LocalLink._(), b = LocalLink._();
    a._other = b;
    b._other = a;
    return (a, b);
  }

  late final LocalLink _other;
  final _in = StreamController<Json>();

  @override
  Stream<Json> get messages => _in.stream;

  @override
  void send(Json m) {
    // Copied through text, so it behaves exactly like the network.
    if (!_other._in.isClosed) {
      _other._in.add(jsonDecode(jsonEncode(m)) as Json);
    }
  }

  @override
  Future<void> close() async {
    if (!_in.isClosed) unawaited(_in.close());
    if (!_other._in.isClosed) unawaited(_other._in.close());
  }
}

/// An encrypted link over a local socket.
///
/// Each side sends 16 random bytes. Those and the match key make two new keys,
/// one for each direction. Every message is then sealed with
/// ChaCha20-Poly1305 and a counter, so it cannot be read, changed, repeated or
/// reordered by someone who does not have the host's code.
class SecureLink implements Link {
  SecureLink(this._socket, Uint8List matchKey, {required bool isHost}) {
    _socket.setOption(SocketOption.tcpNoDelay, true);
    final random = Random.secure();
    final mine = Uint8List.fromList(
      List.generate(_saltLength, (_) => random.nextInt(256)),
    );
    _socket.add(mine);
    _socket.done.then((_) {}, onError: (_) {}).whenComplete(close);
    _keys = _theirSalt.future.then((theirs) async {
      final salt = isHost ? [...mine, ...theirs] : [...theirs, ...mine];
      Future<SecretKey> derive(String use) => _hkdf.deriveKey(
        secretKey: SecretKey(matchKey),
        nonce: salt,
        info: utf8.encode('zordar $use'),
      );
      final down = await derive('host to player');
      final up = await derive('player to host');
      return isHost ? (send: down, receive: up) : (send: up, receive: down);
    });
    _keys.ignore();
    _sub = _socket.listen(_onData, onError: (_) => close(), onDone: close);
  }

  static const _saltLength = 16;
  static const _macLength = 16;
  static const maxFrame = 40000;
  static final _cipher = Chacha20.poly1305Aead();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

  final Socket _socket;
  final _theirSalt = Completer<Uint8List>();
  late final Future<({SecretKey send, SecretKey receive})> _keys;
  late final StreamSubscription<Uint8List> _sub;
  final _messages = StreamController<Json>();
  var _buffer = Uint8List(0);
  int _sent = 0, _received = 0;
  int _waiting = 0;
  Future<void> _sending = Future.value(), _reading = Future.value();
  bool _closed = false;

  @override
  Stream<Json> get messages => _messages.stream;

  static List<int> _nonce(int n) {
    final b = ByteData(12)..setUint64(4, n);
    return b.buffer.asUint8List();
  }

  @override
  void send(Json m) {
    if (_closed) return;
    // If the network is stuck, drop what is only useful right now.
    if (_waiting > 60 && (m['t'] == 'map' || m['t'] == 'face')) return;
    final clear = utf8.encode(jsonEncode(m));
    if (clear.length + _macLength > maxFrame) return;
    final nonce = _nonce(_sent++);
    _waiting++;
    _sending = _sending
        .then((_) async {
          final keys = await _keys;
          final box = await _cipher.encrypt(
            clear,
            secretKey: keys.send,
            nonce: nonce,
          );
          _waiting--;
          if (_closed) return;
          final frame = BytesBuilder(copy: false)
            ..add(_length(box.cipherText.length + _macLength))
            ..add(box.cipherText)
            ..add(box.mac.bytes);
          _socket.add(frame.takeBytes());
        })
        .catchError((Object _) {
          unawaited(close());
        });
  }

  static Uint8List _length(int n) =>
      (ByteData(4)..setUint32(0, n)).buffer.asUint8List();

  void _onData(Uint8List data) {
    _buffer = _buffer.isEmpty
        ? data
        : (BytesBuilder(copy: false)
                ..add(_buffer)
                ..add(data))
              .takeBytes();
    var at = 0;
    if (!_theirSalt.isCompleted) {
      if (_buffer.length < _saltLength) return;
      _theirSalt.complete(Uint8List.fromList(_buffer.sublist(0, _saltLength)));
      at = _saltLength;
    }
    while (_buffer.length - at >= 4) {
      final n = ByteData.sublistView(_buffer, at, at + 4).getUint32(0);
      if (n < _macLength || n > maxFrame) {
        close();
        return;
      }
      if (_buffer.length - at - 4 < n) break;
      _open(Uint8List.fromList(_buffer.sublist(at + 4, at + 4 + n)));
      at += 4 + n;
    }
    _buffer = Uint8List.fromList(_buffer.sublist(at));
  }

  void _open(Uint8List frame) {
    final nonce = _nonce(_received++);
    _reading = _reading
        .then((_) async {
          if (_closed) return;
          final keys = await _keys;
          final cut = frame.length - _macLength;
          final clear = await _cipher.decrypt(
            SecretBox(
              Uint8List.sublistView(frame, 0, cut),
              nonce: nonce,
              mac: Mac(Uint8List.sublistView(frame, cut)),
            ),
            secretKey: keys.receive,
          );
          final m = jsonDecode(utf8.decode(clear));
          if (m is Json && !_messages.isClosed) _messages.add(m);
          // A wrong key or a damaged message ends the conversation.
        })
        .catchError((Object _) {
          unawaited(close());
        });
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    // Let anything already queued, such as a refusal, go out first.
    final last = _sending;
    if (_theirSalt.isCompleted) {
      await last.timeout(const Duration(seconds: 1), onTimeout: () {});
    }
    if (_closed) return;
    _closed = true;
    await _sub.cancel();
    try {
      await _socket.flush().timeout(const Duration(seconds: 1));
    } catch (_) {
      // The other side has already gone.
    }
    _socket.destroy();
    unawaited(_messages.close());
  }
}
