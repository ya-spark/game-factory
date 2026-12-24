import 'dart:typed_data';

/// A TV has nowhere to share to; the shared games hide their Share button there.
class ShareService {
  const ShareService();
  Future<void> shareScore({required int score, Uint8List? image}) async {}
}
