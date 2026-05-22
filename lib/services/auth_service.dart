import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Lấy user hiện tại
  static User? get currentUser => _auth.currentUser;

  // Stream trạng thái đăng nhập
  static Stream<User?> get authStateChanges => _auth.authStateChanges();

  // ── Đăng ký ──────────────────────────────────────────────────────────────
  static Future<AuthResult> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      // Cập nhật tên hiển thị
      await credential.user?.updateDisplayName(displayName.trim());
      await credential.user?.reload();

      if(credential.user != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(credential.user!.uid)
            .set({
              'username': displayName.trim(),
              'email': email.trim(),
              'totalScore': 0,
              'createdAt': FieldValue.serverTimestamp(),
            });
      }

      return AuthResult(user: _auth.currentUser);
    } on FirebaseAuthException catch (e) {
      return AuthResult(error: _mapError(e.code));
    } catch (_) {
      return AuthResult(error: 'Đã có lỗi xảy ra. Vui lòng thử lại.');
    }
  }

  // ── Đăng nhập ─────────────────────────────────────────────────────────────
  static Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      return AuthResult(user: credential.user);
    } on FirebaseAuthException catch (e) {
      return AuthResult(error: _mapError(e.code));
    } catch (_) {
      return AuthResult(error: 'Đã có lỗi xảy ra. Vui lòng thử lại.');
    }
  }

  // ── Quên mật khẩu ─────────────────────────────────────────────────────────
  static Future<AuthResult> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());

      return AuthResult(message: 'Email đặt lại mật khẩu đã được gửi!');
    } on FirebaseAuthException catch (e) {
      return AuthResult(error: _mapError(e.code));
    } catch (_) {
      return AuthResult(error: 'Đã có lỗi xảy ra. Vui lòng thử lại.');
    }
  }

  // ── Đăng xuất ─────────────────────────────────────────────────────────────
  static Future<void> logout() async {
    await _auth.signOut();
  }

  // ── Map mã lỗi Firebase → tiếng Việt ──────────────────────────────────────
  static String _mapError(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'Email này đã được đăng ký.';

      case 'invalid-email':
        return 'Email không hợp lệ.';

      case 'weak-password':
        return 'Mật khẩu quá yếu (tối thiểu 6 ký tự).';

      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email hoặc mật khẩu không chính xác';

      case 'too-many-requests':
        return 'Quá nhiều lần thử. Vui lòng thử lại sau.';

      case 'user-disabled':
        return 'Tài khoản đã bị vô hiệu hóa.';

      case 'network-request-failed':
        return 'Lỗi kết nối mạng.';

      default:
        return 'Đã có lỗi xảy ra. Vui lòng thử lại.';
    }
  }
}

// ── Model kết quả trả về ───────────────────────────────────────────────────
class AuthResult {
  final User? user;
  final String? error;
  final String? message;

  AuthResult({
    this.user,
    this.error,
    this.message,
  });

  bool get isSuccess => error == null;
}