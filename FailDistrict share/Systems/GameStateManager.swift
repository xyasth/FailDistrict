import SpriteKit
import SwiftUI

final class GameStateManager {
    enum State { case playing, dead, won }

    private(set) var state: State = .playing
    var isTransitioningLevel = false
    var levelID: GameScene.LevelID = .level1

    private weak var scene: SKScene?
    private let audio: AudioManager

    #if os(macOS)
    private var pauseMenuHostingView: NSHostingView<SwiftUIPauseMenu>?
    #elseif os(iOS)
    private var pauseMenuHostingController: UIHostingController<SwiftUIPauseMenu>?
    #endif

    weak var playerEntity: PlayerEntity?
    weak var playerControl: PlayerControlComponent?

    init(scene: SKScene, audio: AudioManager) {
        self.scene = scene
        self.audio = audio
    }

    // MARK: - Setup

    func setupPauseButton(camera: SKCameraNode, sceneSize: CGSize) {
        let pauseButton = SKSpriteNode(imageNamed: "pause")
        pauseButton.name = "pause_button"
        pauseButton.zPosition = 100
        let padding: CGFloat = 50
        pauseButton.position = CGPoint(x: (sceneSize.width / 2) - padding,
                                       y: (sceneSize.height / 2) - padding)
        camera.addChild(pauseButton)
    }

    func setupPauseMenu(in view: SKView) {
        let menuView = SwiftUIPauseMenu(
            isSFXOn: audio.isSFXEnabled,
            isMusicOn: audio.isMusicEnabled,
            onResume: { [weak self] in self?.togglePause() },
            onRestart: { [weak self] in self?.togglePause(); self?.restartScene() },
            onHome: { [weak self] in self?.togglePause(); self?.goToMainMenu() },
            onToggleSFX: { [weak self] isOn in self?.audio.isSFXEnabled = isOn },
            onToggleMusic: { [weak self] isOn in
                self?.audio.isMusicEnabled = isOn
                self?.audio.setMusicVolume(isOn ? 0.5 : 0.0, fadeDuration: 0.5)
            }
        )

        #if os(macOS)
        let host = NSHostingView(rootView: menuView)
        host.frame = view.bounds
        host.autoresizingMask = [.width, .height]
        host.isHidden = true
        view.addSubview(host)
        pauseMenuHostingView = host
        #elseif os(iOS)
        let host = UIHostingController(rootView: menuView)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.view.isHidden = true
        host.view.backgroundColor = .clear
        view.addSubview(host.view)
        pauseMenuHostingController = host
        #endif
    }

    func tearDown() {
        #if os(macOS)
        pauseMenuHostingView?.removeFromSuperview()
        #elseif os(iOS)
        pauseMenuHostingController?.view.removeFromSuperview()
        #endif
    }

    // MARK: - Input routing

    func handleTap(touchedNodeName: String?) {
        switch state {
        case .won:
            if touchedNodeName == "back_home_win_button" { goToMainMenu() }
        case .dead:
            restartScene()
        case .playing:
            if touchedNodeName == "pause_button" { togglePause() }
        }
    }

    // MARK: - Pause

    func togglePause() {
        guard let scene else { return }
        scene.isPaused.toggle()
        #if os(macOS)
        pauseMenuHostingView?.isHidden = !scene.isPaused
        #elseif os(iOS)
        pauseMenuHostingController?.view.isHidden = !scene.isPaused
        #endif
        if scene.isPaused {
            audio.pauseBackgroundMusic()
        } else {
            audio.resumeBackgroundMusic()
        }
    }

    // MARK: - Death / Win

    func killPlayer() {
        guard state == .playing else { return }
        state = .dead
        audio.stopBackgroundMusic()
        audio.playSFX("sfx_player_death.mp3")

        playerControl?.isMovingLeft = false
        playerControl?.isMovingRight = false
        playerControl?.currentJumpBuffer = 0
        playerControl?.currentCoyoteTime = 0
        playerControl?.isGrounded = false

        guard let playerNode = playerEntity?.spriteNode else { return }
        playerNode.physicsBody?.velocity = .zero
        playerNode.physicsBody?.collisionBitMask = PhysicsCategory.none
        playerNode.physicsBody?.contactTestBitMask = PhysicsCategory.none

        playerNode.run(SKAction.group([
            SKAction.rotate(byAngle: .pi * 0.5, duration: 0.2),
            SKAction.fadeAlpha(to: 0.4, duration: 0.2)
        ]))

        if let cameraNode = scene?.camera {
            showRestartPrompt(cameraNode: cameraNode, sceneSize: scene?.size ?? .zero)
        }
    }

    func transitionToNextLevel() {
        guard !isTransitioningLevel, state == .playing else { return }

        if let nextLevel = levelID.next, let view = scene?.view {
            guard let nextScene = makeScene(for: nextLevel) else { return }
            isTransitioningLevel = true
            playerControl?.isMovingLeft = false
            playerControl?.isMovingRight = false
            playerEntity?.spriteNode.physicsBody?.velocity = .zero
            view.presentScene(nextScene, transition: SKTransition.fade(with: .black, duration: 1.0))
        } else {
            triggerGameWin()
        }
    }

    func restartScene() {
        guard let view = scene?.view, let next = makeScene(for: levelID) else { return }
        view.presentScene(next, transition: SKTransition.fade(withDuration: 0.4))
    }

    func goToMainMenu() {
        if let mainMenu = MainMenuScene(fileNamed: "MainMenuScene") {
            mainMenu.scaleMode = scene?.scaleMode ?? .aspectFill
            scene?.view?.presentScene(mainMenu, transition: .crossFade(withDuration: 1.0))
        }
    }

    // MARK: - Private

    private func triggerGameWin() {
        guard state == .playing else { return }
        state = .won
        audio.stopBackgroundMusic()

        playerControl?.isMovingLeft = false
        playerControl?.isMovingRight = false
        playerControl?.isGrounded = false
        playerEntity?.spriteNode.physicsBody?.isDynamic = false
        playerEntity?.spriteNode.physicsBody?.velocity = .zero
        playerEntity?.spriteNode.removeAllActions()

        if let cameraNode = scene?.camera {
            showWinScreen(cameraNode: cameraNode, sceneSize: scene?.size ?? .zero)
        }
    }

    private func showRestartPrompt(cameraNode: SKCameraNode, sceneSize: CGSize) {
        let backdrop = SKSpriteNode(color: SKColor.black.withAlphaComponent(0.7), size: sceneSize)
        backdrop.name = "restartBackdrop"
        backdrop.position = .zero
        backdrop.zPosition = 998
        cameraNode.addChild(backdrop)

        let images = ["game_over_screen_1", "game_over_screen_2", "game_over_screen_3", "game_over_screen_4"]
        let promptSprite = SKSpriteNode(imageNamed: images.randomElement() ?? "game_over_screen_1")
        promptSprite.name = "restartLabel"
        promptSprite.position = CGPoint(x: 0, y: 40)
        promptSprite.zPosition = 999
        promptSprite.setScale(1.2)
        cameraNode.addChild(promptSprite)
    }

    private func showWinScreen(cameraNode: SKCameraNode, sceneSize: CGSize) {
        let backdrop = SKSpriteNode(color: SKColor.black.withAlphaComponent(0.7), size: sceneSize)
        backdrop.position = .zero
        backdrop.zPosition = 998
        cameraNode.addChild(backdrop)

        let endSprite = SKSpriteNode(imageNamed: "the_end_image")
        endSprite.position = CGPoint(x: 0, y: 70)
        endSprite.zPosition = 999
        cameraNode.addChild(endSprite)

        let winButton = SKSpriteNode(imageNamed: "back_home_image")
        winButton.name = "back_home_win_button"
        winButton.position = CGPoint(x: 0, y: -70)
        winButton.zPosition = 999
        winButton.setScale(0.8)
        cameraNode.addChild(winButton)
    }

    private func makeScene(for level: GameScene.LevelID) -> GameScene? {
        guard let next = GameScene(fileNamed: level.sceneFileName) else { return nil }
        next.scaleMode = scene?.scaleMode ?? .aspectFill
        next.levelID = level
        return next
    }
}

// MARK: - HazardDelegate

extension GameStateManager: HazardDelegate {
    func triggerHoleDeath() {
        guard state == .playing else { return }
        state = .dead
        audio.stopBackgroundMusic()

        playerControl?.isMovingLeft = false
        playerControl?.isMovingRight = false
        playerControl?.isGrounded = false

        if let cameraNode = scene?.camera {
            showRestartPrompt(cameraNode: cameraNode, sceneSize: scene?.size ?? .zero)
        }
    }
}
