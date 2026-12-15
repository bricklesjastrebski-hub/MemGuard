import AppKit
import CoreGraphics
import Foundation

// 绘制符合 Apple HIG + Ins 极简审美的 macOS 圆角矩形（Squircle）应用图标
func renderIconPNG(size: Int) -> Data {
    let s = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else {
        fatalError("Failed to create CGContext")
    }

    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    // Apple HIG 规范：1024 画布内留 ~10% 安全边距，圆角约占图标边长 22.37%
    let inset = s * 0.098
    let iconRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = iconRect.width * 0.225

    let squirclePath = CGPath(
        roundedRect: iconRect,
        cornerWidth: cornerRadius,
        cornerHeight: cornerRadius,
        transform: nil
    )

    // 1. 极柔和底部悬浮阴影
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.018),
        blur: s * 0.036,
        color: CGColor(red: 0.06, green: 0.12, blue: 0.10, alpha: 0.22)
    )
    ctx.addPath(squirclePath)
    ctx.setFillColor(CGColor(red: 0.96, green: 0.97, blue: 0.96, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // 2. 裁剪到 Squircle 内绘制背景渐变（Ins 奶油白 -> 极淡冷雾灰）
    ctx.saveGState()
    ctx.addPath(squirclePath)
    ctx.clip()

    let bgColors = [
        CGColor(red: 0.992, green: 0.994, blue: 0.988, alpha: 1.0), // 顶部柔白
        CGColor(red: 0.925, green: 0.945, blue: 0.935, alpha: 1.0)  // 底部极淡雾绿灰
    ] as CFArray
    if let bgGradient = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            bgGradient,
            start: CGPoint(x: iconRect.midX, y: iconRect.maxY),
            end: CGPoint(x: iconRect.midX, y: iconRect.minY),
            options: []
        )
    }

    // 柔和中心径向微光（增加通透感）
    let glowColors = [
        CGColor(red: 0.24, green: 0.70, blue: 0.51, alpha: 0.13),
        CGColor(red: 0.24, green: 0.70, blue: 0.51, alpha: 0.0)
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0.0, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: iconRect.midX, y: iconRect.midY),
            startRadius: 0,
            endCenter: CGPoint(x: iconRect.midX, y: iconRect.midY),
            endRadius: iconRect.width * 0.48,
            options: []
        )
    }

    // 3. 极简中心圆盘卡片（类似 Apple 健康/天气的干净层次）
    let center = CGPoint(x: iconRect.midX, y: iconRect.midY)
    let trackRadius = iconRect.width * 0.275
    let strokeWidth = iconRect.width * 0.072

    // 外层极细轨道（低对比灰绿）
    ctx.saveGState()
    ctx.setLineWidth(strokeWidth)
    ctx.setLineCap(.round)
    ctx.setStrokeColor(CGColor(red: 0.12, green: 0.18, blue: 0.15, alpha: 0.08))
    ctx.addArc(center: center, radius: trackRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    ctx.strokePath()
    ctx.restoreGState()

    // 主弧线（约 72% 开放式呼吸圆环，鼠尾草绿渐变）
    let startAngle = CGFloat.pi * 0.5
    let endAngle = startAngle - CGFloat.pi * 2 * 0.72

    ctx.saveGState()
    let arcPath = CGMutablePath()
    arcPath.addArc(center: center, radius: trackRadius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
    let strokedArc = arcPath.copy(
        strokingWithWidth: strokeWidth,
        lineCap: .round,
        lineJoin: .round,
        miterLimit: 10
    )
    ctx.addPath(strokedArc)
    ctx.clip()

    let ringColors = [
        CGColor(red: 0.30, green: 0.78, blue: 0.58, alpha: 1.0), // 清新薄荷鼠尾草
        CGColor(red: 0.16, green: 0.56, blue: 0.41, alpha: 1.0)  // 沉静松绿
    ] as CFArray
    if let ringGradient = CGGradient(colorsSpace: colorSpace, colors: ringColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            ringGradient,
            start: CGPoint(x: center.x - trackRadius, y: center.y + trackRadius),
            end: CGPoint(x: center.x + trackRadius, y: center.y - trackRadius),
            options: []
        )
    }
    ctx.restoreGState()

    // 4. 中心极简符号：一枚干净的圆角芯片核心（低饱和炭黑，克制高级）
    let chipSize = iconRect.width * 0.175
    let chipRect = CGRect(
        x: center.x - chipSize / 2,
        y: center.y - chipSize / 2,
        width: chipSize,
        height: chipSize
    )
    let chipPath = CGPath(
        roundedRect: chipRect,
        cornerWidth: chipSize * 0.30,
        cornerHeight: chipSize * 0.30,
        transform: nil
    )
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.008),
        blur: s * 0.02,
        color: CGColor(red: 0.10, green: 0.22, blue: 0.17, alpha: 0.18)
    )
    ctx.addPath(chipPath)
    ctx.setFillColor(CGColor(red: 0.15, green: 0.19, blue: 0.18, alpha: 0.92))
    ctx.fillPath()
    ctx.restoreGState()

    // 芯片中心极小呼吸光点（代表轻盈释放）
    let dotSize = chipSize * 0.34
    let dotRect = CGRect(
        x: center.x - dotSize / 2,
        y: center.y - dotSize / 2,
        width: dotSize,
        height: dotSize
    )
    ctx.setFillColor(CGColor(red: 0.45, green: 0.87, blue: 0.69, alpha: 1.0))
    ctx.fillEllipse(in: dotRect)

    // 5. 苹果标志性的内边缘玻璃微高光描边
    ctx.addPath(squirclePath)
    ctx.setLineWidth(max(1.0, s * 0.004))
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.75))
    ctx.strokePath()

    ctx.restoreGState()

    guard let image = ctx.makeImage() else { fatalError("Failed to make CGImage") }
    let rep = NSBitmapImageRep(cgImage: image)
    guard let pngData = rep.representation(using: .png, properties: [:]) else {
        fatalError("Failed to encode PNG")
    }
    return pngData
}

func appendUInt32BE(_ data: inout Data, _ value: UInt32) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: generate_icon <output.icns> [preview.png]\n", stderr)
    exit(1)
}
let icnsPath = args[1]

// macOS 标准 PNG-backed ICNS OSTypes
let entries: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("icp6", 64),
    ("ic07", 128),
    ("ic08", 256),
    ("ic09", 512),
    ("ic10", 1024),
    ("ic11", 32),
    ("ic12", 64),
    ("ic13", 256),
    ("ic14", 512)
]

var body = Data()
var cachedPNG: [Int: Data] = [:]

for (osType, px) in entries {
    let png = cachedPNG[px] ?? renderIconPNG(size: px)
    cachedPNG[px] = png
    body.append(osType.data(using: .ascii)!)
    appendUInt32BE(&body, UInt32(8 + png.count))
    body.append(png)
}

var icns = Data()
icns.append("icns".data(using: .ascii)!)
appendUInt32BE(&icns, UInt32(8 + body.count))
icns.append(body)

try! icns.write(to: URL(fileURLWithPath: icnsPath))

if args.count >= 3, let preview = cachedPNG[512] {
    try! preview.write(to: URL(fileURLWithPath: args[2]))
}
print("Generated ICNS successfully: \(icnsPath)")
