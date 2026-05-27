import SpriteKit
import AVFoundation

class MainMenuScene: SKScene {
    private var bgMusicPlayer: AVAudioPlayer?
    private var backgroundNode: SKSpriteNode?
    private var startButtonNode: SKSpriteNode?
    private var musicIconNode: SKSpriteNode?
    private var soundIconNode: SKSpriteNode?
    var isMusicEnabled: Bool {
        get { UserDefaults.standard.object(forKey: "isMusicEnabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "isMusicEnabled") }
    }
    
    var isSFXEnabled: Bool {
        get { UserDefaults.standard.object(forKey: "isSFXEnabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "isSFXEnabled") }
    }
    
    override func didMove(to view: SKView) {
        setupMenuLayout()
        setupBackgroundMusic()
    }
    
    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        layoutMenuNodes()
    }
    
    private func setupBackgroundMusic() {
        guard let url = Bundle.main.url(forResource: "menu", withExtension: "mp3"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        
        player.numberOfLoops = -1
        player.volume = isMusicEnabled ? 0.5 : 0.0
        player.prepareToPlay()
        player.play()
        
        self.bgMusicPlayer = player
    }
    
    private func setupMenuLayout() {
        // Background
        let background = SKSpriteNode(imageNamed: "main_menu")
        background.position = CGPoint(x: 0, y: 0)
        background.zPosition = -1
        background.size = self.size
        addChild(background)
        backgroundNode = background
        
        // Start Button
        let startButton = SKSpriteNode(imageNamed: "start")
        startButton.name = "start_button"
        startButton.zPosition = 1
        startButton.setScale(0.9)
        addChild(startButton)
        startButtonNode = startButton
        
        let musicIcon = SKSpriteNode(imageNamed: "music")
        musicIcon.name = "music_toggle"
        musicIcon.setScale(0.9)
        musicIcon.alpha = isMusicEnabled ? 1.0 : 0.5
        addChild(musicIcon)
        musicIconNode = musicIcon
        
        let soundIcon = SKSpriteNode(imageNamed: "sfx")
        soundIcon.name = "sound_toggle"
        soundIcon.setScale(0.9)
        soundIcon.alpha = isSFXEnabled ? 1.0 : 0.5
        addChild(soundIcon)
        soundIconNode = soundIcon
        
        layoutMenuNodes()
    }
    
    private func layoutMenuNodes() {
        backgroundNode?.size = size
        
        startButtonNode?.position = CGPoint(x: size.width * 0.21, y: -size.height * 0.08)
        
        let iconPadding: CGFloat = 60
        let iconGap: CGFloat = 70
        let rightEdge = size.width / 2
        let topEdge = size.height / 2
        
        musicIconNode?.position = CGPoint(x: rightEdge - iconPadding, y: topEdge - iconPadding)
        
        if let musicIconNode {
            soundIconNode?.position = CGPoint(x: musicIconNode.position.x - iconGap, y: musicIconNode.position.y)
        }
    }
    
    // SENSOR KLIK MAC
    override func mouseDown(with event: NSEvent) {
        let location = event.location(in: self)
        let touchedNode = atPoint(location)
        
        if touchedNode.name == "start_button" {
            let scaleDown = SKAction.scale(to: 0.8, duration: 0.1)
            let scaleUp = SKAction.scale(to: 0.9, duration: 0.1)
            let sequence = SKAction.sequence([scaleDown, scaleUp])
            
            touchedNode.run(sequence) {
                self.goToGameScene()
            }
        }
        
        if touchedNode.name == "music_toggle" {
            isMusicEnabled.toggle()
            bgMusicPlayer?.setVolume(isMusicEnabled ? 0.5 : 0.0, fadeDuration: 0.3)
            
            touchedNode.run(SKAction.fadeAlpha(to: isMusicEnabled ? 1.0 : 0.5, duration: 0.2))
        }
        
        if touchedNode.name == "sound_toggle" {
            isSFXEnabled.toggle()
            
            touchedNode.run(SKAction.fadeAlpha(to: isSFXEnabled ? 1.0 : 0.5, duration: 0.2))
        }
    }
    
    private func goToGameScene() {
        if let scene = GameScene(fileNamed: "GameScene") {
            scene.levelID = .level1
            scene.scaleMode = self.scaleMode
            let transition = SKTransition.crossFade(withDuration: 0.5)
            view?.presentScene(scene, transition: transition)
        }
    }
}
