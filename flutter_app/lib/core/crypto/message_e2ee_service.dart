import "dart:convert";

import "package:cryptography/cryptography.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../network/account_api.dart";
import "../network/messages_api.dart";
import "package:flutter_secure_storage/flutter_secure_storage.dart";

/// MSG-001: 1:1 E2EE using X25519 key agreement + AES-256-GCM (v1).
class MessageE2eeService {
  MessageE2eeService(this._accountApi, this._messagesApi);

  final AccountApi _accountApi;
  final MessagesApi _messagesApi;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  static const _keyStorageKey = "e2ee_x25519_private_v1";
  static final _algo = X25519();
  static final _aes = AesGcm.with256bits();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

  Future<void> ensureKeysRegistered() async {
    final existing = await _storage.read(key: _keyStorageKey);
    if (existing != null && existing.isNotEmpty) {
      try {
        await _accountApi.getE2eePublicKey();
        return;
      } catch (_) {
        // re-upload below
      }
    }
    final keyPair = await _algo.newKeyPair();
    final privateBytes = await keyPair.extractPrivateKeyBytes();
    final publicKey = await keyPair.extractPublicKey();
    final publicB64 = base64Encode(publicKey.bytes);
    await _storage.write(key: _keyStorageKey, value: base64Encode(privateBytes));
    await _accountApi.putE2eePublicKey(publicB64);
  }

  Future<({String ciphertextB64, String nonceB64})> encryptForConversation({
    required String conversationId,
    required String myUserId,
    required String otherUserId,
    required String plaintext,
  }) async {
    final key = await _deriveMessageKey(conversationId, myUserId, otherUserId);
    final nonce = _aes.newNonce();
    final box = await _aes.encrypt(
      utf8.encode(plaintext),
      secretKey: key,
      nonce: nonce,
    );
    return (
      ciphertextB64: base64Encode(box.concatenation()),
      nonceB64: base64Encode(box.nonce),
    );
  }

  Future<String> decryptMessage({
    required ChatMessage message,
    required String conversationId,
    required String myUserId,
    required String otherUserId,
  }) async {
    if (message.isE2ee != true || message.ciphertextB64 == null || message.nonceB64 == null) {
      return message.content;
    }
    final key = await _deriveMessageKey(conversationId, myUserId, otherUserId);
    final box = SecretBox.fromConcatenation(
      base64Decode(message.ciphertextB64!),
      nonceLength: _aes.nonceLength,
      macLength: _aes.macAlgorithm.macLength,
    );
    final clear = await _aes.decrypt(box, secretKey: key);
    return utf8.decode(clear);
  }

  Future<SecretKey> _deriveMessageKey(
    String conversationId,
    String myUserId,
    String otherUserId,
  ) async {
    final privateB64 = await _storage.read(key: _keyStorageKey);
    if (privateB64 == null) throw StateError("e2ee_keys_missing");
    final seed = base64Decode(privateB64);
    final keyPair = await _algo.newKeyPairFromSeed(seed.length >= 32 ? seed.sublist(0, 32) : seed);
    final remoteKeyB64 = await _messagesApi.fetchUserPublicKey(otherUserId);
    final remote = SimplePublicKey(base64Decode(remoteKeyB64), type: KeyPairType.x25519);
    final shared = await _algo.sharedSecretKey(keyPair: keyPair, remotePublicKey: remote);
    final sharedBytes = await shared.extractBytes();
    final sorted = [myUserId, otherUserId]..sort();
    return _hkdf.deriveKey(
      secretKey: SecretKey(sharedBytes),
      info: utf8.encode("koino-e2ee-v1:$conversationId:${sorted.join(":")}"),
    );
  }
}

final messageE2eeServiceProvider = Provider<MessageE2eeService>((ref) {
  return MessageE2eeService(ref.read(accountApiProvider), ref.read(messagesApiProvider));
});
