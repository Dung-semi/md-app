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
  static const welcomeSkip = 'Bỏ qua';
  static const welcomeNext = 'Tiếp';
  static const welcomeStart = 'Bắt đầu';
  static const welcome1Title = 'Chụp khoảnh khắc';
  static const welcome1Body =
      'Một chạm là chụp, ảnh vuông, chụp ngay trong app.';
  static const welcome2Title = 'Ảnh lên bản đồ';
  static const welcome2Body =
      'Mỗi ảnh được ghim đúng nơi bạn chụp. Bạn bè thấy bạn đã đi những đâu.';
  static const welcome3Title = 'Xem ảnh gần bạn';
  static const welcome3Body =
      'Vuốt lên để xem mọi người chụp gì quanh đây. Muốn kín đáo thì đăng ẩn danh.';
  static const tryAsGuest = 'Dùng thử, không cần đăng ký';
  static const guestName = 'Khách';
  static const guestBanner = 'Bạn đang dùng thử';
  static const guestBannerHint =
      'Tài khoản khách sẽ mất khi đăng xuất. Tạo tài khoản thật để giữ lâu dài.';
  static const guestCreateAccount = 'Tạo tài khoản thật';
  static const guestLogoutConfirm = 'Thoát tài khoản khách?';
  static const guestLogoutWarning =
      'Bạn sẽ không vào lại được tài khoản khách này. Ảnh, bạn bè và tin nhắn của nó sẽ không chuyển sang tài khoản thật.';
  static const guestLeave = 'Thoát';
  static const usernameReserved = 'Tên bắt đầu bằng khach_ dành cho khách';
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
  static const errTooManyRequests =
      'Thử quá nhiều lần, đợi một lát rồi thử lại';
  static const errGuestDisabled = 'Chế độ dùng thử đang tắt, hãy đăng ký';
  static const errSignupFailed =
      'Không tạo được tài khoản. Có thể tên người dùng đã có người dùng';
  static const errUnknown = 'Có lỗi xảy ra, thử lại sau';
  static const errNotConfigured =
      'Thiếu cấu hình Supabase. Chạy app với --dart-define-from-file=env.json';

  // Camera
  static const takePhoto = 'CHỤP ẢNH';
  static const gpsWaiting = 'Đang lấy vị trí…';
  static const gpsNoPermission = 'Cần quyền vị trí để chụp';
  static const gpsServiceOff = 'Hãy bật vị trí (GPS) trên điện thoại';
  static const gpsMocked = 'Không thể dùng vị trí giả';
  static String gpsInaccurate(int acc, int max) =>
      'Vị trí chưa đủ chính xác (±$acc m, cần ≤ $max m). Ra chỗ thoáng hơn';
  static String gpsOk(int acc) => '±$acc m';
  static const allowLocation = 'Cho phép vị trí';
  static const openSettings = 'Mở cài đặt';
  static const cameraNoPermission = 'Cần quyền camera để chụp ảnh';
  static const cameraError = 'Không mở được camera';
  static const locationNoticeTitle = 'Lưu ý về vị trí';
  static const locationNotice =
      'Ảnh của bạn sẽ hiện công khai đúng vị trí chụp. Cân nhắc trước khi chụp ở nhà mình.';
  static const understood = 'Đã hiểu';
  static const processing = 'Đang xử lý ảnh…';
  static const nsfwBlocked =
      'Ảnh có thể chứa nội dung nhạy cảm nên không thể đăng.';
  static const imageProcessFailed = 'Không xử lý được ảnh, hãy chụp lại';

  // Compose
  static const beforePost = 'Trước khi đăng';
  static const captionHint = 'Chú thích…';
  static const placeLabel = 'Tên địa điểm';
  static const placeLabelEmpty = 'Hãy nhập tên địa điểm';
  static const postAnonymous = 'Đăng ẩn danh';
  static const postAnonymousHint =
      'Không ai biết ảnh này của bạn, kể cả bạn bè';
  static const post = 'ĐĂNG';
  static const posting = 'Đang đăng…';
  static const posted = 'Đã đăng ảnh';
  static const photoTooOld =
      'Ảnh đã chụp hơn 15 phút trước. Hãy chụp lại ảnh mới';
  static const retake = 'Chụp lại';
  static const discardTitle = 'Bỏ ảnh này?';
  static const discard = 'Bỏ';
  static const errDailyLimit = 'Bạn đã đăng 30 ảnh hôm nay. Mai đăng tiếp nhé';
  static const errBanned = 'Tài khoản đã bị khóa';
  static const errGpsInaccurate = 'Vị trí không đủ chính xác, hãy chụp lại';
  static const errUploadFailed = 'Tải ảnh lên thất bại, thử lại';

  // Posts
  static const myPhotos = 'Ảnh của tôi';
  static const noPhotosYet =
      'Bạn chưa có ảnh nào. Bấm "Chụp ảnh" ở Trang chính';
  static const yourPhoto = 'Ảnh của bạn';
  static const noPhotoToday =
      'Chưa có ảnh nào trong 24 giờ.\nBấm nút bên dưới để chụp!';
  static const anonymous = 'Ẩn danh';
  static const anonymousMine = 'Ẩn danh (chỉ bạn thấy là của bạn)';
  static const hiddenByReports = 'Ảnh đang bị ẩn do bị báo cáo';
  static const deletePhoto = 'Xóa ảnh';
  static const deletePhotoConfirm =
      'Xóa ảnh này? Ảnh sẽ bị xóa vĩnh viễn, không khôi phục được.';
  static const delete = 'Xóa';
  static const deleted = 'Đã xóa ảnh';
  static const postNotFound = 'Ảnh không còn nữa';
  static const loadMore = 'Tải thêm';
  static const retry = 'Thử lại';

  // Map
  static const searchPlaceHint = 'Tìm địa điểm…';
  static const search = 'Tìm';
  static const filterAll = 'Tất cả';
  static const filterFriends = 'Bạn bè';
  static const inMd = 'Trong MD';
  static const places = 'Địa điểm';
  static String photoCount(int n) => '$n ảnh';
  static const noResults = 'Không tìm thấy kết quả';
  static const searchTooShort = 'Gõ ít nhất 2 ký tự';
  static const geocoderFailed = 'Không tìm được địa điểm lúc này, thử lại sau';
  static const myLocation = 'Vị trí của tôi';
  static const locationUnavailable = 'Chưa lấy được vị trí của bạn';
  static const viewOnMap = 'Xem trên bản đồ';
  static const friendsFilterOn = 'Đang hiện ảnh công khai của bạn bè';
  static const noPhotosHere = 'Chưa có ảnh nào ở đây';

  // Placeholders for later phases
  static const comingSoon = 'Sắp có';
  // Gần bạn
  static const nearby = 'Gần bạn';
  static const mapLoading = 'Đang tải bản đồ…';
  static const shootNow = 'Chụp ngay';
  static const openMap = 'Mở bản đồ';
  static const swipeUpNearby = 'Vuốt lên để xem ảnh gần bạn';
  static const nearbyNeedLocation =
      'Cho phép vị trí để xem ảnh mọi người chụp quanh bạn.';
  static const nearbyServiceOff = 'Hãy bật vị trí (GPS) để xem ảnh gần bạn.';
  static const nearbyEmpty = 'Chưa có ảnh nào gần bạn. Hãy là người đầu tiên!';
  static const nearbyEnd = 'Hết ảnh gần bạn rồi';
  static const locating = 'Đang lấy vị trí…';
  static String commentCount(int n) => '$n bình luận';

  // Bình luận + báo cáo
  static const comments = 'Bình luận';
  static const noComments = 'Chưa có bình luận nào';
  static const commentHint = 'Viết bình luận…';
  static const send = 'Gửi';
  static const copy = 'Sao chép';
  static const deleteComment = 'Xóa bình luận';
  static const deleteCommentConfirm = 'Xóa bình luận này?';
  static const commentDeleted = 'Đã xóa bình luận';
  static const commentNotFound = 'Bình luận không còn nữa';
  static const commentInvalid = 'Bình luận cần 1–500 ký tự';
  static const errDailyCommentLimit =
      'Bạn đã viết 100 bình luận hôm nay. Mai viết tiếp nhé';
  static const report = 'Báo cáo';
  static const reportPostTitle = 'Báo cáo ảnh này?';
  static const reportCommentTitle = 'Báo cáo bình luận này?';
  static const reportReasons = <String>[
    'Nội dung nhạy cảm',
    'Bạo lực hoặc gây sợ hãi',
    'Quấy rối, xúc phạm',
    'Lộ thông tin cá nhân',
    'Spam',
    'Khác',
  ];
  // Bạn bè
  static const friends = 'Bạn bè';
  static const friendRequests = 'Lời mời kết bạn';
  static const sentRequests = 'Đã gửi lời mời';
  static const findFriendsHint = 'Tìm theo tên người dùng…';
  static const noFriends =
      'Chưa có bạn bè. Tìm theo tên người dùng để kết bạn.';
  static const noUsersFound = 'Không tìm thấy người dùng';
  static const addFriend = 'Kết bạn';
  static const requestSent = 'Đã gửi';
  static const accept = 'Chấp nhận';
  static const decline = 'Từ chối';
  static const cancelRequest = 'Hủy lời mời';
  static const unfriend = 'Hủy kết bạn';
  static String unfriendConfirm(String name) => 'Hủy kết bạn với $name?';
  static const message = 'Nhắn tin';
  static const placesBeen = 'Những nơi đã chụp';
  static const friendNoPhotos = 'Chưa có ảnh công khai nào';
  static const notFriendsYet = 'Kết bạn để xem bản đồ và ảnh của người này.';
  static const cannotFriendSelf = 'Không thể kết bạn với chính mình';
  static const userNotFound = 'Không tìm thấy người dùng';
  static const requestNotFound = 'Lời mời không còn nữa';
  static const errDailyFriendLimit =
      'Bạn đã gửi quá nhiều lời mời hôm nay. Mai thử lại nhé';
  static const editDisplayName = 'Đổi tên hiển thị';
  static const save = 'Lưu';
  static const savedName = 'Đã đổi tên hiển thị';

  static const savePhoto = 'Tải ảnh về máy';
  static const saving = 'Đang lưu ảnh…';
  static const saved = 'Đã lưu ảnh vào thư viện (album MD)';
  static const saveFailed = 'Không lưu được ảnh, thử lại';
  static const saveNoPermission = 'Cần quyền lưu ảnh vào thư viện';
  static const reported = 'Đã báo cáo. Cảm ơn bạn!';
  static const alreadyReported = 'Bạn đã báo cáo mục này rồi';
  static const cannotReportOwn = 'Không thể báo cáo nội dung của chính bạn';
  // Notifications
  static const notifications = 'Thông báo';
  static const noNotifications = 'Chưa có thông báo nào.';
  static const pushAskTitle = 'Bật thông báo?';
  static const pushAskBody =
      'MD sẽ báo khi bạn bè nhắn tin, có người bình luận ảnh của bạn, hoặc có lời mời kết bạn.';
  static const allow = 'Cho phép';
  static const notNow = 'Để sau';

  // Chat
  static const noConversations =
      'Chưa có cuộc trò chuyện. Kết bạn để nhắn tin.';
  static const findFriends = 'Tìm bạn bè';
  static const startChat = 'Bắt đầu trò chuyện';
  static const you = 'Bạn';
  static const messageHint = 'Nhắn tin…';
  static const notFriendsCannotSend =
      'Hai bạn không còn là bạn bè nên không gửi được tin nhắn.';
  static const noMessagesYet = 'Chưa có tin nhắn. Gửi lời chào nhé!';
  static const today = 'Hôm nay';
  static const yesterday = 'Hôm qua';
  static const sendFailed = 'Không gửi được tin nhắn';
  static const errNotFriends = 'Chỉ nhắn tin được với bạn bè';
  static const errInvalidMessage = 'Tin nhắn cần từ 1 đến 1000 ký tự';
  static const errDailyMessageLimit = 'Bạn đã gửi quá nhiều tin nhắn hôm nay';

  // Me tab
  static const settings = 'Cài đặt';
  static const version = 'Phiên bản';
  static const mapAttribution = '© OpenStreetMap contributors · OpenFreeMap';
  static const mapAttributionTitle = 'Dữ liệu bản đồ';
}
