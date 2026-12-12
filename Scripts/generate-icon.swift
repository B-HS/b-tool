import AppKit
import Foundation

let canvas = 1024
let tileInset: CGFloat = 100
let tileRadius: CGFloat = 185
let padSize = NSSize(width: 600, height: 430)
let padRadius: CGFloat = 70
let fingerCenterOffsets: [(x: CGFloat, y: CGFloat, radius: CGFloat)] = [
    (-205, -6, 48),
    (-69, 52, 53),
    (69, 36, 51),
    (205, -34, 43)
]
let iconSizes: [(pixels: Int, name: String, size: String, scale: String)] = [
    (16, "icon_16x16.png", "16x16", "1x"),
    (32, "icon_16x16@2x.png", "16x16", "2x"),
    (32, "icon_32x32.png", "32x32", "1x"),
    (64, "icon_32x32@2x.png", "32x32", "2x"),
    (128, "icon_128x128.png", "128x128", "1x"),
    (256, "icon_128x128@2x.png", "128x128", "2x"),
    (256, "icon_256x256.png", "256x256", "1x"),
    (512, "icon_256x256@2x.png", "256x256", "2x"),
    (512, "icon_512x512.png", "512x512", "1x"),
    (1024, "icon_512x512@2x.png", "512x512", "2x")
]
let readmeIconPixels = 200

let root = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? FileManager.default.currentDirectoryPath)
let resources = root.appending(path: "Resources")
let assetDirectory = root.appending(path: "Sources/Resources/Assets.xcassets/AppIcon.appiconset")
try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: assetDirectory, withIntermediateDirectories: true)

guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: canvas,
    pixelsHigh: canvas,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
), let graphicsContext = NSGraphicsContext(bitmapImageRep: bitmap) else {
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = graphicsContext
graphicsContext.imageInterpolation = .high

let bounds = NSRect(x: 0, y: 0, width: canvas, height: canvas)
let tileRect = bounds.insetBy(dx: tileInset, dy: tileInset)
let tile = NSBezierPath(roundedRect: tileRect, xRadius: tileRadius, yRadius: tileRadius)

NSGraphicsContext.saveGraphicsState()
let tileShadow = NSShadow()
tileShadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
tileShadow.shadowOffset = NSSize(width: 0, height: -14)
tileShadow.shadowBlurRadius = 28
tileShadow.set()
NSColor.black.setFill()
tile.fill()
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.saveGraphicsState()
tile.addClip()
NSGradient(colors: [
    NSColor(srgbRed: 0.07, green: 0.10, blue: 0.24, alpha: 1),
    NSColor(srgbRed: 0.16, green: 0.30, blue: 0.62, alpha: 1)
])?.draw(in: tileRect, angle: -60)

NSGradient(colors: [
    NSColor.white.withAlphaComponent(0),
    NSColor.white.withAlphaComponent(0.14)
])?.draw(in: tileRect, angle: 90)

let padRect = NSRect(
    x: (CGFloat(canvas) - padSize.width) / 2,
    y: (CGFloat(canvas) - padSize.height) / 2 - 20,
    width: padSize.width,
    height: padSize.height
)
let pad = NSBezierPath(roundedRect: padRect, xRadius: padRadius, yRadius: padRadius)

NSGraphicsContext.saveGraphicsState()
let padShadow = NSShadow()
padShadow.shadowColor = NSColor.black.withAlphaComponent(0.4)
padShadow.shadowOffset = NSSize(width: 0, height: -16)
padShadow.shadowBlurRadius = 30
padShadow.set()
NSColor.white.setFill()
pad.fill()
NSGraphicsContext.restoreGraphicsState()

NSGradient(colors: [
    NSColor(srgbRed: 0.97, green: 0.98, blue: 1.0, alpha: 1),
    NSColor(srgbRed: 0.80, green: 0.85, blue: 0.94, alpha: 1)
])?.draw(in: pad, angle: -90)

let padEdge = NSBezierPath(roundedRect: padRect.insetBy(dx: 2, dy: 2), xRadius: padRadius - 2, yRadius: padRadius - 2)
padEdge.lineWidth = 4
NSColor.white.withAlphaComponent(0.85).setStroke()
padEdge.stroke()

let fingerGradient = NSGradient(colors: [
    NSColor(srgbRed: 0.30, green: 0.80, blue: 1.0, alpha: 1),
    NSColor(srgbRed: 0.10, green: 0.40, blue: 0.95, alpha: 1)
])
for finger in fingerCenterOffsets {
    let center = NSPoint(x: padRect.midX + finger.x, y: padRect.midY + finger.y)
    let ripple = NSBezierPath(ovalIn: NSRect(
        x: center.x - finger.radius * 1.6,
        y: center.y - finger.radius * 1.6,
        width: finger.radius * 3.2,
        height: finger.radius * 3.2
    ))
    NSColor(srgbRed: 0.10, green: 0.40, blue: 0.95, alpha: 0.12).setFill()
    ripple.fill()
    let halo = NSBezierPath(ovalIn: NSRect(
        x: center.x - finger.radius * 1.3,
        y: center.y - finger.radius * 1.3,
        width: finger.radius * 2.6,
        height: finger.radius * 2.6
    ))
    NSColor(srgbRed: 0.10, green: 0.40, blue: 0.95, alpha: 0.22).setFill()
    halo.fill()
    let dot = NSBezierPath(ovalIn: NSRect(
        x: center.x - finger.radius,
        y: center.y - finger.radius,
        width: finger.radius * 2,
        height: finger.radius * 2
    ))
    fingerGradient?.draw(in: dot, angle: -90)
}
NSGraphicsContext.restoreGraphicsState()

let tileEdge = NSBezierPath(roundedRect: tileRect.insetBy(dx: 1.5, dy: 1.5), xRadius: tileRadius - 1.5, yRadius: tileRadius - 1.5)
tileEdge.lineWidth = 3
NSColor.white.withAlphaComponent(0.22).setStroke()
tileEdge.stroke()

NSGraphicsContext.restoreGraphicsState()

guard let master = bitmap.representation(using: .png, properties: [:]) else {
    exit(1)
}

let masterURL = resources.appending(path: "icon-1024.png")
try master.write(to: masterURL, options: .atomic)

let resize = { (pixels: Int, destination: URL) throws in
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/sips")
    process.arguments = ["-z", "\(pixels)", "\(pixels)", masterURL.path, "--out", destination.path]
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    try process.run()
    process.waitUntilExit()
    if process.terminationStatus != 0 {
        exit(1)
    }
}

for icon in iconSizes {
    try resize(icon.pixels, assetDirectory.appending(path: icon.name))
}
try resize(readmeIconPixels, resources.appending(path: "icon.png"))

let imageEntries = iconSizes
    .map { "    { \"filename\" : \"\($0.name)\", \"idiom\" : \"mac\", \"scale\" : \"\($0.scale)\", \"size\" : \"\($0.size)\" }" }
    .joined(separator: ",\n")
let contents = """
{
  "images" : [
\(imageEntries)
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}

"""
try contents.write(to: assetDirectory.appending(path: "Contents.json"), atomically: true, encoding: .utf8)
