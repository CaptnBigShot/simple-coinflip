// Frames raw simulator screenshots for the App Store: the gradient, a headline
// and a device around each one, in the style of the designed screenshots.
// Run by `scripts/screenshots.py compose`:
//
//   swift Compose.swift SPEC.json RAW_DIR OUT_DIR
//
// SPEC lists the sizes and the pages; RAW_DIR has <device>/<shot>.png; each
// page is written to OUT_DIR under the file names its size lists.
import AppKit
import SwiftUI

struct Spec: Decodable {
    struct Size: Decodable {
        let device: String       // the raw screenshots' folder: iphone or ipad
        let canvas: [Int]        // width, height in pixels
        let files: [String]      // file names, with {n} for the page's index
        /// Overrides every page's layout for this size.
        var layout: String?
    }
    struct Page: Decodable {
        let headline: String
        let shot: String
        /// "fit" shows the whole device under the headline; "bleed" makes it
        /// bigger and lets the bottom run off the page, like the designed set.
        var layout: String?
        /// Degrees to tilt the device by.
        var tilt: Double?
        /// The sizes to make this page for; all of them if missing.
        var devices: [String]?
    }
    let sizes: [Size]
    let pages: [Page]
}

/// The designed screenshots' background, top to bottom.
let gradient = LinearGradient(stops: [
    .init(color: Color(red: 50 / 255, green: 172 / 255, blue: 200 / 255), location: 0),
    .init(color: Color(red: 55 / 255, green: 160 / 255, blue: 202 / 255), location: 0.15),
    .init(color: Color(red: 59 / 255, green: 132 / 255, blue: 191 / 255), location: 0.37),
    .init(color: Color(red: 66 / 255, green: 115 / 255, blue: 195 / 255), location: 0.6),
    .init(color: Color(red: 75 / 255, green: 98 / 255, blue: 197 / 255), location: 0.82),
    .init(color: Color(red: 81 / 255, green: 85 / 255, blue: 200 / 255), location: 1),
], startPoint: .top, endPoint: .bottom)

/// A phone or tablet around a screenshot, drawn to the screenshot's size.
struct Device: View {
    let screen: NSImage
    let isPhone: Bool
    let width: CGFloat

    var body: some View {
        let aspect = screen.size.height / screen.size.width
        let bezel = width * (isPhone ? 0.035 : 0.03)
        let screenWidth = width - bezel * 2
        let screenRadius = screenWidth * (isPhone ? 0.13 : 0.045)
        ZStack {
            RoundedRectangle(cornerRadius: screenRadius + bezel, style: .continuous)
                .fill(Color(white: 0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: screenRadius + bezel, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [Color(white: 0.42), Color(white: 0.16), Color(white: 0.32)],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing),
                                      lineWidth: bezel * 0.22)
                )
                .shadow(color: .black.opacity(0.35), radius: width * 0.05, y: width * 0.03)
            Image(nsImage: screen)
                .resizable()
                .interpolation(.high)
                .frame(width: screenWidth, height: screenWidth * aspect)
                .clipShape(RoundedRectangle(cornerRadius: screenRadius, style: .continuous))
                .overlay(alignment: .top) {
                    if isPhone {
                        // The Dynamic Island, which simulator screenshots leave out.
                        Capsule()
                            .fill(.black)
                            .frame(width: screenWidth * 0.29, height: screenWidth * 0.085)
                            .padding(.top, screenWidth * 0.028)
                    }
                }
        }
        .frame(width: width, height: screenWidth * aspect + bezel * 2)
    }
}

struct Page: View {
    let page: Spec.Page
    let layout: String?
    let screen: NSImage
    let canvas: CGSize
    let isPhone: Bool

    var body: some View {
        let bleed = layout == "bleed"
        let headlineSize = canvas.width * (isPhone ? 0.082 : 0.062)
        let top = canvas.height * 0.055
        let headlineHeight = headlineSize * 1.2 * CGFloat(page.headline.split(separator: "\n").count)
        let deviceTop = top + headlineHeight + canvas.height * (isPhone ? 0.045 : 0.04)
        let aspect = screen.size.height / screen.size.width
        // "fit" leaves a margin below the device; "bleed" is as wide as the
        // designed set's devices and runs off the bottom.
        let bezel = isPhone ? 0.035 : 0.03  // of the device's width, as in Device
        let fitWidth = (canvas.height - deviceTop - canvas.height * 0.035) / ((1 - 2 * bezel) * aspect + 2 * bezel)
        let deviceWidth = bleed ? canvas.width * (isPhone ? 0.84 : 0.86) : min(fitWidth, canvas.width * 0.9)
        ZStack(alignment: .top) {
            gradient
            Text(page.headline)
                .font(.system(size: headlineSize, weight: .medium, design: .default))
                .tracking(-headlineSize * 0.01)
                .lineSpacing(headlineSize * 0.05)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.12), radius: headlineSize * 0.15, y: headlineSize * 0.05)
                .frame(width: canvas.width * 0.9)
                .padding(.top, top)
            Device(screen: screen, isPhone: isPhone, width: deviceWidth)
                .rotationEffect(.degrees(page.tilt ?? 0))
                .padding(.top, deviceTop)
        }
        .frame(width: canvas.width, height: canvas.height, alignment: .top)
        .clipped()
    }
}

/// Writes `image` as a PNG without an alpha channel, which App Store Connect
/// rejects.
func writeOpaquePNG(_ image: CGImage, to url: URL) throws {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    guard let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else {
        throw CocoaError(.fileWriteUnknown)
    }
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
    try rep.representation(using: .png, properties: [:])!.write(to: url)
}

@MainActor
func compose() throws {
    let args = CommandLine.arguments
    guard args.count == 4 else {
        FileHandle.standardError.write("usage: swift Compose.swift SPEC.json RAW_DIR OUT_DIR\n".data(using: .utf8)!)
        exit(2)
    }
    let spec = try JSONDecoder().decode(Spec.self, from: Data(contentsOf: URL(fileURLWithPath: args[1])))
    let raw = URL(fileURLWithPath: args[2])
    let out = URL(fileURLWithPath: args[3])
    try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    for size in spec.sizes {
        let canvas = CGSize(width: size.canvas[0], height: size.canvas[1])
        let pages = spec.pages.filter { $0.devices?.contains(size.device) ?? true }
        for (index, page) in pages.enumerated() {
            let shot = raw.appendingPathComponent(size.device).appendingPathComponent("\(page.shot).png")
            guard let screen = NSImage(contentsOf: shot) else {
                print("Missing \(shot.path)")
                exit(1)
            }
            let renderer = ImageRenderer(content: Page(page: page, layout: size.layout ?? page.layout,
                                                       screen: screen, canvas: canvas,
                                                       isPhone: size.device == "iphone"))
            renderer.scale = 1
            guard let image = renderer.cgImage else {
                print("Couldn't render page \(index) for \(size.device)")
                exit(1)
            }
            for file in size.files {
                let name = file.replacingOccurrences(of: "{n}", with: String(index))
                try writeOpaquePNG(image, to: out.appendingPathComponent(name))
                print("Wrote \(name)")
            }
        }
    }
}

try MainActor.assumeIsolated { try compose() }
