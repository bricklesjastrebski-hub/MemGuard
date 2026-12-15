# MemGuard (内存管家)

A lightweight, native macOS SwiftUI utility for real-time RAM & Swap monitoring and safe one-click memory cleanup—built with zero third-party dependencies.

一款轻量级、零第三方依赖的 macOS 原生 SwiftUI 内存监控与安全一键清理工具。

## Features / 核心特性

- **Real-Time Memory & Swap Monitoring**: Displays total/used RAM, swap usage, and color-coded memory pressure indicators (`Low` / `Moderate` / `High`).
- **One-Click Safe Cleanup**: Quickly terminate non-essential user apps and heavy background processes to reclaim memory without rebooting.
- **Persistent Whitelist Protection**: Pin essential apps (e.g., proxy tools, terminals, editors) so they are never touched during cleanup. Saved locally to `~/.memguard_whitelist.json`.
- **Critical System Process Guard**: Built-in hard protection for core macOS system daemons (`kernel_task`, `launchd`, `WindowServer`, `Dock`, `Finder`, etc.) to prevent accidental crashes.
- **Zero-Dependency Native Build**: Compiles directly with Apple's `swiftc` into a standalone `.app` bundle—no Xcode project bloat or external packages required.
- **Procedural App Icon**: Includes a standalone Swift icon generator (`Scripts/generate_icon.swift`) that renders a minimalist Apple HIG-compliant `.icns` icon at build time.

## Project Structure / 项目结构

```text
MemGuard/
├── build.sh                     # One-command native macOS .app build script
├── Scripts/
│   └── generate_icon.swift      # Procedural CoreGraphics/AppKit .icns icon generator
└── Sources/
    ├── MemGuardApp.swift        # SwiftUI application entry point
    ├── MemoryMonitor.swift      # Process scanning, RAM/Swap metrics, whitelist & cleanup logic
    └── ContentView.swift        # Native macOS SwiftUI interface
```

## Requirements / 环境要求

- macOS 13.0 (Ventura) or later
- Apple Silicon (`arm64`)
- Xcode Command Line Tools (`swiftc`)

## Build & Run / 构建与运行

```bash
git clone https://github.com/bricklesjastrebski-hub/MemGuard.git
cd MemGuard
chmod +x build.sh
./build.sh
open build/内存管家.app
```

## License

Released under the [MIT License](LICENSE).
