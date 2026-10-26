import Foundation
let root = CommandLine.arguments[1]
let source = try String(contentsOfFile: root + "/Resources/使用说明.template.html", encoding: .utf8)
let png = try Data(contentsOf: URL(fileURLWithPath: root + "/Resources/candidate-preview.png"))
let html = source.replacingOccurrences(of: "@@CANDIDATE_PNG@@", with: png.base64EncodedString())
try html.write(toFile: root + "/Resources/使用说明.html", atomically: true, encoding: .utf8)
