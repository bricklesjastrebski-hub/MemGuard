import AppKit
import Combine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem!
    private var mainWindow: NSWindow!
    private var viewModel = MemoryViewModel()
    private var cancellables = Set<AnyCancellable>()
    private var refreshTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        configureStatusButton()
        setupMainWindow()

        viewModel.$swapUsedMB
            .combineLatest(viewModel.$usedRAMGB)
            .receive(on: RunLoop.main)
            .sink { [weak self] _, _ in
                self?.updateStatusButtonTitle()
            }
            .store(in: &cancellables)

        refreshTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            guard let self = self, !self.mainWindow.isVisible else { return }
            self.viewModel.refresh()
        }

        showMainWindow()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    // 点左上角红色关闭按钮时仅隐藏窗口，保留菜单栏与程序坞随时呼出（标准 macOS 习惯）
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    private func setupMainWindow() {
        let contentView = ContentView(
            viewModel: viewModel,
            onQuit: {
                NSApp.terminate(nil)
            }
        )

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 580),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "内存管家"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.minSize = NSSize(width: 340, height: 480)
        window.maxSize = NSSize(width: 600, height: 900)
        window.delegate = self
        window.center()

        // 稍微优化红黄绿交通灯的垂直位置，让标题栏更舒展
        window.toolbarStyle = .unifiedCompact
        window.contentView = NSHostingView(rootView: contentView)

        self.mainWindow = window
    }

    private func configureStatusButton() {
        guard let button = statusItem.button else { return }
        button.imagePosition = .imageLeading
        button.action = #selector(toggleWindow(_:))
        button.target = self
        updateStatusButtonTitle()
    }

    private func updateStatusButtonTitle() {
        guard let button = statusItem.button else { return }
        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 12.5, weight: .medium)
        let icon = NSImage(systemSymbolName: "memorychip", accessibilityDescription: "内存管家")?
            .withSymbolConfiguration(symbolConfig)
        icon?.isTemplate = true
        button.image = icon

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        ]
        button.attributedTitle = NSAttributedString(string: " \(viewModel.statusBarTitle)", attributes: attrs)
    }

    @objc private func toggleWindow(_ sender: AnyObject?) {
        if mainWindow.isVisible && !mainWindow.isMiniaturized {
            mainWindow.orderOut(nil)
        } else {
            showMainWindow()
        }
    }

    private func showMainWindow() {
        viewModel.refresh()
        if mainWindow.isMiniaturized {
            mainWindow.deminiaturize(nil)
        }
        mainWindow.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

@main
struct MemGuardMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
