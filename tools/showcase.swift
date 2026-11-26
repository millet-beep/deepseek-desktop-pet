import AppKit

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let W = 1240.0, H = 700.0
let image = NSImage(size: NSSize(width: W, height: H))
image.lockFocus()
NSGraphicsContext.current?.imageInterpolation = .high

let bg = NSGradient(colors: [
    NSColor(calibratedRed: 0.84, green: 0.92, blue: 1.0, alpha: 1),
    NSColor(calibratedRed: 0.94, green: 0.96, blue: 0.98, alpha: 1),
    NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.91, alpha: 1)
])!
bg.draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -35)

for (center, radius, alpha) in [
    (NSPoint(x: 240, y: 560), 260.0, 0.30),
    (NSPoint(x: 1030, y: 540), 260.0, 0.26)
] {
    let g = NSGradient(colors: [NSColor(calibratedWhite: 1, alpha: alpha), NSColor(calibratedWhite: 1, alpha: 0)])!
    g.draw(in: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2), relativeCenterPosition: .zero)
}

// macOS menu bar
NSColor(calibratedWhite: 1, alpha: 0.32).setFill()
NSRect(x: 0, y: H - 30, width: W, height: 30).fill()
let font12 = NSFont.systemFont(ofSize: 11.5, weight: .medium)
let ink = NSColor(calibratedWhite: 0.24, alpha: 0.72)
for (text, x) in [("小鲸桌面宠物", 22.0), ("文件", 122.0), ("编辑", 162.0), ("显示", 202.0)] {
    (text as NSString).draw(at: NSPoint(x: x, y: H - 21), withAttributes: [.font: font12, .foregroundColor: ink])
}
let clock = "周五 16:32"
let cw = (clock as NSString).size(withAttributes: [.font: font12]).width
(clock as NSString).draw(at: NSPoint(x: W - 24 - cw, y: H - 21), withAttributes: [.font: font12, .foregroundColor: ink])

// desktop window behind the pet
let card = NSRect(x: 40, y: 90, width: 1160, height: 440)
NSGraphicsContext.saveGraphicsState()
let cardPath = NSBezierPath(roundedRect: card, xRadius: 20, yRadius: 20)
cardPath.addClip()
NSColor(calibratedWhite: 1, alpha: 0.28).setFill()
card.fill()
NSColor(calibratedWhite: 1, alpha: 0.4).setStroke()
cardPath.lineWidth = 1.4
cardPath.stroke()
NSColor(calibratedWhite: 1, alpha: 0.38).setFill()
NSRect(x: card.minX, y: card.maxY - 38, width: card.width, height: 38).fill()
for (i, color) in [NSColor(calibratedRed: 1, green: 0.42, blue: 0.4, alpha: 0.8),
                   NSColor(calibratedRed: 1, green: 0.77, blue: 0.34, alpha: 0.8),
                   NSColor(calibratedRed: 0.45, green: 0.82, blue: 0.53, alpha: 0.8)].enumerated() {
    color.setFill()
    NSBezierPath(ovalIn: NSRect(x: card.minX + 18 + CGFloat(i) * 18, y: card.maxY - 23, width: 9, height: 9)).fill()
}
("workbench — 今天也要好好吃饭" as NSString).draw(
    at: NSPoint(x: card.minX + 82, y: card.maxY - 25),
    withAttributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: NSColor(calibratedWhite: 0.34, alpha: 0.55)]
)
let colors = [
    NSColor(calibratedRed: 0.47, green: 0.65, blue: 0.9, alpha: 0.26),
    NSColor(calibratedRed: 0.95, green: 0.68, blue: 0.45, alpha: 0.24),
    NSColor(calibratedRed: 0.55, green: 0.78, blue: 0.74, alpha: 0.24)
]
for row in 0..<7 {
    let y = card.maxY - 78 - CGFloat(row) * 40
    let x = card.minX + 46 + (row % 3 == 0 ? 20 : 0)
    let width = CGFloat(180 + (row * 83) % 420)
    colors[row % colors.count].setFill()
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: width, height: 8), xRadius: 4, yRadius: 4).fill()
}
NSGraphicsContext.restoreGraphicsState()

// dock
let dock = NSRect(x: 360, y: 18, width: 520, height: 58)
let dockPath = NSBezierPath(roundedRect: dock, xRadius: 16, yRadius: 16)
NSColor(calibratedWhite: 1, alpha: 0.55).setFill()
dockPath.fill()
NSColor(calibratedWhite: 1, alpha: 0.45).setStroke()
dockPath.lineWidth = 1
dockPath.stroke()
let iconColors = [
    NSColor(calibratedRed: 0.44, green: 0.68, blue: 1.0, alpha: 0.95),
    NSColor(calibratedRed: 0.98, green: 0.72, blue: 0.44, alpha: 0.95),
    NSColor(calibratedRed: 0.56, green: 0.84, blue: 0.74, alpha: 0.95),
    NSColor(calibratedRed: 0.83, green: 0.66, blue: 0.94, alpha: 0.95),
    NSColor(calibratedRed: 1.0, green: 0.58, blue: 0.66, alpha: 0.95),
    NSColor(calibratedRed: 0.58, green: 0.73, blue: 0.92, alpha: 0.95)
]
for (i, color) in iconColors.enumerated() {
    color.setFill()
    NSBezierPath(roundedRect: NSRect(x: dock.minX + 22 + CGFloat(i) * 52, y: dock.minY + 12, width: 36, height: 36), xRadius: 10, yRadius: 10).fill()
}

func drawPreview(_ name: String, at point: NSPoint) {
    let url = root.appendingPathComponent("assets/previews/preview-\(name).png")
    guard let img = NSImage(contentsOf: url) else { return }
    img.draw(in: NSRect(origin: point, size: NSSize(width: 340, height: 240)), from: .zero, operation: .sourceOver, fraction: 1)
}
drawPreview("run", at: NSPoint(x: 70, y: 102))
drawPreview("life", at: NSPoint(x: 450, y: 102))
drawPreview("eat", at: NSPoint(x: 830, y: 102))

// labels
let labelAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont(name: "PingFang SC", size: 11) ?? NSFont.systemFont(ofSize: 11),
    .foregroundColor: NSColor(calibratedRed: 0.26, green: 0.42, blue: 0.67, alpha: 0.7)
]
for (text, x) in [("会走 · 会跑", 168.0), ("19:00 · 下班提醒", 548.0), ("双击 · 白米饭", 925.0)] {
    let w = (text as NSString).size(withAttributes: [.font: labelAttrs[.font] as! NSFont]).width
    (text as NSString).draw(at: NSPoint(x: x - w / 2, y: 344), withAttributes: labelAttrs)
}

// heading
let titleAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont(name: "PingFang SC Semibold", size: 38) ?? NSFont.systemFont(ofSize: 38, weight: .semibold),
    .foregroundColor: NSColor(calibratedRed: 0.10, green: 0.22, blue: 0.45, alpha: 0.96)
]
("小鲸 · 桌面宠物" as NSString).draw(at: NSPoint(x: 64, y: 600), withAttributes: titleAttrs)
let subAttrs: [NSAttributedString.Key: Any] = [
    .font: NSFont(name: "PingFang SC", size: 16) ?? NSFont.systemFont(ofSize: 16),
    .foregroundColor: NSColor(calibratedRed: 0.25, green: 0.39, blue: 0.62, alpha: 0.72)
]
("原图直抠 · 3cm × 3cm · 会走会跑会吃白米饭 · 打工人作息提醒" as NSString).draw(at: NSPoint(x: 66, y: 565), withAttributes: subAttrs)

let pill = NSRect(x: 66, y: 520, width: 224, height: 27)
NSColor(calibratedRed: 0.89, green: 0.95, blue: 1.0, alpha: 0.9).setFill()
NSBezierPath(roundedRect: pill, xRadius: 13, yRadius: 13).fill()
("原生 macOS · 透明点击穿透" as NSString).draw(
    at: NSPoint(x: 80, y: 527),
    withAttributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: NSColor(calibratedRed: 0.23, green: 0.42, blue: 0.72, alpha: 0.92)]
)

image.unlockFocus()
guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) else { fatalError("encode") }
try png.write(to: root.appendingPathComponent("assets/showcase.png"))
print("wrote showcase")
