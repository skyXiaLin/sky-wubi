import AppKit
import Foundation
import CoreGraphics
// Package the user-approved, image_gen-extracted logo without redrawing it.
let directory = CommandLine.arguments[1]
let source = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "Resources/SkyWubiLogo.png"
guard let logo = NSImage(contentsOfFile: source), logo.isValid else { fatalError("Missing SkyWubiLogo.png") }
logo.isTemplate = false
try FileManager.default.createDirectory(atPath: directory + "/QingWubi.iconset", withIntermediateDirectories: true)
func png(size: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    NSGraphicsContext.current?.imageInterpolation = .high
    logo.draw(in: NSRect(x: 0, y: 0, width: size, height: size), from: .zero, operation: .copy, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}
for size in [16,32,128,256,512] {
    try png(size:size).write(to: URL(fileURLWithPath: directory + "/QingWubi.iconset/icon_\(size)x\(size).png"))
    try png(size:size*2).write(to: URL(fileURLWithPath: directory + "/QingWubi.iconset/icon_\(size)x\(size)@2x.png"))
}
// NSImage.isTemplate here does not configure the separate system TIS renderer.
// Info.plist explicitly disables template rendering at source and mode level.
// Use a fresh name and native TIFF with 1x/2x reps, both 18 logical points.
let menuReps = [18, 36].map { pixels -> NSBitmapImageRep in
    let rep = NSBitmapImageRep(data: png(size: pixels))!
    rep.size = NSSize(width: 18, height: 18)
    return rep
}
let menuData = NSBitmapImageRep.representationOfImageReps(in: menuReps, using: .tiff, properties: [:])!
try menuData.write(to: URL(fileURLWithPath: directory + "/SkyWubiMenuColor.tiff"))
