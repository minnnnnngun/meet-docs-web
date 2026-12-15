import 'auth_broadcast.dart';

AuthBroadcast createAuthBroadcast() => _NoBroadcast();

class _NoBroadcast implements AuthBroadcast {
  @override
  Stream<String> get passwordResets => const Stream.empty();
  @override
  void announcePasswordReset(String email) {}
  @override
  void dispose() {}
}
