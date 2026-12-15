import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum ProcessKind: String {
    case userApp = "用户应用"
    case menuBarApp = "菜单栏工具"
    case systemApp = "系统应用"
    case backgroundProcess = "后台进程"
}

struct AppMemoryItem: Identifiable, Equatable {
    let id: String
    let name: String
    let bundlePath: String?
    let pids: [Int32]
    let memoryMB: Int
    let processCount: Int
    let kind: ProcessKind
    var isProtected: Bool

    var formattedMemory: String {
        if memoryMB >= 1024 {
            return String(format: "%.2f GB", Double(memoryMB) / 1024.0)
        }
        return "\(memoryMB) MB"
    }

    var icon: NSImage {
        if let path = bundlePath, FileManager.default.fileExists(atPath: path) {
            return NSWorkspace.shared.icon(forFile: path)
        }
        if kind == .backgroundProcess {
            return NSImage(systemSymbolName: "terminal.fill", accessibilityDescription: "后台进程")
                ?? NSWorkspace.shared.icon(for: .unixExecutable)
        }
        return NSWorkspace.shared.icon(for: .applicationBundle)
    }
}

enum MemoryPressureLevel {
    case low
    case moderate
    case high

    var label: String {
        switch self {
        case .low: return "流畅"
        case .moderate: return "偏紧"
        case .high: return "吃紧"
        }
    }

    var color: Color {
        switch self {
        case .low: return Color(red: 0.24, green: 0.67, blue: 0.49)
        case .moderate: return Color(red: 0.85, green: 0.56, blue: 0.20)
        case .high: return Color(red: 0.84, green: 0.36, blue: 0.36)
        }
    }
}

enum AppFilter: String, CaseIterable {
    case all = "全部"
    case cleanable = "可清空"
    case protected = "常驻锁定"
}

final class MemoryViewModel: ObservableObject {
    @Published var apps: [AppMemoryItem] = []
    @Published var totalRAMGB: Double = 8.0
    @Published var usedRAMGB: Double = 0.0
    @Published var swapUsedMB: Double = 0.0
    @Published var swapUsedText: String = "0 MB"
    @Published var selectedFilter: AppFilter = .all
    @Published var isScanning: Bool = false
    @Published var isCleaning: Bool = false
    @Published var toastMessage: String? = nil

    private var protectedIDs: Set<String> = []
    private var toastWorkItem: DispatchWorkItem?

    // 默认自动锁住常见代理与核心工作软件，避免一键清空导致断网
    private static let defaultProtected: Set<String> = [
        "Clash Verge", "ClashX Pro 2", "ClashX Pro", "ClashX", "v2rayN",
        "Finder", "访达", "Antigravity", "Terminal", "终端", "iTerm"
    ]

    // 系统关键底层进程绝不展示、绝不误杀
    private static let criticalSystemProcesses: Set<String> = [
        "kernel_task", "launchd", "WindowServer", "loginwindow", "Dock",
        "SystemUIServer", "ControlCenter", "NotificationCenter", "mds",
        "mds_stores", "mdworker", "mdworker_shared", "coreaudiod",
        "bluetoothd", "airportd", "configd", "syslogd", "UserEventAgent",
        "cfprefsd", "distnoted", "trustd", "securityd", "bird", "cloudd",
        "Finder", "访达", "Spotlight", "runningboardd", "backboardd",
        "UniversalControl", "TextInputMenuAgent", "AirPlayUIAgent"
    ]

    private static var whitelistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".memguard_whitelist.json")
    }

    var usageRatio: Double {
        guard totalRAMGB > 0 else { return 0 }
        return min(max(usedRAMGB / totalRAMGB, 0.05), 1.0)
    }

    var pressureLevel: MemoryPressureLevel {
        if usageRatio >= 0.84 || swapUsedMB >= 2048 {
            return .high
        } else if usageRatio >= 0.66 || swapUsedMB >= 768 {
            return .moderate
        }
        return .low
    }

    var filteredApps: [AppMemoryItem] {
        switch selectedFilter {
        case .all:
            return apps
        case .cleanable:
            return apps.filter { !$0.isProtected }
        case .protected:
            return apps.filter { $0.isProtected }
        }
    }

    var lockedCount: Int {
        apps.filter { $0.isProtected }.count
    }

    var cleanableApps: [AppMemoryItem] {
        apps.filter { !$0.isProtected }
    }

    var cleanableTotalMB: Int {
        cleanableApps.reduce(0) { $0 + $1.memoryMB }
    }

    var formattedCleanableTotal: String {
        Self.formatMB(cleanableTotalMB)
    }

    var statusBarTitle: String {
        if swapUsedMB >= 1024 {
            return String(format: "%.1fG", swapUsedMB / 1024.0)
        } else if swapUsedMB >= 100 {
            return "\(Int(swapUsedMB))M"
        } else {
            return "\(Int(usageRatio * 100))%"
        }
    }

    init() {
        protectedIDs = Self.loadWhitelist()
        refresh()
    }

    // MARK: - 持久化白名单

    private static func loadWhitelist() -> Set<String> {
        let url = whitelistURL
        if let data = try? Data(contentsOf: url),
           let list = try? JSONDecoder().decode([String].self, from: data) {
            return Set(list)
        }
        saveWhitelist(defaultProtected)
        return defaultProtected
    }

    private static func saveWhitelist(_ set: Set<String>) {
        let sorted = Array(set).sorted()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(sorted) {
            try? data.write(to: whitelistURL, options: .atomic)
        }
    }

    func toggleProtection(for app: AppMemoryItem) {
        if protectedIDs.contains(app.id) {
            protectedIDs.remove(app.id)
            showToast("已解锁「\(app.name)」（一键清空时可关闭）")
        } else {
            protectedIDs.insert(app.id)
            showToast("已设为常驻锁定：\(app.name)")
        }
        Self.saveWhitelist(protectedIDs)

        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
            if let idx = apps.firstIndex(where: { $0.id == app.id }) {
                apps[idx].isProtected = protectedIDs.contains(app.id)
            }
        }
    }

    // MARK: - 实时刷新

    func refresh() {
        isScanning = true
        let currentProtected = protectedIDs

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let snapshot = Self.captureSnapshot(protectedIDs: currentProtected)

            DispatchQueue.main.async {
                withAnimation(.easeOut(duration: 0.25)) {
                    self.totalRAMGB = snapshot.totalGB
                    self.usedRAMGB = snapshot.usedGB
                    self.swapUsedMB = snapshot.swapMB
                    self.swapUsedText = snapshot.swapText
                    self.apps = snapshot.apps
                    self.isScanning = false
                }
            }
        }
    }

    // MARK: - 真实关闭引擎（优雅退出 -> 兜底结束 -> 实测释放量）

    func closeApp(_ app: AppMemoryItem) {
        guard !isCleaning else { return }
        guard !app.isProtected else {
            showToast("「\(app.name)」已常驻锁定，先点锁图标解锁")
            return
        }

        isCleaning = true
        let beforeUsedMB = Int(usedRAMGB * 1024.0)
        let estimatedMB = app.memoryMB
        let currentProtected = protectedIDs

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let ok = Self.terminateItem(app)
            Thread.sleep(forTimeInterval: 1.0)
            let after = Self.captureSnapshot(protectedIDs: currentProtected)
            let actualDeltaMB = max(0, beforeUsedMB - Int(after.usedGB * 1024.0))
            let displayFreedMB = actualDeltaMB >= 30 ? actualDeltaMB : (ok ? estimatedMB : 0)

            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.84)) {
                    self.totalRAMGB = after.totalGB
                    self.usedRAMGB = after.usedGB
                    self.swapUsedMB = after.swapMB
                    self.swapUsedText = after.swapText
                    self.apps = after.apps
                    self.isCleaning = false
                }
                if ok {
                    self.showToast("已关闭 \(app.name) · 释放约 \(Self.formatMB(displayFreedMB))")
                } else {
                    self.showToast("未能关闭 \(app.name)（可能有未保存弹窗或权限限制）")
                }
            }
        }
    }

    func cleanAll() {
        guard !isCleaning else { return }
        let targets = cleanableApps
        guard !targets.isEmpty else {
            showToast("没有未锁定的应用需要清空")
            return
        }

        isCleaning = true
        let beforeUsedMB = Int(usedRAMGB * 1024.0)
        let estimatedTotalMB = targets.reduce(0) { $0 + $1.memoryMB }
        let protectedCount = apps.count - targets.count
        let currentProtected = protectedIDs

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            var closedCount = 0
            for item in targets {
                if Self.terminateItem(item) {
                    closedCount += 1
                }
            }
            Thread.sleep(forTimeInterval: 1.3)
            let after = Self.captureSnapshot(protectedIDs: currentProtected)
            let actualDeltaMB = max(0, beforeUsedMB - Int(after.usedGB * 1024.0))
            let displayFreedMB = actualDeltaMB >= 50 ? actualDeltaMB : estimatedTotalMB

            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                    self.totalRAMGB = after.totalGB
                    self.usedRAMGB = after.usedGB
                    self.swapUsedMB = after.swapMB
                    self.swapUsedText = after.swapText
                    self.apps = after.apps
                    self.isCleaning = false
                }
                let freedText = Self.formatMB(displayFreedMB)
                if protectedCount > 0 {
                    self.showToast("已清空 \(closedCount) 项，释放约 \(freedText) · 保留 \(protectedCount) 个常驻")
                } else {
                    self.showToast("已清空 \(closedCount) 项 · 共释放约 \(freedText)")
                }
            }
        }
    }

    private static func terminateItem(_ item: AppMemoryItem) -> Bool {
        switch item.kind {
        case .userApp, .menuBarApp, .systemApp:
            let running = NSWorkspace.shared.runningApplications.filter { app in
                if let targetPath = item.bundlePath, let appPath = app.bundleURL?.path {
                    return appPath == targetPath
                }
                return app.localizedName == item.name
            }

            if !running.isEmpty {
                for app in running {
                    app.terminate()
                }
                for _ in 0..<12 {
                    if running.allSatisfy({ $0.isTerminated }) {
                        return true
                    }
                    Thread.sleep(forTimeInterval: 0.1)
                }
                for app in running where !app.isTerminated {
                    app.forceTerminate()
                }
                Thread.sleep(forTimeInterval: 0.2)
                if running.allSatisfy({ $0.isTerminated }) {
                    return true
                }
            }

            return terminatePIDs(item.pids)

        case .backgroundProcess:
            return terminatePIDs(item.pids)
        }
    }

    private static func terminatePIDs(_ pids: [Int32]) -> Bool {
        guard !pids.isEmpty else { return false }
        var sentAny = false
        for pid in pids where pid > 1 {
            if kill(pid, SIGTERM) == 0 {
                sentAny = true
            }
        }
        Thread.sleep(forTimeInterval: 0.45)
        for pid in pids where pid > 1 {
            if kill(pid, 0) == 0 {
                _ = kill(pid, SIGKILL)
            }
        }
        return sentAny
    }

    // MARK: - 提示条与格式化

    private func showToast(_ message: String) {
        toastWorkItem?.cancel()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            toastMessage = message
        }
        let item = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.25)) {
                self?.toastMessage = nil
            }
        }
        toastWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8, execute: item)
    }

    static func formatMB(_ mb: Int) -> String {
        if mb >= 1024 {
            return String(format: "%.2f GB", Double(mb) / 1024.0)
        }
        return "\(mb) MB"
    }

    // MARK: - 系统快照采集（NSWorkspace 主引擎 + ps 进程树汇总，零漏扫）

    private struct SystemSnapshot {
        let totalGB: Double
        let usedGB: Double
        let swapMB: Double
        let swapText: String
        let apps: [AppMemoryItem]
    }

    private struct RawProc {
        let pid: Int32
        let ppid: Int32
        let rssKB: Int
        let comm: String
    }

    private static func captureSnapshot(protectedIDs: Set<String>) -> SystemSnapshot {
        let totalBytes = ProcessInfo.processInfo.physicalMemory
        let totalGB = Double(totalBytes) / 1_073_741_824.0
        let usedGB = readUsedMemoryGB(totalGB: totalGB)
        let (swapMB, swapText) = readSwapUsage()
        let apps = scanProcesses(protectedIDs: protectedIDs)
        return SystemSnapshot(
            totalGB: totalGB,
            usedGB: usedGB,
            swapMB: swapMB,
            swapText: swapText,
            apps: apps
        )
    }

    private static func runShell(_ launchPath: String, _ args: [String]) -> String {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: launchPath)
        task.arguments = args
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            task.waitUntilExit()
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            return ""
        }
    }

    private static func readUsedMemoryGB(totalGB: Double) -> Double {
        let output = runShell("/usr/bin/vm_stat", [])
        var pageSize: Double = 16384
        if let firstLine = output.components(separatedBy: "\n").first,
           let range = firstLine.range(of: "page size of "),
           let bytesRange = firstLine.range(of: " bytes") {
            let sizeStr = firstLine[range.upperBound..<bytesRange.lowerBound]
            if let parsed = Double(sizeStr) { pageSize = parsed }
        }

        func pages(for key: String) -> Double {
            for line in output.components(separatedBy: "\n") where line.hasPrefix(key) {
                let digits = line.components(separatedBy: CharacterSet.decimalDigits.inverted).joined()
                return Double(digits) ?? 0
            }
            return 0
        }

        let active = pages(for: "Pages active:")
        let wired = pages(for: "Pages wired down:")
        let compressed = pages(for: "Pages occupied by compressor:")
        let usedBytes = (active + wired + compressed) * pageSize
        let usedGB = usedBytes / 1_073_741_824.0
        if usedGB <= 0.1 || usedGB > totalGB {
            return totalGB * 0.6
        }
        return usedGB
    }

    private static func readSwapUsage() -> (Double, String) {
        let output = runShell("/usr/sbin/sysctl", ["-n", "vm.swapusage"])
        guard let usedRange = output.range(of: "used = ") else {
            return (0, "0 MB")
        }
        let afterUsed = output[usedRange.upperBound...]
        let token = afterUsed.split(separator: " ").first.map(String.init) ?? "0M"
        let value = Double(token.trimmingCharacters(in: CharacterSet(charactersIn: "MGKBmgkb"))) ?? 0
        if token.uppercased().hasSuffix("G") {
            return (value * 1024, String(format: "%.2f GB", value))
        } else {
            if value >= 1024 {
                return (value, String(format: "%.2f GB", value / 1024.0))
            }
            return (value, "\(Int(value)) MB")
        }
    }

    private static func scanProcesses(protectedIDs: Set<String>) -> [AppMemoryItem] {
        let myPID = ProcessInfo.processInfo.processIdentifier
        let myBundleID = Bundle.main.bundleIdentifier ?? "com.local.memguard"
        let selfNames: Set<String> = ["内存管家", "MemGuard", "MemGuardPreview", "内存管家 Preview"]

        // 1. 解析全机进程表（pid, ppid, rss, comm）
        let psOut = runShell("/bin/ps", ["-axo", "pid,ppid,rss,comm"])
        var allProcs: [RawProc] = []
        var parentOf: [Int32: Int32] = [:]

        for rawLine in psOut.components(separatedBy: "\n") {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            let parts = trimmed.split(maxSplits: 3, omittingEmptySubsequences: true, whereSeparator: { $0.isWhitespace })
            guard parts.count == 4,
                  let pid = Int32(parts[0]),
                  let ppid = Int32(parts[1]),
                  let rssKB = Int(parts[2]),
                  pid != myPID,
                  rssKB > 0 else {
                continue
            }
            let comm = String(parts[3])
            allProcs.append(RawProc(pid: pid, ppid: ppid, rssKB: rssKB, comm: comm))
            parentOf[pid] = ppid
        }

        // 2. 用 NSWorkspace.shared.runningApplications 作为权威主列表（绝不漏掉抖音、微信、代理工具等）
        struct AppBucket {
            let id: String
            let name: String
            let bundlePath: String?
            let kind: ProcessKind
            var rootPIDs: Set<Int32>
            var pids: Set<Int32>
            var totalKB: Int
        }

        var bucketsByKey: [String: AppBucket] = [:]
        var pidToBucketKey: [Int32: String] = [:]

        for app in NSWorkspace.shared.runningApplications {
            if app.isTerminated { continue }
            if app.processIdentifier == myPID { continue }
            if app.bundleIdentifier == myBundleID { continue }

            // 仅保留正常前台应用（.regular）与用户安装的菜单栏常驻应用（.accessory）
            let policy = app.activationPolicy
            guard policy == .regular || policy == .accessory else { continue }

            let bundlePath = app.bundleURL?.path
            let displayName = app.localizedName
                ?? app.bundleURL?.deletingPathExtension().lastPathComponent
                ?? "未知应用"

            if selfNames.contains(displayName) || criticalSystemProcesses.contains(displayName) {
                continue
            }

            // 过滤掉系统底层私有框架内的 accessory 守护程序（如 CoreServices / InputMethods / PrivateFrameworks）
            if policy == .accessory {
                if let path = bundlePath,
                   (path.hasPrefix("/System/Library/") || path.hasPrefix("/usr/")) {
                    continue
                }
            }

            let kind: ProcessKind
            if let path = bundlePath,
               (path.hasPrefix("/System/Applications/") || path.contains("/Cryptexes/App/System/Applications/")) {
                kind = .systemApp
            } else if policy == .accessory {
                kind = .menuBarApp
            } else {
                kind = .userApp
            }

            // 使用规范路径（或名称）作为合并键，避免同一个 App 多个实例重复出现
            let key = bundlePath ?? displayName
            if var existing = bucketsByKey[key] {
                existing.rootPIDs.insert(app.processIdentifier)
                existing.pids.insert(app.processIdentifier)
                bucketsByKey[key] = existing
            } else {
                bucketsByKey[key] = AppBucket(
                    id: displayName,
                    name: displayName,
                    bundlePath: bundlePath,
                    kind: kind,
                    rootPIDs: [app.processIdentifier],
                    pids: [app.processIdentifier],
                    totalKB: 0
                )
            }
            pidToBucketKey[app.processIdentifier] = key
        }

        // 辅助函数：向上追溯父进程链，判断子进程归属哪个 App
        func findAncestorBucketKey(for pid: Int32) -> String? {
            var curr = pid
            var depth = 0
            while curr > 1 && depth < 12 {
                if let key = pidToBucketKey[curr] {
                    return key
                }
                guard let next = parentOf[curr], next != curr else { break }
                curr = next
                depth += 1
            }
            return nil
        }

        // 3. 把 ps 中的所有进程内存精准归属到对应 App（按 Bundle 路径前缀 OR 父进程树）
        var unmatchedBackground: [String: (pids: [Int32], totalKB: Int)] = [:]
        let bundleEntries: [(prefix: String, key: String)] = bucketsByKey.compactMap { key, bucket in
            guard let path = bucket.bundlePath else { return nil }
            return (path + "/", key)
        }

        for proc in allProcs {
            var matchedKey: String? = pidToBucketKey[proc.pid]

            if matchedKey == nil {
                for entry in bundleEntries where proc.comm.hasPrefix(entry.prefix) {
                    matchedKey = entry.key
                    break
                }
            }

            if matchedKey == nil {
                matchedKey = findAncestorBucketKey(for: proc.ppid)
            }

            if let key = matchedKey, var bucket = bucketsByKey[key] {
                bucket.totalKB += proc.rssKB
                bucket.pids.insert(proc.pid)
                bucketsByKey[key] = bucket
                continue
            }

            // 未归属到任何 App 的高占用后台独立进程（如 node / python / ollama / clash core）
            if proc.comm.hasPrefix("/System/Library/")
                || proc.comm.hasPrefix("/usr/libexec/")
                || proc.comm.hasPrefix("/sbin/") {
                continue
            }
            let procName = URL(fileURLWithPath: proc.comm).lastPathComponent
            if procName.isEmpty || criticalSystemProcesses.contains(procName) || selfNames.contains(procName) {
                continue
            }
            if proc.rssKB >= 30 * 1024 {
                var entry = unmatchedBackground[procName] ?? (pids: [], totalKB: 0)
                entry.pids.append(proc.pid)
                entry.totalKB += proc.rssKB
                unmatchedBackground[procName] = entry
            }
        }

        // 4. 组装最终列表（不截断正在运行的用户与菜单栏应用）
        var results: [AppMemoryItem] = bucketsByKey.values.map { bucket in
            let mb = max(1, bucket.totalKB / 1024)
            let isLocked = protectedIDs.contains(bucket.name)
                || (bucket.bundlePath.flatMap { URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent }.map { protectedIDs.contains($0) } ?? false)
            return AppMemoryItem(
                id: bucket.name,
                name: bucket.name,
                bundlePath: bucket.bundlePath,
                pids: Array(bucket.pids),
                memoryMB: mb,
                processCount: max(1, bucket.pids.count),
                kind: bucket.kind,
                isProtected: isLocked
            )
        }

        for (procName, info) in unmatchedBackground {
            let mb = info.totalKB / 1024
            guard mb >= 80 else { continue }
            results.append(
                AppMemoryItem(
                    id: procName,
                    name: procName,
                    bundlePath: nil,
                    pids: info.pids,
                    memoryMB: mb,
                    processCount: info.pids.count,
                    kind: .backgroundProcess,
                    isProtected: protectedIDs.contains(procName)
                )
            )
        }

        return results.sorted { $0.memoryMB > $1.memoryMB }
    }
}
