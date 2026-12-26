# WEATHERED

App xem thời tiết viết bằng Flutter và Riverpod, dữ liệu từ OpenWeather và Open-Meteo. Bản 2.0 làm lại toàn bộ giao diện theo kiểu app Thời tiết của iPhone.

![Các màn của app](design/weather-app-thiet-ke.png)

## App làm được gì

- Thời tiết hiện tại, theo giờ và 10 ngày tới cho vị trí của máy và các thành phố đã lưu.
- Chất lượng không khí, UV, gió, mặt trời, mặt trăng, độ ẩm, tầm nhìn, áp suất.
- Bấm vào ô nào cũng mở ra biểu đồ của từng ngày: nhiệt độ, UV, gió, mưa, độ ẩm, tầm nhìn, áp suất. Chạm vào biểu đồ để xem từng giờ.
- So nhiệt độ và lượng mưa với 10 năm trước.
- Mặt trăng: phần sáng, giờ mọc và lặn, ngày âm lịch, lịch trăng cả tháng. Kéo thước để xem ngày khác.
- Bản đồ mưa, nhiệt độ, gió và mây, phát được 24 giờ tới.
- Bầu trời có mây trôi, sao, trăng, mưa, tuyết. Các màn phóng ra thu vào liền nhau. Máy bật giảm chuyển động thì app đứng yên.
- Tìm thành phố bằng tiếng Việt, gõ có dấu hay không dấu đều được.
- Báo khi sắp mưa và dự báo mỗi sáng. Phần này chỉ có trên điện thoại.
- Đổi tiếng Việt hoặc tiếng Anh ngay trong app, ở màn đầu hoặc trong Cài đặt. Mặc định là tiếng Việt.
- Mất mạng vẫn xem được dự báo của lần tải gần nhất.
- Đăng nhập bằng Google hoặc email để giữ danh sách thành phố và đơn vị đo trên mọi máy. Không đăng nhập vẫn dùng được hết phần còn lại.

## Chạy app

1. Cài Flutter 3.50 trở lên rồi chạy `flutter pub get`.
2. Tạo khoá API ở [OpenWeather](https://openweathermap.org/api) và bật gói One Call API 3.0. Open-Meteo không cần khoá.
3. Tạo tệp `lib/src/api/api_key.dart` với nội dung `const String apiKey = 'khoá của bạn';`. Tệp này đã nằm trong `.gitignore`, đừng đưa lên GitHub.
4. Chạy `flutter run`.

Xem bản web: chạy `flutter build web --release`, rồi `python tool/xem_web.py`, mở http://localhost:8765.

Chạy test bằng `flutter test`.

## Đăng nhập và Firebase

- App dùng Firebase Authentication để đăng nhập và Cloud Firestore để lưu. Mỗi người có một mục `users/{uid}` gồm thành phố và đơn vị đo. Vị trí của máy, lịch sử tìm, ngôn ngữ và cài đặt thông báo chỉ nằm trên máy.
- Dự án Firebase là `weathered-vn`, kho dữ liệu ở Singapore. Thông tin dự án nằm ở `lib/src/data/firebase_options.dart`. `firebaseOptions` trả về `null` thì app vẫn chạy, chỉ không có đăng nhập.
- Luật truy cập nằm ở `firestore.rules`: mỗi người chỉ đọc và sửa được dữ liệu của mình. Sửa xong thì chạy `firebase deploy --only firestore:rules --project weathered-vn`.
- Đăng nhập Google trên Android cần mã SHA-1 của khoá ký. Khoá đang dùng đã đăng ký, đổi khoá thì thêm mã mới vào ứng dụng Android trong dự án Firebase.
- Đăng nhập Google trên web chỉ chạy ở tên miền có trong mục Authorized domains của Firebase Authentication.

Bạn tải code về dùng riêng thì tạo dự án Firebase của mình rồi thay thông tin trong `firebase_options.dart`.

Thử mà không đụng dữ liệu thật:

1. Chạy `firebase emulators:start --project demo-weathered`.
2. Chạy `flutter run --dart-define=FIREBASE_EMULATOR=true`.

## Hai nguồn dữ liệu

- OpenWeather cho các con số chính: lúc này, 48 giờ tới và 8 ngày tới.
- [Open-Meteo](https://open-meteo.com/) bù phần còn thiếu: giờ đã qua trong ngày, ngày thứ 9 và 10, từng giờ của các ngày xa, số liệu 10 năm và bản đồ theo giờ. Không tải được nguồn này thì app vẫn chạy, chỉ bớt các phần đó.
- Open-Meteo miễn phí cho việc không kinh doanh, mỗi máy tối đa 10.000 lượt một ngày. Mỗi lần tải bản đồ tính 165 lượt.
- Toạ độ gửi cho Open-Meteo được làm tròn còn khoảng 1 km.

## Hai thứ tiếng

- Chữ trên màn hình viết bằng `tr('tiếng Việt', 'English')` trong `lib/src/utils/language.dart`. Thêm chữ mới thì viết luôn cả hai.
- Tên thành phố được lưu bằng tiếng Việt, khi hiện mới đổi sang tiếng Anh. Tên nước ngoài nằm ở `lib/src/data/english_names.dart`.
- `test/language_test.dart` mở qua các màn bằng tiếng Anh và báo nếu còn sót chữ tiếng Việt.

## Các thư mục chính

| Thư mục | Nội dung |
| --- | --- |
| `lib/src/data` | Gọi API, lưu dữ liệu, vị trí, thông báo |
| `lib/src/state` | Trạng thái của app (Riverpod) |
| `lib/src/screens` | Các màn hình |
| `lib/src/widgets` | Thẻ, biểu đồ, bầu trời, bản đồ |
| `assets/data` | Danh sách thành phố và hình đất liền, có sẵn trong app |
| `assets/sky` | Hình mây và mặt trăng, vẽ bằng `tool/tao_anh_troi.py` |
| `tool` | Vẽ hình trời, vẽ biểu tượng app, mở bản web |
| `design` | Hình thiết kế và plugin dựng bản Figma |

## Nguồn gốc

App bắt đầu từ [Weathered](https://github.com/xkaper001/Weathered) của [xkaper001](https://github.com/xkaper001) và [TheNoob51](https://github.com/TheNoob51), có [Sparsh-R17](https://github.com/Sparsh-R17) và [Akash5336](https://github.com/Akash5336) hướng dẫn. Từ bản 2.0, giao diện, phần lấy dữ liệu và hình ảnh đã được làm lại.

## Đồ dùng của người khác

- Dữ liệu thời tiết: [OpenWeather](https://openweathermap.org/) và [Open-Meteo](https://open-meteo.com/) (CC BY 4.0)
- Danh sách thành phố và hình đất liền: [Natural Earth](https://www.naturalearthdata.com/)
- Font: [Inter](https://rsms.me/inter/), giấy phép SIL Open Font License (`assets/fonts/Inter-LICENSE.txt`)
- Icon giao diện: [Lucide](https://lucide.dev/), giấy phép ISC (`design/LUCIDE-LICENSE.txt`)
