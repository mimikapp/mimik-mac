#!/usr/bin/env swift
//
//  Draws the installer DMG background (arrow + labels). Re-run when art changes:
//  swift scripts/dmg/generate-background.swift
//

import AppKit

let width: CGFloat = 660
let height: CGFloat = 400
let size = NSSize(width: width, height: height)

let image = NSImage(size: size)
image.lockFocus()

// Light canvas
NSColor(calibratedWhite: 0.97, alpha: 1).setFill()
NSBezierPath(rect: NSRect(x: 0, y: 0, width: width, height: height)).fill()

// Subtle border
NSColor(calibratedWhite: 0.88, alpha: 1).setStroke()
let border = NSBezierPath(roundedRect: NSRect(x: 8, y: 8, width: width - 16, height: height - 16), xRadius: 16, yRadius: 16)
border.lineWidth = 1
border.stroke()

// Curved arrow from app slot to Applications
let arrow = NSBezierPath()
arrow.move(to: NSPoint(x: 250, y: 210))
arrow.curve(
  to: NSPoint(x: 410, y: 210),
  controlPoint1: NSPoint(x: 300, y: 280),
  controlPoint2: NSPoint(x: 360, y: 140)
)
NSColor(calibratedWhite: 0.55, alpha: 1).setStroke()
arrow.lineWidth = 3
arrow.lineCapStyle = .round
arrow.stroke()

// Arrowhead
let tip = NSBezierPath()
tip.move(to: NSPoint(x: 400, y: 225))
tip.line(to: NSPoint(x: 418, y: 210))
tip.line(to: NSPoint(x: 400, y: 195))
tip.lineWidth = 3
tip.lineCapStyle = .round
tip.lineJoinStyle = .round
tip.stroke()

let labelAttrs: [NSAttributedString.Key: Any] = [
  .font: NSFont.systemFont(ofSize: 13, weight: .medium),
  .foregroundColor: NSColor(calibratedWhite: 0.35, alpha: 1),
]
let drag = "Drag Replcat here" as NSString
let dragSize = drag.size(withAttributes: labelAttrs)
drag.draw(
  at: NSPoint(x: 410 - dragSize.width / 2, y: 130),
  withAttributes: labelAttrs
)

image.unlockFocus()

guard
  let tiff = image.tiffRepresentation,
  let rep = NSBitmapImageRep(data: tiff),
  let png = rep.representation(using: .png, properties: [:])
else {
  fputs("Failed to encode background PNG\n", stderr)
  exit(1)
}

let outURL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("background.png")
try png.write(to: outURL)
print("Wrote \(outURL.path)")