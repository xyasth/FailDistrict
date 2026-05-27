import SpriteKit
import GameplayKit
import SwiftUI
import AVFoundation

class GameScene: SKScene, SKPhysicsContactDelegate {
    enum LevelID {
        case level1
        case level2
        case level3
        
        var sceneFileName: String {
            switch self {
            case .level1: return "GameScene"
            case .level2: return "GameScene2"
            case .level3: return "GameScene3"
            }
        }
        
        var next: LevelID? {
            switch self {
            case .level1: return .level2
            case .level2: return .level3
            case .level3: return nil
            }
        }
    }
    
    enum GameState {
        case playing
        case dead
        case won
    }
    
    var playerEntity: PlayerEntity!
    var playerControl: PlayerControlComponent?
    var groundEntities: [GroundEntity] = []
    var holeEntities: [HoleEntity] = []
    var hydrantEntities: [FireHydrantEntity] = []
    var cameraNode: SKCameraNode!
    var cameraController: CameraController!
    private var pauseButtonNode: SKSpriteNode?
    
    // Referensi untuk mendapatkan ukuran batas kamera
    var mapSize: CGSize = CGSize(width: 1280, height: 800)
    
    lazy var controlSystem: GKComponentSystem<PlayerControlComponent> = {
        return GKComponentSystem(componentClass: PlayerControlComponent.self)
    }()
    
    var lastUpdateTime: TimeInterval = 0
    
    // ECS obstacles (multi instance)
    private var treeObstacleEntities: [TreeObstacleEntity] = []
    private var fruitDropEntities: [FruitDropEntity] = []
    private var monitorDropEntities: [MonitorDropEntity] = []
    
    private var streetLampComponents: [StreetLampComponent] = []
    
    // State game sederhana
    private var gameState: GameState = .playing
    private var isTransitioningLevel = false
    var levelID: LevelID = .level1
    
    private var bgMusicNode: SKAudioNode?
    private var bgMusicPlayer: AVAudioPlayer?
    private var sfxPlayers: [String: AVAudioPlayer] = [:]
    var isMusicEnabled: Bool {
        get { UserDefaults.standard.object(forKey: "isMusicEnabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "isMusicEnabled") }
    }
    
    var isSFXEnabled: Bool {
        get { UserDefaults.standard.object(forKey: "isSFXEnabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "isSFXEnabled") }
    }
    
    // Variabel untuk menampung layar SwiftUI
    private var pauseMenuHostingView: NSHostingView<SwiftUIPauseMenu>?
    
    override func didMove(to view: SKView) {
        physicsWorld.contactDelegate = self
        physicsWorld.gravity = CGVector(dx: 0, dy: -15.0)
        backgroundColor = NSColor(calibratedRed: 0.71, green: 0.89, blue: 0.88, alpha: 1.0)
        
        preloadSFX()
        parseLevelFromSKS()
        setupPlayer()
        setupTreeObstacleEntities()
        setupFruitDropEntities()
        setupMonitorDropEntities()
        setupCamera()
        setupPauseButton()
        setupSwiftUIPauseMenu()
        setupHoles()
        setupLevelExit()
        setupHydrants()
        setupBackgroundMusic()
        setupStreetLamps()
        hideTriggerNodes()
    }
    
    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        rebuildCameraController()
        layoutPauseButton()
    }
    
    private func hideTriggerNodes() {
        for node in children {
            guard let name = node.name else { continue }
            if name.lowercased().contains("trigger") {
                node.alpha = 0
            }
        }
    }
    
    private func parseLevelFromSKS() {
        if let bgNode = self.childNode(withName: "//mapBackground") as? SKSpriteNode {
            self.mapSize = bgNode.size
        }
        
        for node in self.children {
            if node.name == "ground_placeholder", let spriteNode = node as? SKSpriteNode {
                let size = spriteNode.size
                let position = spriteNode.position
                
                let formalGround = GroundEntity(size: size, position: position)
                formalGround.spriteNode.zPosition = spriteNode.zPosition
                
                groundEntities.append(formalGround)
                addChild(formalGround.spriteNode)
                
                spriteNode.removeFromParent()
            }
        }
    }
    
    private func preloadSFX() {
        let names = ["sfx_jump", "sfx_land", "sfx_fall", "sfx_manhole",
                     "sfx_hydrant", "sfx_monitor_crash", "sfx_player_death"]
        for name in names {
            guard let url = Bundle.main.url(forResource: name, withExtension: "mp3"),
                  let player = try? AVAudioPlayer(contentsOf: url) else { continue }
            player.prepareToPlay()
            sfxPlayers[name] = player
        }
    }
    
    func playSFX(_ name: String) {
        guard isSFXEnabled else { return }
        let key = name.hasSuffix(".mp3") ? String(name.dropLast(4)) : name
        guard let player = sfxPlayers[key] else { return }
        if player.isPlaying { player.currentTime = 0 }
        player.play()
    }
    
    private func stopBackgroundMusic() {
        bgMusicPlayer?.stop()
    }
    
    private func setupBackgroundMusic() {
        guard let url = Bundle.main.url(forResource: "background", withExtension: "mp3"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return }
        
        player.numberOfLoops = -1 // Looping terus-menerus
        
        // Atur volume awal sesuai memori UserDefaults
        player.volume = isMusicEnabled ? 0.5 : 0.0
        
        player.prepareToPlay()
        player.play() // Biarkan selalu play di background, kita hanya memanipulasi volumenya
        
        self.bgMusicPlayer = player
    }
    
    private func setupPlayer() {
        var startPosition = CGPoint(x: 100, y: 150)
        
        if let spawnNode = self.childNode(withName: "//player_spawn") {
            startPosition = spawnNode.position
            spawnNode.removeFromParent()
        }
        
        playerEntity = PlayerEntity(position: startPosition)
        addChild(playerEntity.spriteNode)
        controlSystem.addComponent(foundIn: playerEntity)
        playerControl = playerEntity.component(ofType: PlayerControlComponent.self)
    }
    
    private func setupTreeObstacleEntities() {
        treeObstacleEntities.removeAll()
        
        // Multi naming: tree_1 + tree_1_trigger, tree_2 + tree_2_trigger, ...
        let indexedTrees = children.compactMap { node -> SKSpriteNode? in
            guard let sprite = node as? SKSpriteNode, let name = sprite.name else { return nil }
            guard name.hasPrefix("tree_"), !name.hasSuffix("_trigger") else { return nil }
            return sprite
        }
        
        for treeNode in indexedTrees {
            let triggerName = "\(treeNode.name ?? "")_trigger"
            let triggerNode = childNode(withName: "//\(triggerName)") as? SKSpriteNode
            let entity = TreeObstacleEntity(scene: self, treeNode: treeNode, triggerNode: triggerNode)
            treeObstacleEntities.append(entity)
        }
        
        // Legacy fallback: single tree + treeTrigger
        if treeObstacleEntities.isEmpty,
           let treeNode = childNode(withName: "//tree") as? SKSpriteNode {
            let triggerNode = childNode(withName: "//treeTrigger") as? SKSpriteNode
            let entity = TreeObstacleEntity(scene: self, treeNode: treeNode, triggerNode: triggerNode)
            treeObstacleEntities.append(entity)
        }
    }
    
    private func setupFruitDropEntities() {
        fruitDropEntities.removeAll()
        
        // Multi naming: fruit_1 + fruit_1_trigger, fruit_2 + fruit_2_trigger, ...
        let indexedFruits = children.compactMap { node -> SKSpriteNode? in
            guard let sprite = node as? SKSpriteNode, let name = sprite.name else { return nil }
            guard name.hasPrefix("fruit_"), !name.hasSuffix("_trigger") else { return nil }
            return sprite
        }
        
        for fruitNode in indexedFruits {
            let triggerName = "\(fruitNode.name ?? "")_trigger"
            let triggerNode = childNode(withName: "//\(triggerName)") as? SKSpriteNode
            let entity = FruitDropEntity(fruitNode: fruitNode, triggerNode: triggerNode)
            fruitDropEntities.append(entity)
        }
        
        // Legacy fallback: single fruit + fruitTrigger
        if fruitDropEntities.isEmpty,
           let fruitNode = childNode(withName: "//fruit") as? SKSpriteNode {
            let triggerNode = childNode(withName: "//fruitTrigger") as? SKSpriteNode
            let entity = FruitDropEntity(fruitNode: fruitNode, triggerNode: triggerNode)
            fruitDropEntities.append(entity)
        }
    }
    
    private func setupMonitorDropEntities() {
        monitorDropEntities.removeAll()
        
        // Multi naming: building_1_monitorTrigger + building_1_monitorSpawn, ...
        let monitorTriggerNodes = children.compactMap { node -> SKSpriteNode? in
            guard let sprite = node as? SKSpriteNode, let name = sprite.name else { return nil }
            guard name.hasSuffix("_monitorTrigger") else { return nil }
            return sprite
        }
        
        for triggerNode in monitorTriggerNodes {
            let baseName = triggerNode.name?.replacingOccurrences(of: "_monitorTrigger", with: "") ?? ""
            let spawnNode = childNode(withName: "//\(baseName)_monitorSpawn")
            let entity = MonitorDropEntity(scene: self, triggerNode: triggerNode, spawnPointNode: spawnNode)
            monitorDropEntities.append(entity)
        }
        
        // Legacy fallback: single monitorTrigger + monitorSpawnPoint
        if monitorDropEntities.isEmpty,
           let triggerNode = childNode(withName: "//monitorTrigger") as? SKSpriteNode {
            let spawnNode = childNode(withName: "//monitorSpawnPoint")
            let entity = MonitorDropEntity(scene: self, triggerNode: triggerNode, spawnPointNode: spawnNode)
            monitorDropEntities.append(entity)
        }
    }
    
    private func setupCamera() {
        cameraNode = SKCameraNode()
        cameraNode.setScale(1.0)
        
        addChild(cameraNode)
        self.camera = cameraNode
        
        cameraController = CameraController(
            cameraNode: cameraNode,
            targetNode: playerEntity.spriteNode,
            viewSize: self.size,
            mapSize: self.mapSize
        )
        
        cameraNode.position.x = playerEntity.spriteNode.position.x
        cameraNode.position.y = playerEntity.spriteNode.position.y
        cameraController.update()
    }
    
    private func rebuildCameraController() {
        guard let cameraNode else { return }
        cameraController = CameraController(
            cameraNode: cameraNode,
            targetNode: playerEntity.spriteNode,
            viewSize: self.size,
            mapSize: self.mapSize
        )
    }
    
    private func setupHoles() {
        holeEntities.removeAll()
        
        for node in children {
            guard let sprite = node as? SKSpriteNode, let name = sprite.name else { continue }
            
            if name == "manhole" || name == "movehole" || name == "chasehole" {
                let entity = HoleEntity(node: sprite, scene: self, type: name)
                holeEntities.append(entity)
            }
        }
    }
    
    private func setupLevelExit() {
        guard let exitNode = childNode(withName: "//level_exit") else { return }
        
        if exitNode.physicsBody == nil {
            if let exitSprite = exitNode as? SKSpriteNode {
                exitSprite.physicsBody = SKPhysicsBody(rectangleOf: exitSprite.size)
            } else {
                let bodySize = CGSize(width: max(exitNode.frame.width, 32), height: max(exitNode.frame.height, 120))
                exitNode.physicsBody = SKPhysicsBody(rectangleOf: bodySize)
            }
        }
        
        exitNode.physicsBody?.isDynamic = false
        exitNode.physicsBody?.affectedByGravity = false
        exitNode.physicsBody?.allowsRotation = false
        exitNode.physicsBody?.categoryBitMask = PhysicsCategory.levelExit
        exitNode.physicsBody?.collisionBitMask = PhysicsCategory.none
        exitNode.physicsBody?.contactTestBitMask = PhysicsCategory.player
    }
    
    private func setupHydrants() {
        hydrantEntities.removeAll()
        
        let indexedHydrants = children.compactMap { node -> SKSpriteNode? in
            guard let sprite = node as? SKSpriteNode, let name = sprite.name else { return nil }
            
            let isHydrant = name.hasPrefix("hydrant_") || name.hasPrefix("sidehydrant")
            guard isHydrant, !name.hasSuffix("_trigger") else { return nil }
            return sprite
        }
        
        for hydrantNode in indexedHydrants {
            let triggerName = "\(hydrantNode.name ?? "")_trigger"
            let triggerNode = childNode(withName: "//\(triggerName)") as? SKSpriteNode
            let type = hydrantNode.name ?? ""
            
            let entity = FireHydrantEntity(scene: self, spriteNode: hydrantNode, triggerNode: triggerNode, type: type)
            hydrantEntities.append(entity)
        }
    }
    
    override func keyDown(with event: NSEvent) {
        // R untuk restart setelah mati
        if gameState == .dead && event.charactersIgnoringModifiers?.lowercased() == "r" {
            restartScene()
            return
        }
        
        if gameState == .playing && event.keyCode == 53 {
            toggleGamePause()
            return
        }
        
        if !self.isPaused {
            playerControl?.handleKeyDown(event.keyCode)
        }
    }
    
    override func keyUp(with event: NSEvent) {
        playerControl?.handleKeyUp(event.keyCode)
    }
    
    override func update(_ currentTime: TimeInterval) {
        if lastUpdateTime == 0 { lastUpdateTime = currentTime }
        let dt = currentTime - lastUpdateTime
        lastUpdateTime = currentTime
        
        if gameState == .playing {
            checkPlayerGroundedState()
            controlSystem.update(deltaTime: dt)
            
            for entity in holeEntities {
                entity.update(deltaTime: dt)
            }
        }
    }
    
    override func didSimulatePhysics() {
        cameraController?.update()
    }
    
    private func checkPlayerGroundedState() {
        guard
            let body = playerEntity.spriteNode.physicsBody,
            let control = playerControl
        else { return }
        
        for contactedBody in body.allContactedBodies() {
            if contactedBody.categoryBitMask == PhysicsCategory.ground,
               let groundNode = contactedBody.node,
               playerEntity.spriteNode.position.y > groundNode.position.y + (groundNode.frame.height / 2) * 0.8 {
                control.isGrounded = true
                break
            }
        }
    }
    
    private func hasPair(_ a: UInt32, _ b: UInt32, _ x: UInt32, _ y: UInt32) -> Bool {
        return (a == x && b == y) || (a == y && b == x)
    }
    
    private func handleTreeTriggerContact(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.treeTrigger) else { return false }
        
        for entity in treeObstacleEntities where entity.matchesTriggerNode(nodeA) || entity.matchesTriggerNode(nodeB) {
            entity.handlePlayerEnteredTrigger()
            return true
        }
        return false
    }
    
    private func handleFruitTriggerContact(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.fruitTrigger) else { return false }
        
        for entity in fruitDropEntities where entity.matchesTriggerNode(nodeA) || entity.matchesTriggerNode(nodeB) {
            entity.handlePlayerEnteredTrigger()
            return true
        }
        return false
    }
    
    private func handleMonitorTriggerContact(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.monitorTrigger) else { return false }
        
        for entity in monitorDropEntities where entity.matchesTriggerNode(nodeA) || entity.matchesTriggerNode(nodeB) {
            entity.handlePlayerEnteredTrigger()
            return true
        }
        return false
    }
    
    private func handlePlayerHazardContact(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        if hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.tree) {
            for entity in treeObstacleEntities where entity.matchesTreeNode(nodeA) || entity.matchesTreeNode(nodeB) {
                if entity.shouldKillPlayerOnTreeContact() {
                    killPlayer()
                    return true
                }
            }
        }
        
        if hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.fruit) {
            for entity in fruitDropEntities where entity.matchesFruitNode(nodeA) || entity.matchesFruitNode(nodeB) {
                if entity.shouldKillPlayerOnFruitContact() {
                    killPlayer()
                    return true
                }
            }
        }
        
        if hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.monitor) {
            for entity in monitorDropEntities where entity.matchesMonitorNode(nodeA) || entity.matchesMonitorNode(nodeB) {
                if entity.shouldKillPlayerOnMonitorContact() {
                    killPlayer()
                    return true
                }
            }
        }
        
        return false
    }
    
    private func handleFruitGroundContact(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.fruit, PhysicsCategory.ground) else { return false }
        
        for entity in fruitDropEntities where entity.matchesFruitNode(nodeA) || entity.matchesFruitNode(nodeB) {
            entity.handleFruitHitGround()
            return true
        }
        return false
    }
    
    private func handleMonitorGroundContact(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.monitor, PhysicsCategory.ground) else { return false }
        
        for entity in monitorDropEntities where entity.matchesMonitorNode(nodeA) || entity.matchesMonitorNode(nodeB) {
            entity.handleMonitorHitGround()
            return true
        }
        return false
    }
    
    private func handleLevelExitContact(_ maskA: UInt32, _ maskB: UInt32) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.levelExit) else { return false }
        transitionToNextLevel()
        return true
    }
    
    private func makeScene(for level: LevelID) -> GameScene? {
        guard let scene = GameScene(fileNamed: level.sceneFileName) else { return nil }
        scene.scaleMode = self.scaleMode
        scene.levelID = level
        
        return scene
    }
    
    private func transitionToNextLevel() {
        guard !isTransitioningLevel, gameState == .playing else { return }
        
        if let nextLevel = levelID.next, let view = self.view {
            guard let nextScene = makeScene(for: nextLevel) else { return }
            
            isTransitioningLevel = true
            playerControl?.isMovingLeft = false
            playerControl?.isMovingRight = false
            playerEntity.spriteNode.physicsBody?.velocity = .zero
            
            let fadeTransition = SKTransition.fade(with: .black, duration: 1.0)
            view.presentScene(nextScene, transition: fadeTransition)
            
        } else {
            triggerGameWin()
        }
    }
    
    
    private func handleHydrantTriggerContact(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.hydrantTrigger) else { return false }
        
        for entity in hydrantEntities where entity.matchesTriggerNode(nodeA) || entity.matchesTriggerNode(nodeB) {
            // Pass the player's node so the hydrant knows where to fall
            entity.handlePlayerEnteredTrigger(playerNode: playerEntity.spriteNode)
            return true
        }
        return false
    }
    
    private func handleHydrantHazardContact(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.hydrant) else { return false }
        
        let playerNode = (maskA == PhysicsCategory.player) ? nodeA : nodeB
        
        for entity in hydrantEntities where entity.matchesHydrantNode(nodeA) || entity.matchesHydrantNode(nodeB) {
            if entity.isLethal() {
                killPlayer()
            } else if let pNode = playerNode as? SKSpriteNode {
                // Beri gaya dorong fisik
                entity.applyHazardEffect(playerNode: pNode)
                
                // Minta PlayerControl mencabut kendali user selama 0.4 detik agar tidak melawan dorongan
                playerControl?.applyStun(duration: 0.4)
            }
            return true
        }
        return false
    }
    
    func didBegin(_ contact: SKPhysicsContact) {
        let maskA = contact.bodyA.categoryBitMask
        let maskB = contact.bodyB.categoryBitMask
        let nodeA = contact.bodyA.node
        let nodeB = contact.bodyB.node
        
        guard gameState == .playing else { return }
        
        if hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.manhole) {
            let holeNode = maskA == PhysicsCategory.manhole ? nodeA : nodeB
            let entity = holeEntities.first { $0.spriteNode == holeNode }
            if let comp = entity?.holeComponent {
                comp.didBeginContact(with: playerEntity, contact: contact)
            }
            return
        }
        
        if handleTreeTriggerContact(maskA, maskB, nodeA: nodeA, nodeB: nodeB) { return }
        if handleFruitTriggerContact(maskA, maskB, nodeA: nodeA, nodeB: nodeB) { return }
        if handleMonitorTriggerContact(maskA, maskB, nodeA: nodeA, nodeB: nodeB) { return }
        if handleLevelExitContact(maskA, maskB) { return }
        if handlePlayerHazardContact(maskA, maskB, nodeA: nodeA, nodeB: nodeB) { return }
        if handleFruitGroundContact(maskA, maskB, nodeA: nodeA, nodeB: nodeB) { return }
        if handleHydrantTriggerContact(maskA, maskB, nodeA: nodeA, nodeB: nodeB) { return }
        if handleHydrantHazardContact(maskA, maskB, nodeA: nodeA, nodeB: nodeB) { return }
        _ = handleMonitorGroundContact(maskA, maskB, nodeA: nodeA, nodeB: nodeB)
    }
    
    func didEnd(_ contact: SKPhysicsContact) {
        let maskA = contact.bodyA.categoryBitMask
        let maskB = contact.bodyB.categoryBitMask
        let nodeA = contact.bodyA.node
        let nodeB = contact.bodyB.node
        
        if hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.manhole) {
            let holeNode = maskA == PhysicsCategory.manhole ? nodeA : nodeB
            let entity = holeEntities.first { $0.spriteNode == holeNode }
            if let comp = entity?.holeComponent {
                comp.didEndContact(with: playerEntity, contact: contact)
            }
        }
    }
    
    func triggerHoleDeath() {
        guard gameState == .playing else { return }
        gameState = .dead
        stopBackgroundMusic()
        
        if let control = playerControl {
            control.isMovingLeft  = false
            control.isMovingRight = false
            control.isGrounded    = false
        }
        
        playerEntity.spriteNode.physicsBody?.isDynamic = false
        playerEntity.spriteNode.physicsBody?.velocity  = .zero
        
        showRestartPrompt()
    }
    
    
    private func killPlayer() {
        guard gameState == .playing else { return }
        gameState = .dead
        stopBackgroundMusic()
        playSFX("sfx_player_death.mp3")
        
        if let control = playerControl {
            control.isMovingLeft = false
            control.isMovingRight = false
            control.currentJumpBuffer = 0
            control.currentCoyoteTime = 0
            control.isGrounded = false
        }
        
        playerEntity.spriteNode.physicsBody?.velocity = .zero
        playerEntity.spriteNode.physicsBody?.collisionBitMask = PhysicsCategory.none
        playerEntity.spriteNode.physicsBody?.contactTestBitMask = PhysicsCategory.none
        
        let fallAction = SKAction.group([
            SKAction.rotate(byAngle: .pi * 0.5, duration: 0.2),
            SKAction.fadeAlpha(to: 0.4, duration: 0.2)
        ])
        playerEntity.spriteNode.run(fallAction)
        
        showRestartPrompt()
    }
    
    private func showRestartPrompt() {
        guard let cameraNode = cameraNode else { return }
        
        let backdrop = SKSpriteNode(color: NSColor.black.withAlphaComponent(0.7), size: self.size)
        
        backdrop.name = "restartBackdrop"
        
        backdrop.position = CGPoint.zero
        backdrop.zPosition = 998
        
        cameraNode.addChild(backdrop)
        
        let promptImages = ["game_over_screen_1", "game_over_screen_2", "game_over_screen_3", "game_over_screen_4"]

        
        let randomImageName = promptImages.randomElement() ?? "game_over_screen_1"
        
        let promptSprite = SKSpriteNode(imageNamed: randomImageName)
        
        promptSprite.name = "restartLabel"
        
        promptSprite.position = CGPoint(x: 0, y: 40)
        promptSprite.zPosition = 999
        
        promptSprite.setScale(1.2)
        
        cameraNode.addChild(promptSprite)
        
        //        let label = SKLabelNode(fontNamed: "AvenirNext-Bold")
        //        label.name = "restartLabel"
        //        label.text = "You Died - Press R to Restart"
        //        label.fontSize = 36
        //        label.fontColor = .white
        //        label.position = CGPoint(x: 0, y: 120)
        //        label.zPosition = 999
        //
        //        cameraNode.addChild(label)
    }
    
    private func restartScene() {
        guard let view = self.view else { return }
        if let scene = makeScene(for: self.levelID) {
            view.presentScene(scene, transition: SKTransition.fade(withDuration: 0.4))
        }
    }
    
    private func setupSwiftUIPauseMenu() {
        guard let view = self.view else { return }
        
        //  Hubungkan logika audio ke SwiftUI
        let menuView = SwiftUIPauseMenu(
            isSFXOn: self.isSFXEnabled,   // Kirim status saat ini
            isMusicOn: self.isMusicEnabled,
            
            onResume: { [weak self] in self?.toggleGamePause() },
            onRestart: { [weak self] in
                self?.toggleGamePause()
                self?.restartScene()
            },
            onHome: { [weak self] in
                self?.toggleGamePause()
                self?.goToMainMenu()
            },
            
            // Logika untuk tombol SFX
            onToggleSFX: { [weak self] isOn in
                self?.isSFXEnabled = isOn
                // (Nanti saat kamu membuat efek suara tembakan/lompatan,
                // cek variabel isSFXEnabled ini sebelum memutar suaranya)
            },
            
            // Logika untuk tombol Music
            onToggleMusic: { [weak self] isOn in
                self?.isMusicEnabled = isOn // Akan otomatis tersimpan ke memori permanen
                
                if isOn {
                    // Nyalakan dengan fade perlahan
                    self?.bgMusicPlayer?.setVolume(0.5, fadeDuration: 0.5)
                } else {
                    // Matikan dengan fade perlahan
                    self?.bgMusicPlayer?.setVolume(0.0, fadeDuration: 0.5)
                }
            }
        )
        
        let host = NSHostingView(rootView: menuView)
        host.frame = view.bounds
        host.autoresizingMask = [.width, .height]
        host.isHidden = true
        
        view.addSubview(host)
        self.pauseMenuHostingView = host
    }
    
    // FUNGSI: SETUP TOMBOL PAUSE (DI POJOK)
    private func setupPauseButton() {
        guard let camera = self.camera else { return }
        
        let pauseButton = SKSpriteNode(imageNamed: "pause")
        pauseButton.name = "pause_button"
        pauseButton.zPosition = 100
        pauseButtonNode = pauseButton
        layoutPauseButton()
        camera.addChild(pauseButton)
    }
    
    private func layoutPauseButton() {
        guard let pauseButton = pauseButtonNode else { return }
        let padding: CGFloat = 50
        let xPos = (size.width / 2) - padding
        let yPos = (size.height / 2) - padding
        pauseButton.position = CGPoint(x: xPos, y: yPos)
    }
    
    // FUNGSI: DETEKSI KLIK MOUSE (SENSOR UI)
    override func mouseDown(with event: NSEvent) {
        let location = event.location(in: self)
        let touchedNode = atPoint(location)
        
        if gameState == .won {
            if touchedNode.name == "back_home_win_button" {
                goToMainMenu()
            }
            return
        }
        
        // Cek klik tombol pause di pojok (saat game berjalan)
        if gameState == .playing {
            if touchedNode.name == "pause_button" {
                toggleGamePause()
                return
            }
        }
    }
    
    // FUNGSI: KONTROL STATUS PAUSE & VISUALISASI
    private func toggleGamePause() {
        self.isPaused = !self.isPaused
        pauseMenuHostingView?.isHidden = !self.isPaused
        if self.isPaused {
            bgMusicPlayer?.pause()
        } else if isMusicEnabled {
            bgMusicPlayer?.play()
        }
    }
    
    private func goToMainMenu() {
        if let mainMenu = MainMenuScene(fileNamed: "MainMenuScene") {
            mainMenu.scaleMode = self.scaleMode
            self.view?.presentScene(mainMenu, transition: .crossFade(withDuration: 1.0))
        }
    }
    
    private func setupStreetLamps() {
        // Search all children of the scene for nodes named "strit_lamp"
        // or starting with "strit_lamp" (for strit_lamp_1, strit_lamp_2, etc.)
        let lampNodes = children.compactMap { node -> SKSpriteNode? in
            guard let sprite = node as? SKSpriteNode else { return nil }
            guard sprite.name?.hasPrefix("strit_lamp") == true else { return nil }
            return sprite
        }
        
        // For each lamp node found, create a component and store it
        for lampNode in lampNodes {
            let component = StreetLampComponent(lampNode: lampNode)
            streetLampComponents.append(component)
        }
    }
    
    private func showWinScreen() {
        guard let cameraNode = cameraNode else { return }
        
        let backdrop = SKSpriteNode(color: NSColor.black.withAlphaComponent(0.7), size: self.size)
        backdrop.position = CGPoint.zero
        backdrop.zPosition = 998
        cameraNode.addChild(backdrop)
        
        let endSprite = SKSpriteNode(imageNamed: "the_end_image")
        endSprite.position = CGPoint(x: 0, y: 70)
        endSprite.zPosition = 999
        // endSprite.setScale(1.2) // (Opsional) Buka ini jika gambar dari desainernya terlalu kecil
        cameraNode.addChild(endSprite)
        
        let winButton = SKSpriteNode(imageNamed: "back_home_image")
        winButton.name = "back_home_win_button"
        winButton.position = CGPoint(x: 0, y: -70)
        winButton.zPosition = 999
        winButton.setScale(0.8)
        cameraNode.addChild(winButton)
    }
    
    private func triggerGameWin() {
        guard gameState == .playing else { return }
        gameState = .won
        
        stopBackgroundMusic()
        // Opsional: playSFX("sfx_win.mp3") jika ada
        
        // Hentikan karakter secara total
        if let control = playerControl {
            control.isMovingLeft  = false
            control.isMovingRight = false
            control.isGrounded    = false
        }
        playerEntity.spriteNode.physicsBody?.isDynamic = false
        playerEntity.spriteNode.physicsBody?.velocity  = .zero
        playerEntity.spriteNode.removeAllActions() // Hentikan animasi lari
        
        showWinScreen()
    }
    
    override func willMove(from view: SKView) {
        pauseMenuHostingView?.removeFromSuperview()
    }
}
