import Foundation
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins
import AppKit

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let src = root.appendingPathComponent("assets/claude-chan.jpg")
guard let image = NSImage(contentsOf: src),
      let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
    fatalError("no image")
}

let handler = VNImageRequestHandler(cgImage: cg, options: [:])
guard #available(macOS 14.0, *) else { fatalError("macOS 14 required") }
let request = VNGenerateForegroundInstanceMaskRequest()
try handler.perform([request])
guard let result = request.results?.first else { fatalError("no foreground instance") }
let pixelBuffer = try result.generateScaledMaskForImage(forInstances: result.allInstances, from: handler)

let context = CIContext(options: [.workingColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!])
let original = CIImage(cgImage: cg)
var mask = CIImage(cvPixelBuffer: pixelBuffer)

let blur = CIFilter.gaussianBlur()
blur.inputImage = mask
blur.radius = 0.6
if let softened = blur.outputImage { mask = softened }

let erode = CIFilter.morphologyMinimum()
erode.inputImage = mask
erode.radius = 0.35
if let eroded = erode.outputImage { mask = eroded }

let clear = CIImage(color: CIColor(red: 0, green: 0, blue: 0, alpha: 0)).cropped(to: original.extent)
let blend = CIFilter.blendWithMask()
blend.inputImage = original
blend.backgroundImage = clear
blend.maskImage = mask
guard let output = blend.outputImage else { fatalError("blend failed") }

let extent = output.extent
let cropRect = extent.insetBy(dx: 4, dy: 4)
guard let outCG = context.createCGImage(output, from: cropRect) else { fatalError("render failed") }
let rep = NSBitmapImageRep(cgImage: outCG)
rep.size = NSSize(width: outCG.width, height: outCG.height)
guard let png = rep.representation(using: .png, properties: [:]) else { fatalError("encode failed") }
try png.write(to: root.appendingPathComponent("assets/claude-chan-cutout.png"))
print("cutout", outCG.width, outCG.height, "bytes", png.count)

// checkerboard preview at 2x
let scale = 2
let previewW = outCG.width * scale
let previewH = outCG.height * scale
let preview = NSImage(size: NSSize(width: previewW, height: previewH))
preview.lockFocus()
NSGraphicsContext.current?.imageInterpolation = .high
let tile = 36
for y in stride(from: 0, to: previewH + tile, by: tile) {
    for x in stride(from: 0, to: previewW + tile, by: tile) {
        let even = ((x / tile) + (y / tile)) % 2 == 0
        (even ? NSColor(calibratedWhite: 0.28, alpha: 1) : NSColor(calibratedWhite: 0.38, alpha: 1)).setFill()
        NSRect(x: x, y: y, width: tile, height: tile).fill()
    }
}
NSImage(cgImage: outCG, size: NSSize(width: previewW, height: previewH)).draw(in: NSRect(x: 0, y: 0, width: previewW, height: previewH))
preview.unlockFocus()
if let tiff = preview.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
   let data = rep.representation(using: .png, properties: [:]) {
    try data.write(to: root.appendingPathComponent("build/cutout-checker-v2.png"))
}
