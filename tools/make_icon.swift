import AppKit

func render(size: Int) -> Data {
    let s = CGFloat(size)
    let img = NSImage(size: NSSize(width: s, height: s))
    img.lockFocus()
    let ctx = NSGraphicsContext.current!.cgContext
    // macOS icon grid: artwork ~ 80% of canvas
    let inset = s * 0.1
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let path = NSBezierPath(roundedRect: rect, xRadius: rect.width * 0.225, yRadius: rect.width * 0.225)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.012), blur: s * 0.03, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    NSColor.black.setFill(); path.fill()
    ctx.restoreGState()

    path.addClip()
    let grad = NSGradient(colors: [NSColor(red: 0.16, green: 0.17, blue: 0.22, alpha: 1),
                                   NSColor(red: 0.05, green: 0.06, blue: 0.09, alpha: 1)])!
    grad.draw(in: rect, angle: -90)

    // bars
    let colors: [NSColor] = [.systemBlue, .systemGreen, .systemPurple, .systemOrange]
    let heights: [CGFloat] = [0.38, 0.62, 0.48, 0.78]
    let barW = rect.width * 0.14, gap = rect.width * 0.065
    let totalW = barW * 4 + gap * 3
    var x = rect.midX - totalW / 2
    let base = rect.minY + rect.height * 0.2
    for i in 0..<4 {
        let h = rect.height * 0.6 * heights[i]
        let r = CGRect(x: x, y: base, width: barW, height: h)
        let bp = NSBezierPath(roundedRect: r, xRadius: barW / 2, yRadius: barW / 2)
        NSGradient(colors: [colors[i].highlight(withLevel: 0.25)!, colors[i]])!.draw(in: bp, angle: -90)
        x += barW + gap
    }
    // top highlight
    NSGradient(colors: [NSColor.white.withAlphaColor(0.14), .clear])!.draw(in: CGRect(x: rect.minX, y: rect.midY, width: rect.width, height: rect.height / 2), angle: -90)
    img.unlockFocus()
    let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
    return rep.representation(using: .png, properties: [:])!
}
extension NSColor { func withAlphaColor(_ a: CGFloat) -> NSColor { withAlphaComponent(a) } }

let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
let names: [(String, Int)] = [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)]
for (name, px) in names {
    try! render(size: px).write(to: URL(fileURLWithPath: "\(out)/icon_\(name).png"))
}
