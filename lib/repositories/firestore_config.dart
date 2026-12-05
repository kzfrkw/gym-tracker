import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Firestore のプラットフォーム別設定。Firestore を最初に使う前に一度だけ呼ぶ
void configureFirestore() {
  if (!kIsWeb) return;
  // iPhone の Safari / Chrome（WebKit）では WebChannel のストリーミング応答が
  // 溜め込まれ、クエリ結果が約30秒後まで届かないことがある。
  // ロングポーリングに固定して、応答をすぐ受け取れるようにする。
  FirebaseFirestore.instance.settings = const Settings(
    webExperimentalForceLongPolling: true,
  );
}
