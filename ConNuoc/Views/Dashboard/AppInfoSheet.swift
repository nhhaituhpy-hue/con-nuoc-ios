import SwiftUI

/// App Store compliant Info, Privacy, Data Attribution & Marine Safety sheet.
struct AppInfoSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    let weatherService: MarineWeatherService
    @State private var cacheCleared: Bool = false

    private var appVersionText: String {
        let ver = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.4.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "10"
        return "Phiên bản \(ver) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientOceanBackdrop()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // App Identity Header
                        VStack(spacing: 8) {
                            ChromeIconView(icon: .fishingRod, size: 54)
                            Text("Fishing")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .foregroundStyle(AppTheme.primaryInk(for: scheme))
                            Text(appVersionText)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                            Text("Nhật ký câu cá • Lịch Âm • Con Nước • Thời tiết biển")
                                .font(.system(size: 13))
                                .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(20)
                        .bentoGlassCard(cornerRadius: 26, elevated: true)

                        // Privacy Commitment (Guideline 5.1.1)
                        infoSection(
                            symbol: "lock.shield.fill",
                            tint: AppTheme.primeGreenDeep,
                            title: "Quyền riêng tư & Dữ liệu cá nhân",
                            bodyText: "Toàn bộ nhật ký chuyến câu, tọa độ GPS điểm câu và ảnh thành quả được lưu trữ 100% cục bộ ngay trên thiết bị của bạn. Ứng dụng không yêu cầu đăng nhập, không theo dõi người dùng và không thu thập dữ liệu cá nhân."
                        )

                        // Marine Safety Disclaimer (Guideline 1.4)
                        infoSection(
                            symbol: "exclamationmark.triangle.fill",
                            tint: AppTheme.midAmber,
                            title: "Lưu ý an toàn hàng hải",
                            bodyText: "Dữ liệu Con Nước, thủy triều và thời tiết biển chỉ mang tính chất tham khảo cho hoạt động câu cá giải trí, không thay thế hải đồ hoặc thông báo hàng hải chính thức. Luôn theo dõi điều kiện sóng gió thực tế tại địa phương trước khi ra khơi hoặc đứng ghềnh đá."
                        )

                        // Data & Icon Attributions
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: "waveform.path.ecg.rectangle.fill")
                                    .foregroundStyle(AppTheme.oceanBlue)
                                Text("Nguồn dữ liệu & Ghi nhận")
                                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("• Thời tiết 16 ngày & Thủy triều biển 7 ngày: Open-Meteo (CC-BY 4.0)")
                                Text("• Lịch Âm Việt Nam (UTC+7): Thuật toán thiên văn Jean Meeus / Hồ Ngọc Đức (100% offline)")
                                Text("• Con Nước offline: Mô hình điều hòa 9 sóng hiệu chuẩn cho vùng biển Phú Yên – Khánh Hòa")
                                Text("• Biểu tượng: Apple SF Symbols, Meteocons (MIT) & Withicons Chrome (MIT)")
                            }
                            .font(.system(size: 12.5))
                            .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .bentoGlassCard(cornerRadius: 24, elevated: true)

                        // Quick Utilities (Privacy Policy + Clear Weather Cache)
                        VStack(spacing: 10) {
                            if let url = URL(string: "https://github.com/nhhaituhpy-hue/con-nuoc-ios/blob/main/PRIVACY_POLICY.md") {
                                Link(destination: url) {
                                    HStack {
                                        Label("Xem Chính sách Quyền riêng tư", systemImage: "doc.text.fill")
                                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                                            .foregroundStyle(AppTheme.primaryInk(for: scheme))
                                        Spacer()
                                        Image(systemName: "arrow.up.right")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                                    }
                                    .padding(14)
                                    .bentoGlassCard(cornerRadius: 18, elevated: true)
                                }
                            }

                            Button {
                                weatherService.clearCache()
                                withAnimation { cacheCleared = true }
                            } label: {
                                HStack {
                                    Label(
                                        cacheCleared ? "Đã xóa bộ đệm thời tiết" : "Xóa bộ đệm dự báo thời tiết",
                                        systemImage: cacheCleared ? "checkmark.circle.fill" : "arrow.triangle.2.circlepath"
                                    )
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(cacheCleared ? AppTheme.primeGreenDeep : AppTheme.primaryInk(for: scheme))
                                    Spacer()
                                }
                                .padding(14)
                                .bentoGlassCard(cornerRadius: 18, elevated: true)
                            }
                            .buttonStyle(.plain)
                            .disabled(cacheCleared)
                        }
                    }
                    .frame(maxWidth: 720)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                }
            }
            .navigationTitle("Thông tin ứng dụng")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Xong") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }

    private func infoSection(symbol: String, tint: Color, title: String, bodyText: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
            }
            Text(bodyText)
                .font(.system(size: 13))
                .foregroundStyle(AppTheme.primaryInk(for: scheme).opacity(0.86))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .bentoGlassCard(cornerRadius: 24, elevated: true)
    }
}
