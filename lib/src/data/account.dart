import '../utils/language.dart';

/// Người đang đăng nhập.
class Account {
  const Account({
    required this.uid,
    required this.email,
    this.hasPassword = false,
  });

  final String uid;
  final String email;

  /// Đăng nhập bằng email và mật khẩu, không phải bằng Google.
  final bool hasPassword;
}

enum AccountProblem {
  wrongPassword('Email hoặc mật khẩu chưa đúng.', 'Wrong email or password.'),
  emailInUse(
    'Email này đã có tài khoản. Bạn thử đăng nhập, hoặc dùng nút Google.',
    'This email already has an account. Try signing in, or use the Google button.',
  ),
  weakPassword(
    'Mật khẩu cần ít nhất 6 ký tự.',
    'The password needs at least 6 characters.',
  ),
  badEmail(
    'Email chưa đúng, bạn xem lại giúp.',
    'That email doesn’t look right. Please check it.',
  ),
  offline(
    'Không có mạng. Bạn kiểm tra kết nối rồi thử lại.',
    'You’re offline. Check your connection and try again.',
  ),
  tooMany(
    'Bạn thử sai nhiều lần quá. Chờ vài phút rồi thử lại.',
    'Too many attempts. Wait a few minutes and try again.',
  ),
  disabled('Tài khoản này đã bị khoá.', 'This account has been disabled.'),
  popupBlocked(
    'Trình duyệt đang chặn cửa sổ đăng nhập. Bạn cho phép giúp.',
    'Your browser is blocking the sign-in window. Please allow it.',
  ),
  other(
    'Chưa đăng nhập được. Bạn thử lại sau.',
    'Couldn’t sign in. Please try again later.',
  );

  const AccountProblem(this._vi, this._en);
  final String _vi;
  final String _en;

  String get message => tr(_vi, _en);
}

class AccountFailure implements Exception {
  const AccountFailure(this.problem);
  final AccountProblem problem;
}

/// Đăng nhập và quản lý tài khoản. Lỗi luôn là [AccountFailure].
abstract interface class AccountService {
  /// Phát ngay trạng thái hiện tại, rồi phát tiếp mỗi khi thay đổi.
  Stream<Account?> get changes;

  /// Trả về false nếu người dùng tự đóng cửa sổ Google.
  Future<bool> signInWithGoogle();
  Future<void> signInWithEmail(String email, String password);
  Future<void> createWithEmail(String email, String password);
  Future<void> sendPasswordReset(String email);

  /// Hỏi lại danh tính trước khi xoá tài khoản. Trả về false nếu người dùng
  /// tự huỷ. [password] chỉ cần cho tài khoản dùng mật khẩu.
  Future<bool> confirmIdentity({String? password});
  Future<void> signOut();
  Future<void> delete();
}
