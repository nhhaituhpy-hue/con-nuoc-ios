# Con Nước — Nhật ký & Lịch Câu Cá iOS (Liquid Glass)

Ứng dụng iPhone native viết bằng **SwiftUI + SwiftData + MapKit**, thiết kế theo ngôn ngữ **iOS 26 Liquid Glass** kết hợp phong cách Bento tối giản (lấy cảm hứng từ mẫu [Dribbble Productivity Dashboard & Calendar](https://dribbble.com/shots/27583405-Productivity-Dashboard-Calendar-Mobile-App)).

---

## Tính năng nổi bật

1. **Lịch Dương – Lịch Âm Việt Nam – Con Nước (100% Offline-first)**
   - Chuyển đổi chính xác Lịch Âm Việt Nam (múi giờ UTC+7, thuật toán thiên văn Hồ Ngọc Đức / Jean Meeus), hiển thị ngày âm, Can Chi ngày/năm, pha trăng và cảnh báo ngày con nước yếu theo kinh nghiệm dân gian.
   - Tính toán biểu đồ **Con Nước 24 giờ** theo chế độ **nhật triều không đều** đặc trưng vùng biển Nam Trung Bộ (Phú Yên – Khánh Hòa), đánh dấu đỉnh nước lớn, chân nước ròng và khung **Giờ vàng thả câu**.
   - Tương tác chạm kéo trên biểu đồ sóng sắc phổ (Đỏ san hô → Vàng hổ phách → Xanh ngọc) để xem mực nước từng mốc 30 phút.

2. **Theo dõi địa điểm câu mặc định & mở rộng**
   - Tích hợp sẵn 2 vùng câu chủ lực: **Vũng Rô (Phú Yên)** và **Đầm Môn (Vạn Ninh, Khánh Hòa)** kèm 6 tọa độ GPS bãi câu thực tế (Bè tôm hùm Vũng Rô, Ghềnh Hòn Nưa, Bãi Rạn Đầm Môn, Luồng Hòn Gốm...).
   - Cho phép thêm khu vực theo dõi mới và ghim điểm câu GPS tùy ý ngay trên bản đồ vệ tinh.

3. **Dự báo thời tiết & sóng biển cho ngày đi câu dự kiến (Miễn phí, không cần API key)**
   - Kết nối trực tiếp **Open-Meteo Weather API (16 ngày)** & **Open-Meteo Marine API (7 ngày sóng biển & nhiệt độ mặt biển)**.
   - Tự động lưu đệm (cache) trên máy để vẫn xem lại khi ra bãi câu mất sóng 4G.
   - Hiển thị dự báo theo từng khung giờ ngay trên màn hình **Lịch câu**, **Tổng quan 7 ngày**, và đánh dấu nổi bật đúng khung giờ đi – về trong màn hình **Tạo chuyến đi câu**.

4. **Tạo sự kiện chuyến đi câu, ghim tọa độ GPS & chụp ảnh thành quả**
   - Ghi lại thời gian đi – về, khu vực, tên điểm câu và **tọa độ GPS chính xác** (lấy từ GPS iPhone, chạm chọn trên bản đồ vệ tinh hoặc nhập tay).
   - Lưu tọa độ trực tiếp vào danh sách **Điểm câu** để dẫn đường quay lại bằng Apple Maps.
   - **Chụp ảnh thành quả trực tiếp bằng Camera** hoặc chọn từ thư viện; ảnh được nén tối ưu và lưu vĩnh viễn ngay trong thư mục cục bộ của ứng dụng (`Documents/CatchPhotos`), hiển thị cả trong lưới lịch tháng và thư viện ảnh thành quả.

5. **Thiết kế iOS 26 Liquid Glass**
   - Sử dụng trực tiếp API gốc của iOS 26 (`GlassEffectContainer`, `.glassEffect(.regular.tint(...).interactive())`) khi biên dịch với **Xcode 26 / Swift 6.2**, đồng thời có lớp dự phòng kính mờ (`.ultraThinMaterial` + viền phản quang) tương thích mượt từ **iOS 17 trở lên**.

---

## Cách mở và cài lên iPhone

### Cách 1: Mở trực tiếp trên Mac với Xcode 26 (hoặc Xcode 16+)
1. Copy thư mục dự án sang máy Mac và mở tệp `ConNuoc.xcodeproj`.
2. Chọn target **ConNuoc** → tab **Signing & Capabilities** → chọn **Apple ID (Personal Team)** của bạn và đổi Bundle Identifier nếu cần (VD: `com.<tenban>.connuoc`).
3. Cắm iPhone vào máy Mac, chọn thiết bị iPhone trên thanh công cụ Xcode và nhấn **Run (`⌘R`)**.

### Cách 2: Build trên đám mây với Bitrise
- Dự án đã có sẵn `bitrise.yml` (workflow `build_simulator` và `archive_release`) và `project.yml` (nếu muốn tái tạo bằng `xcodegen`).
- Đẩy thư mục dự án lên GitHub/GitLab rồi kết nối vào Bitrise để build tự động trên stack macOS + Xcode 26.

---

## Cấu trúc thư mục

```text
ConNuoc/
├── ConNuocApp.swift                # Điểm khởi chạy SwiftUI & SwiftData container
├── Info.plist                      # Quyền Camera, Định vị GPS, Thư viện ảnh (tiếng Việt)
├── Assets.xcassets/                # AppIcon & AccentColor
├── Models/
│   ├── FishingLocation.swift       # Khu vực theo dõi (Vũng Rô, Đầm Môn...)
│   ├── FishingSpot.swift           # Tọa độ GPS điểm câu đã lưu
│   ├── FishingTrip.swift           # Chuyến đi câu & ghi chú chi tiết
│   └── CatchPhoto.swift            # Metadata ảnh thành quả lưu cục bộ
├── Services/
│   ├── VietnameseLunarCalendar.swift # Thuật toán Lịch Âm Việt Nam (UTC+7)
│   ├── TideCalculator.swift        # Mô hình Con Nước nhật triều không đều & giờ vàng
│   ├── MarineWeatherService.swift  # Open-Meteo Forecast (16 ngày) + Marine (sóng/nhiệt độ biển)
│   ├── LocationManager.swift       # Quản lý CoreLocation GPS
│   ├── PhotoStorageService.swift   # Lưu ảnh & thumbnail cục bộ trong app
│   └── SampleDataSeeder.swift      # Dữ liệu mặc định Vũng Rô & Đầm Môn
├── DesignSystem/
│   ├── AppTheme.swift              # Bảng màu & nền chuyển sắc Liquid Glass
│   ├── LiquidGlassModifiers.swift  # Wrapper iOS 26 .glassEffect() & fallback iOS 17–18
│   ├── TideSpectrumWaveCard.swift  # Biểu đồ sóng Con Nước 24h tương tác
│   ├── BentoMetricCard.swift       # Thẻ KPI Bento phong cách Dribbble
│   ├── FloatingGlassTabBar.swift   # Thanh điều hướng nổi tối màu Liquid Glass
│   ├── PlannedDayWeatherCard.swift # Thẻ dự báo thời tiết & sóng biển ngày câu
│   ├── LocationPickerPill.swift    # Nút chuyển đổi khu vực theo dõi
│   └── TripEventRowCard.swift      # Thẻ chuyến đi câu kèm ảnh thành quả
└── Views/
    ├── MainTabView.swift
    ├── Dashboard/DashboardView.swift
    ├── Calendar/{FishingCalendarView,CalendarMonthGrid,DayTideDetailSheet}.swift
    ├── Spots/{SpotsMapView,AddSpotSheet}.swift
    ├── History/{TripHistoryView,TripDetailView}.swift
    └── TripComposer/{TripEditorView,SpotCoordinatePickerView,CameraPickerView}.swift
```
