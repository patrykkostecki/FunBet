import AppKit
import CoreText

// Generuje grafiki do aplikacji FunBuk (własne, rysowane — bez cudzych zasobów).
// Uruchamiać:  swift tools/make_graphics.swift <katalog wyjściowy>

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

func col(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}
let accent = col(0.95, 0.17, 0.32)
let accent2 = col(0.99, 0.42, 0.28)

func newCtx(_ w: Int, _ h: Int) -> CGContext {
    CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
              space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
}

func save(_ ctx: CGContext, _ name: String) {
    let img = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: img)
    let png = rep.representation(using: .png, properties: [:])!
    let url = URL(fileURLWithPath: outDir).appendingPathComponent(name)
    try! png.write(to: url)
    print("OK:", name)
}

func radial(_ ctx: CGContext, _ p: CGPoint, _ r: CGFloat, _ colors: [CGColor]) {
    let g = CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: r, options: [])
}

// MARK: - HERO (stadion + boisko w perspektywie)

func makeHero() {
    let W = 1200, H = 820
    let ctx = newCtx(W, H)
    let w = CGFloat(W), h = CGFloat(H)

    // tło — pionowy gradient
    let bg = CGGradient(colorsSpace: cs, colors: [
        col(0.10, 0.11, 0.16), col(0.05, 0.055, 0.085)
    ] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: 0), options: [])

    // smugi reflektorów z góry
    ctx.saveGState()
    for (x, c) in [(w * 0.22, accent), (w * 0.80, col(0.25, 0.5, 1.0))] {
        let beam = CGMutablePath()
        beam.move(to: CGPoint(x: x, y: h))
        beam.addLine(to: CGPoint(x: x - 120, y: h * 0.30))
        beam.addLine(to: CGPoint(x: x + 120, y: h * 0.30))
        beam.closeSubpath()
        ctx.addPath(beam); ctx.clip()
        radial(ctx, CGPoint(x: x, y: h), h * 0.75, [
            CGColor(srgbRed: c.components![0], green: c.components![1], blue: c.components![2], alpha: 0.22),
            CGColor(srgbRed: c.components![0], green: c.components![1], blue: c.components![2], alpha: 0)
        ])
        ctx.resetClip()
    }
    ctx.restoreGState()

    // poświaty
    radial(ctx, CGPoint(x: w * 0.18, y: h * 0.82), 520, [col(0.95, 0.17, 0.32, 0.30), col(0.95, 0.17, 0.32, 0)])
    radial(ctx, CGPoint(x: w * 0.85, y: h * 0.20), 520, [col(0.2, 0.45, 1.0, 0.22), col(0.2, 0.45, 1.0, 0)])

    // boisko w perspektywie (trapez od dołu)
    let pitchTopY = h * 0.42
    let topL = CGPoint(x: w * 0.30, y: pitchTopY)
    let topR = CGPoint(x: w * 0.70, y: pitchTopY)
    let botL = CGPoint(x: -w * 0.15, y: h)
    let botR = CGPoint(x: w * 1.15, y: h)

    ctx.saveGState()
    let pitch = CGMutablePath()
    pitch.move(to: topL); pitch.addLine(to: topR)
    pitch.addLine(to: botR); pitch.addLine(to: botL); pitch.closeSubpath()
    ctx.addPath(pitch); ctx.clip()

    // delikatny zielony połysk murawy
    radial(ctx, CGPoint(x: w * 0.5, y: h), w * 0.7, [col(0.18, 0.55, 0.32, 0.28), col(0.1, 0.2, 0.16, 0)])

    func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }
    ctx.setStrokeColor(col(1, 1, 1, 0.16))
    ctx.setLineWidth(2.5)
    // linie poprzeczne (gęstsze u góry — perspektywa)
    for i in 0...6 {
        let t = pow(CGFloat(i) / 6, 1.7)
        let l = lerp(topL, botL, t)
        let r = lerp(topR, botR, t)
        ctx.move(to: l); ctx.addLine(to: r); ctx.strokePath()
    }
    // linie boczne
    ctx.move(to: topL); ctx.addLine(to: botL); ctx.strokePath()
    ctx.move(to: topR); ctx.addLine(to: botR); ctx.strokePath()
    // linia środkowa pionowa
    ctx.move(to: lerp(topL, topR, 0.5)); ctx.addLine(to: lerp(botL, botR, 0.5)); ctx.strokePath()
    // koło środkowe (spłaszczona elipsa)
    let cMid = lerp(lerp(topL, botL, 0.5), lerp(topR, botR, 0.5), 0.5)
    ctx.setLineWidth(3)
    ctx.strokeEllipse(in: CGRect(x: cMid.x - 95, y: pitchTopY + (h - pitchTopY) * 0.32 - 26, width: 190, height: 52))
    ctx.restoreGState()

    // piłka — biały okrąg z prostymi szwami
    let ball = CGPoint(x: w * 0.5, y: h * 0.40)
    let R: CGFloat = 78
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 50, color: col(1, 1, 1, 0.45))
    ctx.setFillColor(col(0.97, 0.98, 1.0))
    ctx.fillEllipse(in: CGRect(x: ball.x - R, y: ball.y - R, width: 2 * R, height: 2 * R))
    ctx.restoreGState()
    // szwy
    ctx.setStrokeColor(col(0.10, 0.11, 0.16, 0.9))
    ctx.setLineWidth(5)
    let pent = CGMutablePath()
    let inner = R * 0.42
    for i in 0..<5 {
        let a = -CGFloat.pi / 2 + CGFloat(i) * 2 * .pi / 5
        let p = CGPoint(x: ball.x + cos(a) * inner, y: ball.y + sin(a) * inner)
        if i == 0 { pent.move(to: p) } else { pent.addLine(to: p) }
    }
    pent.closeSubpath()
    ctx.addPath(pent); ctx.strokePath()
    for i in 0..<5 {
        let a = -CGFloat.pi / 2 + CGFloat(i) * 2 * .pi / 5
        let p1 = CGPoint(x: ball.x + cos(a) * inner, y: ball.y + sin(a) * inner)
        let p2 = CGPoint(x: ball.x + cos(a) * R, y: ball.y + sin(a) * R)
        ctx.move(to: p1); ctx.addLine(to: p2); ctx.strokePath()
    }

    save(ctx, "hero.png")
}

// MARK: - Pasek pustego stanu / tła sekcji (subtelny wzór szewronów)

func makeTexture() {
    let W = 600, H = 600
    let ctx = newCtx(W, H)
    ctx.clear(CGRect(x: 0, y: 0, width: W, height: H))
    ctx.setStrokeColor(col(1, 1, 1, 0.035))
    ctx.setLineWidth(2)
    var x: CGFloat = -600
    while x < 600 {
        ctx.move(to: CGPoint(x: x, y: 0))
        ctx.addLine(to: CGPoint(x: x + 600, y: 600))
        ctx.strokePath()
        x += 38
    }
    save(ctx, "texture.png")
}

// MARK: - Emblematy sportów (kolorowe kafelki z ikoną-kształtem)

func makeSportEmblem(_ name: String, base: CGColor, draw: (CGContext, CGRect) -> Void) {
    let S = 240
    let ctx = newCtx(S, S)
    let r = CGRect(x: 0, y: 0, width: S, height: S)
    // tło kafelka — gradient
    ctx.saveGState()
    let path = CGPath(roundedRect: r.insetBy(dx: 8, dy: 8), cornerWidth: 52, cornerHeight: 52, transform: nil)
    ctx.addPath(path); ctx.clip()
    let c = base.components!
    let g = CGGradient(colorsSpace: cs, colors: [
        CGColor(srgbRed: c[0], green: c[1], blue: c[2], alpha: 1),
        CGColor(srgbRed: c[0] * 0.55, green: c[1] * 0.55, blue: c[2] * 0.55, alpha: 1)
    ] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: CGFloat(S)), end: CGPoint(x: CGFloat(S), y: 0), options: [])
    // połysk
    radial(ctx, CGPoint(x: CGFloat(S) * 0.3, y: CGFloat(S) * 0.78), CGFloat(S) * 0.6, [col(1,1,1,0.18), col(1,1,1,0)])
    ctx.restoreGState()
    draw(ctx, r)
    save(ctx, name)
}

// MARK: - Banner pustego stanu (boisko z reflektorem)

func makeEmptyArt() {
    let W = 600, H = 360
    let ctx = newCtx(W, H)
    ctx.clear(CGRect(x: 0, y: 0, width: W, height: H))
    let w = CGFloat(W), h = CGFloat(H)
    // poświata
    radial(ctx, CGPoint(x: w * 0.5, y: h * 0.45), w * 0.5, [col(0.95, 0.17, 0.32, 0.18), col(0.95, 0.17, 0.32, 0)])
    // łuk boiska
    ctx.setStrokeColor(col(1, 1, 1, 0.10))
    ctx.setLineWidth(3)
    ctx.addArc(center: CGPoint(x: w * 0.5, y: -h * 0.2), radius: h * 0.7, startAngle: .pi * 0.18, endAngle: .pi * 0.82, clockwise: false)
    ctx.strokePath()
    save(ctx, "emptyart.png")
}

makeHero()
makeTexture()
makeEmptyArt()
