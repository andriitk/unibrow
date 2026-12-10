import SwiftUI

/// A web address under the message, in the brow's amber and underlined. A click opens it in the default browser.
struct DialogLink: View {
    let link: UnibrowDialog.Link

    var body: some View {
        Link(destination: link.url) {
            Text(link.title)
                .font(.callout)
                .underline()
                .foregroundStyle(DialogTheme.amber.color)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .help(link.url.absoluteString)
    }
}
