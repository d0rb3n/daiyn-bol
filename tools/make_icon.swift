// Draws the app icon: a seismogram line that becomes the Zailiysky Alatau
// mountains above Almaty. Run: swift tools/make_icon.swift <output-folder>
// Produces icon-light.png, icon-dark.png, icon-tinted.png (1024×1024).
import AppKit

let size: CGFloat = 1024
let line: [CGPoint] = [
    (0, 650), (120, 650), (150, 630), (175, 668), (205, 610), (240, 700), (290, 520),
    (330, 590), (400, 395), (440, 470), (512, 235), (565, 440), (605, 370), (655, 505),
    (700, 450), (748, 600), (780, 560), (815, 690), (845, 625), (880, 655), (1024, 650),
].map { CGPoint(x: $0.0, y: $0.1) }

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: a)
}

func draw(background: CGColor, mountains: CGColor, stroke: CGColor, to url: URL) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8,
                        bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    // Flip to top-left origin, like the point list above.
    ctx.translateBy(x: 0, y: size)
    ctx.scaleBy(x: 1, y: -1)

    ctx.setFillColor(background)
    ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

    let path = CGMutablePath()
    path.addLines(between: line)

    // Mountain mass under the line.
    let mass = path.mutableCopy()!
    mass.addLine(to: CGPoint(x: size, y: size))
    mass.addLine(to: CGPoint(x: 0, y: size))
    mass.closeSubpath()
    ctx.addPath(mass)
    ctx.setFillColor(mountains)
    ctx.fillPath()

    ctx.addPath(path)
    ctx.setStrokeColor(stroke)
    ctx.setLineWidth(46)
    ctx.setLineJoin(.round)
    ctx.setLineCap(.round)
    ctx.strokePath()

    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
}

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
// Default: the app's dark red with a light line.
draw(background: rgb(0xA3201B), mountains: rgb(0x7E120F), stroke: rgb(0xF6F2EC),
     to: out.appendingPathComponent("icon-light.png"))
// Dark home screen: near-black with the app's dark-mode red.
draw(background: rgb(0x151311), mountains: rgb(0x2A1714), stroke: rgb(0xFF7A6B),
     to: out.appendingPathComponent("icon-dark.png"))
// Tinted: greyscale, iOS colours it with the user's tint.
draw(background: rgb(0x000000), mountains: rgb(0x2E2E2E), stroke: rgb(0xFFFFFF),
     to: out.appendingPathComponent("icon-tinted.png"))
print("done")
