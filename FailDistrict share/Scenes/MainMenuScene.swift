import SpriteKit

class MainMenuScene: SKScene {
    private let audio = AudioManager()

    override func didMove(to view: SKView) {
        setupMenuLayout(in: view)
        audio.setupMenuMusic()
    }

    private func setupMenuLayout(in view: SKView) {
        let background = SKSpriteNode(imageNamed: "main_menu")
        background.position = .zero
        background.zPosition = -1
        background.size = self.size
        addChild(background)

        let startButton = SKSpriteNode(imageNamed: "start")
        startButton.name = "start_button"
        startButton.zPosition = 1
        startButton.setScale(0.9)
        startButton.position = CGPoint(x: size.width * 0.21, y: -size.height * 0.08)
        addChild(startButton)

        // Cap topEdge to what's actually visible on screen after aspectFill cropping.
        // On iPhone landscape the scene is cropped vertically; size.height/2 would place
        // icons off-screen above the visible area.
        let visibleHalfHeight = visibleSceneHalfHeight(in: view)
        let iconPadding: CGFloat = 55
        let rightEdge = size.width / 2      // horizontal is never cropped on wide screens

        let musicIcon = SKSpriteNode(imageNamed: "music")
        musicIcon.name = "music_toggle"
        musicIcon.position = CGPoint(x: rightEdge - iconPadding, y: visibleHalfHeight - iconPadding)
        musicIcon.setScale(0.9)
        musicIcon.alpha = audio.isMusicEnabled ? 1.0 : 0.5
        addChild(musicIcon)

        let soundIcon = SKSpriteNode(imageNamed: "sfx")
        soundIcon.name = "sound_toggle"
        soundIcon.position = CGPoint(x: musicIcon.position.x - 70, y: visibleHalfHeight - iconPadding)
        soundIcon.setScale(0.9)
        soundIcon.alpha = audio.isSFXEnabled ? 1.0 : 0.5
        addChild(soundIcon)
    }

    // Returns the visible half-height of the scene in scene coordinates.
    // With anchorPoint (0.5, 0.5), the top visible edge is +visibleHalfHeight.
    private func visibleSceneHalfHeight(in view: SKView) -> CGFloat {
        let scale = max(view.bounds.width / size.width, view.bounds.height / size.height)
        return view.bounds.height / scale / 2
    }

    private func handleTap(at location: CGPoint) {
        let touchedNode = atPoint(location)

        if touchedNode.name == "start_button" {
            let sequence = SKAction.sequence([
                SKAction.scale(to: 0.8, duration: 0.1),
                SKAction.scale(to: 0.9, duration: 0.1)
            ])
            touchedNode.run(sequence) { self.goToGameScene() }
        }

        if touchedNode.name == "music_toggle" {
            audio.isMusicEnabled.toggle()
            audio.setMusicVolume(audio.isMusicEnabled ? 0.5 : 0.0, fadeDuration: 0.3)
            touchedNode.run(SKAction.fadeAlpha(to: audio.isMusicEnabled ? 1.0 : 0.5, duration: 0.2))
        }

        if touchedNode.name == "sound_toggle" {
            audio.isSFXEnabled.toggle()
            touchedNode.run(SKAction.fadeAlpha(to: audio.isSFXEnabled ? 1.0 : 0.5, duration: 0.2))
        }
    }

    #if os(macOS)
    override func mouseDown(with event: NSEvent) {
        handleTap(at: event.location(in: self))
    }
    #endif

    #if os(iOS)
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        handleTap(at: touch.location(in: self))
    }
    #endif

    private func goToGameScene() {
        if let scene = GameScene(fileNamed: "GameScene") {
            scene.levelID = .level1
            scene.scaleMode = .aspectFill
            view?.presentScene(scene, transition: .crossFade(withDuration: 0.5))
        }
    }
}
