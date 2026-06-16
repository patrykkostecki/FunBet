import AppKit
import CoreText

// Generuje ikonę FunBuk 1024x1024: ciemny gradient, neonowa poświata,
// szklana piłka z literami "FB".

let size = CGFloat(1024)
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(
    data: nil, width: Int(size), height: Int(size),
    bitsPerComponent: 8, bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}

// Tło — pionowy gradient granat -> fiolet
let bgGradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0.05, 0.06, 0.14), color(0.11, 0.05, 0.18)] as CFArray,
    locations: [0, 1]
)!
context.drawLinearGradient(bgGradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: 0, y: 0), options: [])

// Neonowe poświaty
func glow(at point: CGPoint, radius: CGFloat, colors: [CGColor]) {
    let gradient = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: [0, 1])!
    context.drawRadialGradient(
        gradient,
        startCenter: point, startRadius: 0,
        endCenter: point, endRadius: radius,
        options: []
    )
}
glow(at: CGPoint(x: 230, y: 820), radius: 480, colors: [color(1.0, 0.23, 0.36, 0.55), color(1.0, 0.23, 0.36, 0)])
glow(at: CGPoint(x: 820, y: 200), radius: 520, colors: [color(0.25, 0.45, 1.0, 0.40), color(0.25, 0.45, 1.0, 0)])

// Ukośna neonowa wstęga
context.saveGState()
context.translateBy(x: size / 2, y: size / 2)
context.rotate(by: -.pi / 7)
let ribbon = CGRect(x: -700, y: -90, width: 1400, height: 180)
let ribbonGradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(1.0, 0.23, 0.36, 0.85), color(1.0, 0.48, 0.22, 0.85)] as CFArray,
    locations: [0, 1]
)!
context.addPath(CGPath(roundedRect: ribbon, cornerWidth: 90, cornerHeight: 90, transform: nil))
context.clip()
context.drawLinearGradient(
    ribbonGradient,
    start: CGPoint(x: ribbon.minX, y: 0),
    end: CGPoint(x: ribbon.maxX, y: 0),
    options: []
)
context.restoreGState()

// "Szklany" krąg na środku
let circleRect = CGRect(x: size / 2 - 310, y: size / 2 - 310, width: 620, height: 620)
context.saveGState()
context.addEllipse(in: circleRect)
context.clip()
context.setFillColor(color(1, 1, 1, 0.14))
context.fill(circleRect)
let glassGradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(1, 1, 1, 0.30), color(1, 1, 1, 0.02)] as CFArray,
    locations: [0, 1]
)!
context.drawLinearGradient(
    glassGradient,
    start: CGPoint(x: circleRect.midX, y: circleRect.maxY),
    end: CGPoint(x: circleRect.midX, y: circleRect.minY),
    options: []
)
context.restoreGState()

// Obrys kręgu
context.setStrokeColor(color(1, 1, 1, 0.45))
context.setLineWidth(8)
context.strokeEllipse(in: circleRect.insetBy(dx: 4, dy: 4))

// Napis "FB"
func draw(text: String, fontSize: CGFloat, weight: NSFont.Weight, at center: CGPoint, color textColor: NSColor) {
    let font = NSFont.systemFont(ofSize: fontSize, weight: weight)
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor]
    let attributed = NSAttributedString(string: text, attributes: attributes)
    let line = CTLineCreateWithAttributedString(attributed)
    let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
    context.textPosition = CGPoint(x: center.x - bounds.width / 2, y: center.y - bounds.midY)
    CTLineDraw(line, context)
}

context.setShadow(offset: .zero, blur: 60, color: color(1.0, 0.3, 0.3, 0.8))
draw(
    text: "FB",
    fontSize: 360,
    weight: .black,
    at: CGPoint(x: size / 2, y: size / 2 + 30),
    color: .white
)
context.setShadow(offset: .zero, blur: 0, color: nil)
draw(
    text: "⚽️",
    fontSize: 130,
    weight: .regular,
    at: CGPoint(x: size / 2, y: size / 2 - 195),
    color: .white
)

// Zapis PNG
let image = context.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
let png = rep.representation(using: .png, properties: [:])!
let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "AppIcon.png"
try! png.write(to: URL(fileURLWithPath: outputPath))
print("OK: \(outputPath)")
