import AppKit
import Foundation

let path = CommandLine.arguments[1]
let plistPath = CommandLine.arguments[2]
let info = try PropertyListSerialization.propertyList(from: Data(contentsOf: URL(fileURLWithPath: plistPath)), format: nil) as! [String: Any]
func checkColorConfiguration(_ dict: [String: Any], keys: [String]) {
    precondition((dict["TISIconIsTemplate"] as? Bool) == false, "TIS must explicitly preserve color")
    for key in keys {
        precondition((dict[key] as? String) == URL(fileURLWithPath:path).lastPathComponent, "Icon reference mismatch: \(key)")
    }
}
checkColorConfiguration(info, keys: ["tsInputMethodIconFileKey", "tsInputMethodAlternateIconFileKey"])
let components = info["ComponentInputModeDict"] as! [String: Any]
let modes = components["tsInputModeListKey"] as! [String: [String: Any]]
for (_, mode) in modes {
    checkColorConfiguration(mode, keys: ["tsInputModeMenuIconFileKey", "tsInputModeAlternateMenuIconFileKey"])
}
let reps = NSBitmapImageRep.imageReps(withContentsOfFile: path) as! [NSBitmapImageRep]
precondition(reps.count == 2 && Set(reps.map { $0.pixelsWide }) == Set([18,36]), "Need 1x and 2x TIFF")
for rep in reps {
    precondition(abs(rep.size.width-18) < 0.01 && abs(rep.size.height-18) < 0.01, "Must remain 18 logical points")
    var blue = 0, white = 0, transparent = 0
    var minX = rep.pixelsWide, minY = rep.pixelsHigh, maxX = -1, maxY = -1
    for y in 0..<rep.pixelsHigh { for x in 0..<rep.pixelsWide {
        let c = rep.colorAt(x:x,y:y)!.usingColorSpace(.deviceRGB)!
        if c.alphaComponent < 0.1 { transparent += 1 }
        if c.alphaComponent > 0.5 {
            minX = min(minX,x); minY = min(minY,y); maxX = max(maxX,x); maxY = max(maxY,y)
            if c.blueComponent-c.redComponent > 0.2 { blue += 1 }
            if min(c.redComponent, min(c.greenComponent,c.blueComponent)) > 0.85 { white += 1 }
        }
    }}
    let count = rep.pixelsWide*rep.pixelsHigh
    precondition(blue > count/5 && white > count/20 && transparent > count/50, "Must retain blue background, white glyph and transparent corners")
    precondition(abs(Double(minX+maxX)-Double(rep.pixelsWide-1)) <= 2 && abs(Double(minY+maxY)-Double(rep.pixelsHigh-1)) <= 2, "Logo must remain centered")
    print("PASS \(rep.pixelsWide)px TIFF: 18pt, blue+white+alpha and centered")
}
print("PASS source and mode explicitly disable TIS template rendering; real system menu still requires post-install verification")
