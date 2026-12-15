import AppKit
import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: MemoryViewModel
    let onQuit: () -> Void

    @State private var hoveredAppID: String? = nil

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                headerView
                    .padding(.leading, 78) // 给左上角苹果原生红黄绿按钮留出标准呼吸间距
                    .padding(.trailing, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 12)

                heroMemoryCard
                    .padding(.horizontal, 16)

                filterBar
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 8)

                appListSection

                Divider()
                    .opacity(0.45)

                footerBar
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            }

            if let toast = viewModel.toastMessage {
                toastPill(toast)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 64)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(minWidth: 340, minHeight: 480)
        .background(VisualEffectBackground().ignoresSafeArea())
    }

    // MARK: - 顶部极简标题栏

    private var headerView: some View {
        HStack(alignment: .center, spacing: 8) {
            HStack(spacing: 7) {
                Circle()
                    .fill(viewModel.pressureLevel.color)
                    .frame(width: 8, height: 8)
                Text("内存管家")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundColor(.primary)
            }

            Text(String(format: "%.0f GB", viewModel.totalRAMGB))
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.secondary)
                .padding(.horizontal, 7)
                .padding(.vertical, 2.5)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                )

            Spacer()

            Button(action: { viewModel.refresh() }) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(.secondary)
                    .rotationEffect(.degrees(viewModel.isScanning ? 360 : 0))
                    .animation(
                        viewModel.isScanning
                            ? .linear(duration: 0.7).repeatForever(autoreverses: false)
                            : .default,
                        value: viewModel.isScanning
                    )
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Color.primary.opacity(0.05)))
            }
            .buttonStyle(.plain)
            .help("刷新实时内存占用")
        }
    }

    // MARK: - 顶部核心概览卡片

    private var heroMemoryCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(Color.primary.opacity(0.07), lineWidth: 5.5)
                    Circle()
                        .trim(from: 0, to: CGFloat(viewModel.usageRatio))
                        .stroke(
                            viewModel.pressureLevel.color,
                            style: StrokeStyle(lineWidth: 5.5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: viewModel.usageRatio)

                    VStack(spacing: 0) {
                        Text("\(Int(viewModel.usageRatio * 100))")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(.primary)
                        Text("%")
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                }
                .frame(width: 60, height: 60)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(String(format: "%.1f", viewModel.usedRAMGB))
                            .font(.system(size: 22, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Text(String(format: "/ %.0f GB", viewModel.totalRAMGB))
                            .font(.system(size: 13, weight: .regular, design: .rounded))
                            .foregroundColor(.secondary)
                            .monospacedDigit()

                        Spacer()

                        Text(viewModel.pressureLevel.label)
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(viewModel.pressureLevel.color)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(viewModel.pressureLevel.color.opacity(0.13))
                            )
                    }

                    HStack(spacing: 12) {
                        Label {
                            Text("Swap \(viewModel.swapUsedText)")
                                .monospacedDigit()
                        } icon: {
                            Image(systemName: "internaldrive")
                                .font(.system(size: 10))
                        }
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundColor(.secondary)

                        Label {
                            Text("\(viewModel.apps.count) 个活跃")
                                .monospacedDigit()
                        } icon: {
                            Image(systemName: "square.stack.3d.up")
                                .font(.system(size: 10))
                        }
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundColor(.secondary)
                    }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.primary.opacity(0.038))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.075), lineWidth: 0.5)
        )
    }

    // MARK: - 极简胶囊筛选栏

    private var filterBar: some View {
        HStack(spacing: 6) {
            ForEach(AppFilter.allCases, id: \.self) { filter in
                let isSelected = viewModel.selectedFilter == filter
                Button(action: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                        viewModel.selectedFilter = filter
                    }
                }) {
                    Text(filter.rawValue)
                        .font(.system(size: 11.5, weight: isSelected ? .semibold : .regular, design: .rounded))
                        .foregroundColor(isSelected ? .primary : .secondary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? Color.primary.opacity(0.09) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }

            Spacer()

            if viewModel.lockedCount > 0 {
                HStack(spacing: 3.5) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9))
                    Text("\(viewModel.lockedCount) 常驻")
                        .monospacedDigit()
                }
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundColor(Color(red: 0.24, green: 0.67, blue: 0.49))
            } else {
                Text("点锁设为常驻")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary.opacity(0.75))
            }
        }
    }

    // MARK: - 应用列表区

    private var appListSection: some View {
        Group {
            if viewModel.filteredApps.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "sparkles")
                        .font(.system(size: 24, weight: .light))
                        .foregroundColor(.secondary.opacity(0.6))
                    Text(emptyStateText)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                    Text("当前内存空间很干净")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary.opacity(0.7))
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 4) {
                        ForEach(viewModel.filteredApps) { app in
                            appRow(app)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var emptyStateText: String {
        switch viewModel.selectedFilter {
        case .all: return "没有扫描到高占用应用"
        case .cleanable: return "所有未锁定应用已清空"
        case .protected: return "暂无常驻锁定的应用"
        }
    }

    private func appRow(_ app: AppMemoryItem) -> some View {
        let isHovered = hoveredAppID == app.id
        let maxMem = max(viewModel.apps.first?.memoryMB ?? 1, 1)
        let ratio = min(max(Double(app.memoryMB) / Double(maxMem), 0.06), 1.0)

        return HStack(spacing: 11) {
            Image(nsImage: app.icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 28, height: 28)
                .cornerRadius(7)

            VStack(alignment: .leading, spacing: 2.5) {
                HStack(spacing: 5) {
                    Text(app.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.primary)
                        .lineLimit(1)

                    if app.isProtected {
                        Text("常驻")
                            .font(.system(size: 9.5, weight: .medium, design: .rounded))
                            .foregroundColor(Color(red: 0.24, green: 0.67, blue: 0.49))
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 1.5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color(red: 0.24, green: 0.67, blue: 0.49).opacity(0.13))
                            )
                    }
                }

                HStack(spacing: 5) {
                    Text(app.kind.rawValue)
                    Text("·")
                    Text("\(app.processCount) 个进程")
                }
                .font(.system(size: 10.5))
                .foregroundColor(.secondary.opacity(0.85))
            }

            Spacer(minLength: 6)

            // 内存数值区（悬停时切换为关闭按钮，锁按钮常驻可见以便一眼锁定）
            if isHovered {
                HStack(spacing: 6) {
                    Button(action: { viewModel.toggleProtection(for: app) }) {
                        Image(systemName: app.isProtected ? "lock.fill" : "lock.open")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(app.isProtected ? Color(red: 0.24, green: 0.67, blue: 0.49) : .secondary)
                            .frame(width: 26, height: 26)
                            .background(
                                Circle().fill(
                                    app.isProtected
                                        ? Color(red: 0.24, green: 0.67, blue: 0.49).opacity(0.14)
                                        : Color.primary.opacity(0.07)
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .help(app.isProtected ? "取消常驻锁定" : "锁住为常驻应用（一键清空时自动保留）")

                    Button(action: { viewModel.closeApp(app) }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(app.isProtected ? .secondary.opacity(0.35) : Color(red: 0.84, green: 0.36, blue: 0.36))
                            .frame(width: 26, height: 26)
                            .background(
                                Circle().fill(
                                    app.isProtected
                                        ? Color.primary.opacity(0.04)
                                        : Color(red: 0.84, green: 0.36, blue: 0.36).opacity(0.12)
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isCleaning)
                    .help(app.isProtected ? "已常驻锁定，先点锁图标解锁" : "关闭此应用以释放内存")
                }
                .transition(.opacity.combined(with: .scale(scale: 0.92)))
            } else {
                HStack(spacing: 8) {
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(app.formattedMemory)
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(.primary.opacity(0.9))

                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.primary.opacity(0.07))
                                .frame(width: 42, height: 3)
                            Capsule()
                                .fill(app.memoryMB >= 800 ? Color(red: 0.85, green: 0.56, blue: 0.20).opacity(0.85) : Color.primary.opacity(0.32))
                                .frame(width: 42 * CGFloat(ratio), height: 3)
                        }
                    }

                    Button(action: { viewModel.toggleProtection(for: app) }) {
                        Image(systemName: app.isProtected ? "lock.fill" : "lock.open")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(
                                app.isProtected
                                    ? Color(red: 0.24, green: 0.67, blue: 0.49)
                                    : .secondary.opacity(0.38)
                            )
                            .frame(width: 22, height: 22)
                            .background(
                                Circle().fill(
                                    app.isProtected
                                        ? Color(red: 0.24, green: 0.67, blue: 0.49).opacity(0.12)
                                        : Color.clear
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .help(app.isProtected ? "已常驻锁定（点击解锁）" : "点击锁住为常驻应用")
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(isHovered ? Color.primary.opacity(0.055) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.16)) {
                hoveredAppID = hovering ? app.id : (hoveredAppID == app.id ? nil : hoveredAppID)
            }
        }
    }

    // MARK: - 底部操作区

    private var footerBar: some View {
        HStack(spacing: 10) {
            Button(action: { viewModel.cleanAll() }) {
                HStack(spacing: 6) {
                    if viewModel.isCleaning {
                        ProgressView()
                            .scaleEffect(0.65)
                            .frame(width: 14, height: 14)
                        Text("正在安全释放…")
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    } else {
                        Image(systemName: "sparkles")
                            .font(.system(size: 12, weight: .medium))
                        Text(viewModel.cleanableApps.isEmpty ? "未锁定应用已全部清空" : "一键清空未锁定 · 约 \(viewModel.formattedCleanableTotal)")
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .foregroundColor(Color(NSColor.windowBackgroundColor))
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color.primary.opacity(viewModel.cleanableApps.isEmpty || viewModel.isCleaning ? 0.35 : 0.88))
                )
            }
            .buttonStyle(.plain)
            .disabled(viewModel.cleanableApps.isEmpty || viewModel.isCleaning)

            Button(action: onQuit) {
                Image(systemName: "power")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
                    .frame(width: 36, height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(Color.primary.opacity(0.055))
                    )
            }
            .buttonStyle(.plain)
            .help("完全退出内存管家")
        }
    }

    // MARK: - 轻柔悬浮提示条

    private func toastPill(_ message: String) -> some View {
        Text(message)
            .font(.system(size: 11.5, weight: .medium, design: .rounded))
            .foregroundColor(.primary)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                Capsule(style: .continuous)
                    .fill(.regularMaterial)
                    .shadow(color: Color.black.opacity(0.12), radius: 10, x: 0, y: 4)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5)
            )
    }
}

struct VisualEffectBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
