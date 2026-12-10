import SwiftUI

/// A picture under the message, centred in a square of its side. `pixelExact` draws without interpolation, so a code
/// to scan keeps its hard black and white edges at any size.
struct DialogPicture: View {
    let picture: UnibrowDialog.Picture

    var body: some View {
        Image(decorative: picture.image, scale: 1)
            .resizable()
            .interpolation(picture.scaling == .pixelExact ? .none : .high)
            .antialiased(picture.scaling != .pixelExact)
            .aspectRatio(contentMode: .fit)
            .frame(width: picture.side, height: picture.side)
            .frame(maxWidth: .infinity)
            .accessibilityElement()
            .accessibilityLabel(picture.label)
            .accessibilityAddTraits(.isImage)
    }
}
