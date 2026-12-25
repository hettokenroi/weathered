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
  wrongPassword('Email hoặc mật khẩu chưa đúng.'),
  emailInUse(
    'Email này đã có tài khoản. Bạn thử đăng nhập, hoặc dùng nút Google.',
  ),
  weakPassword('Mật khẩu cần ít nhất 6 ký tự.'),
  badEmail('Email chưa đúng, bạn xem lại giúp.'),
  offline('Không có mạng. Bạn kiểm tra kết nối rồi thử lại.'),
  tooMany('Bạn thử sai nhiều lần quá. Chờ vài phút rồi thử lại.'),
  disabled('Tài khoản này đã bị khoá.'),
  popupBlocked('Trình duyệt đang chặn cửa sổ đăng nhập. Bạn cho phép giúp.'),
  other('Chưa đăng nhập được. Bạn thử lại sau.');

  const AccountProblem(this.message);
  final String message;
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
