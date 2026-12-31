import CoreGraphics
import DockMeoCore
import Foundation
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count >= 2 else {
    fputs("Usage: generate_app_icon <output-png-path>\n", stderr)
    exit(1)
}
let outURL = URL(fileURLWithPath: args[1])
guard let image = AppIconIllustrator.renderIcon(pixelSize: 1024),
      let dest = CGImageDestinationCreateWithURL(outURL as CFURL, UTType.png.identifier as CFString, 1, nil) else {
    fputs("Failed to render app icon\n", stderr)
    exit(1)
}
CGImageDestinationAddImage(dest, image, nil)
guard CGImageDestinationFinalize(dest) else {
    fputs("Failed to finalize app icon PNG\n", stderr)
    exit(1)
}
print("Generated icon at \(outURL.path)")
