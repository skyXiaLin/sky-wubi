// Package the approved logo in ICO without redesigning it.
import AppKit
import Foundation
guard let logo = NSImage(contentsOfFile: CommandLine.arguments[1]) else { fatalError("Missing logo") }
var images: [(Int, Data)] = []
for size in [16, 32, 48, 256] {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    logo.draw(in: NSRect(x: 0, y: 0, width: size, height: size), from: .zero, operation: .copy, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
    images.append((size, rep.representation(using: .png, properties: [:])!))
}
var data = Data()
func u16(_ n: Int) { data.append(UInt8(n & 255)); data.append(UInt8((n >> 8) & 255)) }
func u32(_ n: Int) { u16(n & 65535); u16((n >> 16) & 65535) }
u16(0); u16(1); u16(images.count)
var offset = 6 + 16 * images.count
for (size, png) in images {
    data.append(UInt8(size & 255)); data.append(UInt8(size & 255))
    data.append(0); data.append(0); u16(1); u16(32); u32(png.count); u32(offset)
    offset += png.count
}
for (_, png) in images { data.append(png) }
try data.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
