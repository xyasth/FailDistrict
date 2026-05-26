//
//  SwiftUIPauseMenu.swift
//  FailDistrict
//
//  Created by Hansel Meinhard on 22/05/26.
//

import SwiftUI

// Komponen cerdas untuk tombol yang bisa membesar saat di-hover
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
                // Efek animasi membesar otomatis!
                .scaleEffect(isHovered ? 1.05 : 1.0)
                .animation(.easeOut(duration: 0.15), value: isHovered)
        }
        .buttonStyle(PlainButtonStyle()) // Hilangkan desain tombol bawaan Mac
        .onHover { hovering in
            self.isHovered = hovering
        }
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
        ZStack {
            Color.black.opacity(0.6)
                .edgesIgnoringSafeArea(.all)
            
            ZStack {
                Image("frame_button")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 550)
                
                VStack(spacing: 8) {
                    HStack(spacing: 25) {
                        HoverButton(imageName: "sfx", width: 100) {
                            isSFXOn.toggle()
                            onToggleSFX(isSFXOn)
                        }
                        .opacity(isSFXOn ? 1.0 : 0.4)
                        
                        HoverButton(imageName: "music", width: 100) {
                            isMusicOn.toggle()
                            onToggleMusic(isMusicOn)
                        }
                        .opacity(isMusicOn ? 1.0 : 0.4)
                    }
                    .padding(.bottom, -22)
                    
                    HoverButton(imageName: "resume", width: 300, action: onResume)
                    HoverButton(imageName: "restart", width: 300, action: onRestart)
                        .padding(.bottom, -15)
                    HoverButton(imageName: "back_to_home", width: 200, action: onHome)
                }
            }
        }
    }
}
