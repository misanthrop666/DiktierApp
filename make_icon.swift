#!/usr/bin/swift
import AppKit
import CoreGraphics

// AppKit initialisieren (nötig für SF Symbols + NSGradient)
let _ = NSApplication.shared

// Iconset-Verzeichnis
let iconsetDir = "DiktierApp.iconset"
let fm = FileManager.default
try? fm.removeItem(atPath: iconsetDir)
try! fm.createDirectory(atPath: iconsetDir, withIntermediateDirectories: true)

func makeIcon(px: Int) -> NSImage {
    let s = CGFloat(px)

    return NSImage(size: NSSize(width: s, height: s), flipped: false) { rect in
        guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
        let cs = CGColorSpaceCreateDeviceRGB()

        // ── Hintergrund: Squircle-Clip ──────────────────────────────────────
        let corner = s * 0.225
        NSBezierPath(roundedRect: rect, xRadius: corner, yRadius: corner).addClip()

        // ── Verlauf: tiefes Indigo → leuchtendes Violett ────────────────────
        let bg = CGGradient(
            colorsSpace: cs,
            colors: [
                CGColor(colorSpace: cs, components: [0.18, 0.05, 0.68, 1.0])!,
                CGColor(colorSpace: cs, components: [0.52, 0.10, 0.85, 1.0])!
            ] as CFArray,
            locations: [0.0, 1.0]
        )!
        ctx.drawLinearGradient(bg,
            start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])

        // ── Subtiles Highlight oben ──────────────────────────────────────────
        let hl = CGGradient(
            colorsSpace: cs,
            colors: [
                CGColor(colorSpace: cs, components: [1, 1, 1, 0.18])!,
                CGColor(colorSpace: cs, components: [1, 1, 1, 0.00])!
            ] as CFArray,
            locations: [0.0, 1.0]
        )!
        ctx.drawLinearGradient(hl,
            start: CGPoint(x: s/2, y: s), end: CGPoint(x: s/2, y: s*0.55), options: [])

        // ── SF Symbol: waveform.and.mic ──────────────────────────────────────
        var cfg = NSImage.SymbolConfiguration(pointSize: s * 0.50, weight: .medium)
        cfg = cfg.applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
        if let sym = NSImage(systemSymbolName: "waveform.and.mic",
                              accessibilityDescription: nil)?
                        .withSymbolConfiguration(cfg) {
            let ox = (s - sym.size.width)  / 2
            let oy = (s - sym.size.height) / 2
            sym.draw(at: NSPoint(x: ox, y: oy),
                     from: .zero, operation: .sourceOver, fraction: 1.0)
        }

        return true
    }
}

func savePNG(_ img: NSImage, to path: String) {
    guard let tiff = img.tiffRepresentation,
          let rep  = NSBitmapImageRep(data: tiff),
          let png  = rep.representation(using: .png, properties: [:])
    else { print("⚠️  PNG-Export fehlgeschlagen: \(path)"); return }
    try? png.write(to: URL(fileURLWithPath: path))
}

// Alle Auflösungen für macOS-Icon
let sizes: [(String, Int)] = [
    ("icon_16x16.png",      16),
    ("icon_16x16@2x.png",   32),
    ("icon_32x32.png",      32),
    ("icon_32x32@2x.png",   64),
    ("icon_128x128.png",   128),
    ("icon_128x128@2x.png",256),
    ("icon_256x256.png",   256),
    ("icon_256x256@2x.png",512),
    ("icon_512x512.png",   512),
    ("icon_512x512@2x.png",1024)
]

for (name, px) in sizes {
    savePNG(makeIcon(px: px), to: "\(iconsetDir)/\(name)")
    print("✓ \(name)")
}

// iconset → icns
let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetDir, "-o", "DiktierApp.icns"]
try? proc.run()
proc.waitUntilExit()

if proc.terminationStatus == 0 {
    print("✅ DiktierApp.icns erstellt")
} else {
    print("⚠️  iconutil fehlgeschlagen")
}
