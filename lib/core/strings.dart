/// All Vietnamese UI strings live here (SPEC section 12).
class S {
  const S._();

  static const appName = 'MD';
  static const appVersion = '1.0.0';

  // Tabs
  static const tabHome = 'Trang chính';
  static const tabMap = 'Bản đồ';
  static const tabChat = 'Tin nhắn';
  static const tabMe = 'Tôi';

  // Auth
  static const login = 'Đăng nhập';
  static const signup = 'Đăng ký';
  static const logout = 'Đăng xuất';
  static const email = 'Email';
  static const password = 'Mật khẩu';
  static const username = 'Tên người dùng';
  static const usernameHint = '3–20 ký tự: a-z, 0-9, _';
  static const displayName = 'Tên hiển thị (không bắt buộc)';
  static const noAccount = 'Chưa có tài khoản? Đăng ký';
  static const haveAccount = 'Đã có tài khoản? Đăng nhập';
  static const tagline = 'Chụp xong là lên bản đồ';
  static const checkingUsername = 'Đang kiểm tra…';
  static const usernameAvailable = 'Tên này dùng được';
  static const logoutConfirm = 'Bạn muốn đăng xuất?';
  static const cancel = 'Hủy';

  // Validation
  static const emailInvalid = 'Email không hợp lệ';
  static const passwordTooShort = 'Mật khẩu cần ít nhất 8 ký tự';
  static const usernameInvalid =
      'Tên người dùng 3–20 ký tự, chỉ gồm chữ thường a-z, số và dấu _';
  static const usernameTaken = 'Tên người dùng đã có người dùng';
  static const displayNameTooLong = 'Tên hiển thị tối đa 40 ký tự';

  // Errors
  static const errEmailTaken = 'Email đã được dùng';
  static const errWrongCredentials = 'Sai email hoặc mật khẩu';
  static const errWeakPassword = 'Mật khẩu quá yếu, hãy chọn mật khẩu khác';
  static const errNetwork = 'Không kết nối được. Kiểm tra mạng rồi thử lại';
  static const errTooManyRequests = 'Thử quá nhiều lần, đợi một lát rồi thử lại';
  static const errSignupFailed =
      'Không tạo được tài khoản. Có thể tên người dùng đã có người dùng';
  static const errUnknown = 'Có lỗi xảy ra, thử lại sau';
  static const errNotConfigured =
      'Thiếu cấu hình Supabase. Chạy app với --dart-define-from-file=env.json';

  // Placeholders for later phases
  static const comingSoon = 'Sắp có';
  static const homeComingSoon = 'Chụp ảnh và "Gần bạn" sẽ có ở Giai đoạn 2–4.';
  static const mapComingSoon = 'Bản đồ ảnh sẽ có ở Giai đoạn 3.';
  static const chatComingSoon = 'Nhắn tin sẽ có ở Giai đoạn 6.';

  // Me tab
  static const settings = 'Cài đặt';
  static const version = 'Phiên bản';
  static const mapAttribution = '© OpenStreetMap contributors · OpenFreeMap';
  static const mapAttributionTitle = 'Dữ liệu bản đồ';
}
