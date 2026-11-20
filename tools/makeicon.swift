import AppKit

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let sourceURL = root.appendingPathComponent("assets/claude-chan-cutout.png")
guard let source = NSImage(contentsOf: sourceURL) else {
    fatalError("missing cutout")
}
let size = NSSize(width: 1024, height: 1024)
let canvas = NSImage(size: size)
canvas.lockFocus()
NSGraphicsContext.current?.imageInterpolation = .high

NSColor.clear.setFill()
NSRect(x: 0, y: 0, width: 1024, height: 1024).fill()

for i in stride(from: 10, through: 1, by: -1) {
    let inset = CGFloat(i) * 2
    let rect = NSRect(x: 50 - inset, y: 42 + inset, width: 924 + inset * 2, height: 924 + inset * 2)
    NSColor(calibratedRed: 0.10, green: 0.24, blue: 0.52, alpha: 0.018).setFill()
    NSBezierPath(roundedRect: rect, xRadius: 206, yRadius: 206).fill()
}

let tileRect = NSRect(x: 56, y: 56, width: 912, height: 912)
let tile = NSBezierPath(roundedRect: tileRect, xRadius: 206, yRadius: 206)
NSGraphicsContext.saveGraphicsState()
tile.addClip()

let background = NSGradient(colors: [
    NSColor(calibratedRed: 0.80, green: 0.90, blue: 1.0, alpha: 1),
    NSColor(calibratedRed: 0.92, green: 0.96, blue: 1.0, alpha: 1),
    NSColor(calibratedRed: 1.0, green: 0.98, blue: 0.94, alpha: 1)
])!
background.draw(in: tileRect, angle: -60)

// soft light blooms
for (center, radius, alpha) in [
    (NSPoint(x: 260, y: 760), 300.0, 0.4),
    (NSPoint(x: 760, y: 680), 260.0, 0.26)
] {
    let g = NSGradient(colors: [NSColor(calibratedWhite: 1, alpha: alpha), NSColor(calibratedWhite: 1, alpha: 0)])!
    g.draw(in: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2), relativeCenterPosition: .zero)
}

let sourceSize = source.size
let targetWidth: CGFloat = 912
let targetHeight = targetWidth * sourceSize.height / sourceSize.width
let drawRect = NSRect(x: tileRect.minX, y: tileRect.midY - targetHeight / 2,
                      width: targetWidth, height: targetHeight)
source.draw(in: drawRect, from: NSRect(origin: .zero, size: sourceSize),
            operation: .sourceOver, fraction: 1.0)

NSGraphicsContext.restoreGraphicsState()

let ring = NSBezierPath(roundedRect: NSRect(x: 72, y: 72, width: 880, height: 880),
                        xRadius: 192, yRadius: 192)
ring.lineWidth = 7
NSColor(calibratedWhite: 1.0, alpha: 0.72).setStroke()
ring.stroke()

tile.lineWidth = 10
NSColor(calibratedRed: 0.17, green: 0.32, blue: 0.62, alpha: 0.38).setStroke()
tile.stroke()

canvas.unlockFocus()

guard let tiff = canvas.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fatalError("could not encode icon")
}
try png.write(to: root.appendingPathComponent("assets/appicon-1024.png"))

let small = NSImage(size: NSSize(width: 512, height: 512))
small.lockFocus()
canvas.draw(in: NSRect(x: 0, y: 0, width: 512, height: 512))
small.unlockFocus()
if let tiff = small.tiffRepresentation,
   let rep = NSBitmapImageRep(data: tiff),
   let png = rep.representation(using: .png, properties: [:]) {
    try png.write(to: root.appendingPathComponent("assets/appicon.png"))
}
print("icon written")
