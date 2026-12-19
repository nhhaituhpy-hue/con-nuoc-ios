import SwiftUI
import UniformTypeIdentifiers

/// App Store compliant Sync, Info, Privacy, Data Attribution & Marine Safety sheet.
struct AppInfoSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    let weatherService: MarineWeatherService
    @Bindable var syncService: DeviceSyncService

    @State private var cacheCleared: Bool = false
    @State private var exportDocument: FishingBackupDocument? = nil
    @State private var showExporter: Bool = false
    @State private var showImporter: Bool = false
    @State private var backupNotice: String? = nil

    private var appVersionText: String {
        let ver = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.5.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "12"
        return "Phiên bản \(ver) (\(build))"
    }

    private var defaultBackupFilename: String {
        let f = DateFormatter()
        f.timeZone = VietnameseLunarCalendar.vietnamCalendar.timeZone
        f.dateFormat = "yyyy-MM-dd"
        return "Fishing-Backup-\(f.string(from: Date()))"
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

                        // Multi-Device Auto Sync Card (iCloud Apple ID + Auto Peer-to-Peer Wi-Fi/Bluetooth + iCloud Drive)
                        deviceSyncCard

                        // Privacy Commitment (Guideline 5.1.1)
                        infoSection(
                            symbol: "lock.shield.fill",
                            tint: AppTheme.primeGreenDeep,
                            title: "Quyền riêng tư & Dữ liệu cá nhân",
                            bodyText: "Nhật ký chuyến câu, tọa độ GPS điểm câu và ảnh thành quả chỉ được lưu trên thiết bị của bạn và đồng bộ trực tiếp giữa iPhone – iPad của chính bạn (qua iCloud Apple ID hoặc kết nối mã hóa Wi-Fi/Bluetooth nội bộ). Ứng dụng không có máy chủ trung gian và không theo dõi người dùng."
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
            .navigationTitle("Đồng bộ & Thông tin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Xong") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .fileExporter(
                isPresented: $showExporter,
                document: exportDocument,
                contentType: .json,
                defaultFilename: defaultBackupFilename
            ) { result in
                switch result {
                case .success:
                    backupNotice = "Đã xuất tệp đồng bộ thành công (có thể lưu vào iCloud Drive để mở trên máy kia)."
                case .failure(let err):
                    backupNotice = "Không xuất được tệp: \(err.localizedDescription)"
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json, .data],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    switch syncService.importBackupFile(from: url) {
                    case .success(let summary):
                        backupNotice = summary
                    case .failure(let err):
                        backupNotice = "Lỗi nhập dữ liệu: \(err.localizedDescription)"
                    }
                case .failure(let err):
                    backupNotice = "Không mở được tệp: \(err.localizedDescription)"
                }
            }
        }
    }

    private var deviceSyncCard: some View {
        let isPeerConnected = !syncService.connectedPeerNames.isEmpty
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: syncService.isICloudSyncActive ? "icloud.and.arrow.up.fill" : "iphone.and.arrow.forward")
                    .foregroundStyle(syncService.isICloudSyncActive || isPeerConnected ? AppTheme.primeGreenDeep : AppTheme.oceanBlue)
                Text("Đồng bộ iPhone ↔ iPad")
                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                Spacer()
                if syncService.isSyncing {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            // Live status strip
            HStack(spacing: 8) {
                Circle()
                    .fill(syncService.isICloudSyncActive || isPeerConnected ? AppTheme.primeGreenDeep : AppTheme.midAmber)
                    .frame(width: 8, height: 8)
                Text(syncService.statusHeadline)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(AppTheme.primaryInk(for: scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(AppTheme.subtleBentoSurface(for: scheme))
            )

            // iCloud Apple ID capability note
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: syncService.isICloudSyncActive ? "checkmark.icloud.fill" : "icloud.slash")
                    .font(.system(size: 14))
                    .foregroundStyle(syncService.isICloudSyncActive ? AppTheme.primeGreenDeep : AppTheme.secondaryInk(for: scheme))
                    .padding(.top, 1)
                Text(
                    syncService.isICloudSyncActive
                        ? "iCloud CloudKit (cùng Apple ID) đang bật: tự động đồng bộ qua Wi-Fi và 4G/5G."
                        : "iCloud CloudKit tự động kích hoạt khi phát hành App Store / Apple Developer trả phí. Với bản cài Sideloadly (Apple ID miễn phí), hãy mở Fishing trên cả iPhone & iPad để tự động đồng bộ ảnh và lịch sử qua Wi-Fi / Bluetooth bên dưới."
                )
                .font(.system(size: 12))
                .foregroundStyle(AppTheme.secondaryInk(for: scheme))
                .fixedSize(horizontal: false, vertical: true)
            }

            Toggle("Tự động đồng bộ qua Wi-Fi / Bluetooth", isOn: $syncService.isPeerSyncEnabled)
                .font(.system(size: 13.5, weight: .medium))

            if let lastDate = syncService.lastSyncDate {
                Text("\(syncService.lastSyncSummary) • \(formattedTime(lastDate))")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(AppTheme.primeGreenDeep)
            }

            if let notice = backupNotice {
                Text(notice)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(AppTheme.oceanBlue)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let err = syncService.lastErrorMessage {
                Text(err)
                    .font(.system(size: 11.5))
                    .foregroundStyle(AppTheme.coralRed)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                syncService.forceSyncNow()
            } label: {
                Label(
                    isPeerConnected ? "Đồng bộ ngay với thiết bị đã nối" : "Tìm & đồng bộ iPhone / iPad gần đây",
                    systemImage: "arrow.triangle.2.circlepath"
                )
                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(Capsule().fill(AppTheme.obsidian))
            }
            .buttonStyle(.plain)
            .disabled(!syncService.isPeerSyncEnabled)

            // 1-Tap iCloud Drive / Files Sync Fallback (works even on Free Sideloadly Apple ID over Internet!)
            HStack(spacing: 8) {
                Button {
                    if let doc = syncService.makeBackupDocument() {
                        exportDocument = doc
                        showExporter = true
                    }
                } label: {
                    Label("Lưu iCloud Drive", systemImage: "square.and.arrow.up")
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
                }
                .buttonStyle(.plain)

                Button {
                    showImporter = true
                } label: {
                    Label("Nhập & gộp", systemImage: "square.and.arrow.down")
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.primaryInk(for: scheme))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(AppTheme.subtleBentoSurface(for: scheme)))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .bentoGlassCard(cornerRadius: 24, elevated: true)
    }

    private func formattedTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.timeZone = VietnameseLunarCalendar.vietnamCalendar.timeZone
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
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
