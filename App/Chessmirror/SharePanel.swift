import ChessmirrorKit
import SwiftUI

/// How far the one job has got. Observable because the view is SwiftUI and the work is not.
@Observable final class Arrival {
    enum State {
        case reading
        case kept
        case failed
    }

    var state: State = .reading
}

/// The sheet's one screen. The share extension shows it; it is a file of the app's, as Palette is,
/// because the screen tests draw what the app is built from and cannot reach into an extension.
struct SharePanel: View {
    let arrival: Arrival
    let open: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)
            switch arrival.state {
            case .reading:
                ProgressView()
                Text(localized("share.reading")).eyebrow()
            case .kept:
                Text(localized("share.kept.title"))
                    .font(.headline)
                    .foregroundStyle(Palette.ink)
                Text(localized("share.kept.message"))
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
                Button(action: open) {
                    Text(localized("share.open"))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Palette.parchment)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .background(Palette.ink, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
            case .failed:
                Text(BoardIntake.Intake.unreadableAlert.title)
                    .font(.headline)
                    .foregroundStyle(Palette.alarm)
                Text(BoardIntake.Intake.unreadableAlert.message)
                    .font(.footnote)
                    .foregroundStyle(Palette.inkSoft)
                    .multilineTextAlignment(.center)
            }
            Spacer(minLength: 0)
            Button(action: close) {
                Text(localized("done"))
                    .font(.subheadline)
                    .foregroundStyle(Palette.inkSoft)
            }
            .buttonStyle(.plain)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.parchment)
    }
}
