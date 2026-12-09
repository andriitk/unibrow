import UnibrowNotchUI

#if !UNIBROW_ART
/// The drawings the app's notch shows. The source in this repository draws
/// Unibrow's own mark everywhere. The released app shows the Geezers instead,
/// Unibrow's own characters, which are kept in a private repository.
/// `scripts/fetch-art.sh` puts them in `Art/Private`, and
/// `scripts/build-app.sh` then builds with `UNIBROW_ART`, which switches this
/// definition for theirs. A plain `swift build` never
/// uses them.
enum AppArtwork {
    @MainActor static let notch: NotchArtwork = .unibrowMark
}
#endif
