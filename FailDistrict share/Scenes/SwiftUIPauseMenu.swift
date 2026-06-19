import SwiftUI

struct HoverButton: View {
    let imageName: String
    let width: CGFloat
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(imageName)
                .resizable()
                .scaledToFit()
                .frame(width: width)
                .scaleEffect(isHovered ? 1.05 : 1.0)
                .animation(.easeOut(duration: 0.15), value: isHovered)
        }
        .buttonStyle(PlainButtonStyle())
        #if os(macOS)
        .onHover { hovering in
            self.isHovered = hovering
        }
        #endif
    }
}

struct SwiftUIPauseMenu: View {
    @State var isSFXOn: Bool
    @State var isMusicOn: Bool

    var onResume: () -> Void
    var onRestart: () -> Void
    var onHome: () -> Void

    var onToggleSFX: (Bool) -> Void
    var onToggleMusic: (Bool) -> Void

    var body: some View {
        GeometryReader { geo in
            // Scale all dimensions down proportionally when the screen is shorter than
            // the original design height (600pt). On macOS or iPad this stays at 1.0.
            let scale = min(1.0, geo.size.height / 600)

            ZStack {
                Color.black.opacity(0.6)
                    .edgesIgnoringSafeArea(.all)

                ZStack {
                    Image("frame_button")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 550 * scale)

                    VStack(spacing: 8 * scale) {
                        HStack(spacing: 25 * scale) {
                            HoverButton(imageName: "sfx", width: 100 * scale) {
                                isSFXOn.toggle()
                                onToggleSFX(isSFXOn)
                            }
                            .opacity(isSFXOn ? 1.0 : 0.4)

                            HoverButton(imageName: "music", width: 100 * scale) {
                                isMusicOn.toggle()
                                onToggleMusic(isMusicOn)
                            }
                            .opacity(isMusicOn ? 1.0 : 0.4)
                        }
                        .padding(.bottom, -22 * scale)

                        HoverButton(imageName: "resume", width: 300 * scale, action: onResume)
                        HoverButton(imageName: "restart", width: 300 * scale, action: onRestart)
                            .padding(.bottom, -15 * scale)
                        HoverButton(imageName: "back_to_home", width: 200 * scale, action: onHome)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
