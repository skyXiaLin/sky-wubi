import AppKit
import CoreGraphics
let path = CommandLine.arguments[1]
guard let document = CGPDFDocument(URL(fileURLWithPath: path) as CFURL), let page = document.page(at: 1) else { fatalError("Missing menu PDF") }
let box = page.getBoxRect(.mediaBox)
precondition(box.width == 18 && box.height == 18, "Menu icon must be 18x18 logical points")
let ctx = CGContext(data: nil, width: 180, height: 180, bitsPerComponent: 8, bytesPerRow: 720,
    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.scaleBy(x: 10, y: 10)
ctx.drawPDFPage(page)
let pixels = ctx.data!.assumingMemoryBound(to: UInt8.self)
var minX = 180, minY = 180, maxX = -1, maxY = -1
var bluePixels = 0
for y in 0..<180 { for x in 0..<180 {
    if pixels[y*720+x*4+3] > 16 {
        minX = min(minX,x); minY = min(minY,y); maxX = max(maxX,x); maxY = max(maxY,y)
        if Int(pixels[y*720+x*4+2]) > Int(pixels[y*720+x*4])+40 { bluePixels += 1 }
    }
}}
precondition(maxX > minX && maxY > minY, "Empty logo")
precondition(bluePixels > 3000, "Menu must contain the blue logo, not the old monochrome glyph")
precondition(abs(Double(minX+maxX)/2-89.5) < 3 && abs(Double(minY+maxY)/2-89.5) < 3, "Glyph must be visually centered")
print("PASS menu icon: 18x18pt PDF; blue logo centered within 0.3pt")
if CommandLine.arguments.count > 2 {
    let bitmap = NSBitmapImageRep(cgImage:ctx.makeImage()!)
    try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[2]))
}
