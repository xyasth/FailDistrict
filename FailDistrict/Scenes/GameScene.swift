import SpriteKit
import GameplayKit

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
    }
    
    var playerEntity: PlayerEntity!
    var playerControl: PlayerControlComponent?
    var groundEntities: [GroundEntity] = []
    var holeEntities: [HoleEntity] = []
    var hydrantEntities: [FireHydrantEntity] = []
    var cameraNode: SKCameraNode!
    var cameraController: CameraController!
    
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
    
    // State game sederhana
    private var gameState: GameState = .playing
    private var isTransitioningLevel = false
    var levelID: LevelID = .level1
    
    // Untuk pause game
    private var pauseMenuContainer: SKNode!
    
    override func didMove(to view: SKView) {
        physicsWorld.contactDelegate = self
        physicsWorld.gravity = CGVector(dx: 0, dy: -15.0)
        backgroundColor = .black
        
        parseLevelFromSKS()
        setupPlayer()
        setupTreeObstacleEntities()
        setupFruitDropEntities()
        setupMonitorDropEntities()
        setupCamera()
        setupPauseButton()
        setupPauseMenuAssetBased()
        setupHoles()
        setupLevelExit()
        setupHydrants()
        setupBackgroundMusic()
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
    
    // Add this new function inside your GameScene class
    private func setupBackgroundMusic() {
        // Replace "bgm.mp3" with the exact name of your audio file
        let backgroundMusic = SKAudioNode(fileNamed: "background.mp3")
        
        // SKAudioNode loops by default, but you can explicitly ensure it's on
        backgroundMusic.autoplayLooped = true
        
        // Optional: lower the volume so it doesn't overpower sound effects
        backgroundMusic.run(SKAction.changeVolume(to: 0.5, duration: 0))
        
        // Add it to the scene
        addChild(backgroundMusic)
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
        cameraNode.position.y = self.size.height / 2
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
        
        if event.keyCode == 53 {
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
        guard let nextLevel = levelID.next, let view = self.view else { return }
        guard let nextScene = makeScene(for: nextLevel) else { return }

        isTransitioningLevel = true
        playerControl?.isMovingLeft = false
        playerControl?.isMovingRight = false
        playerEntity.spriteNode.physicsBody?.velocity = .zero

        let fadeTransition = SKTransition.fade(with: .black, duration: 1.0)
        view.presentScene(nextScene, transition: fadeTransition)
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
        
        if let control = playerControl {
            control.isMovingLeft = false
            control.isMovingRight = false
            control.isGrounded = false
        }
        
        // Stop their physics entirely (no rotation since they fell)
        playerEntity.spriteNode.physicsBody?.velocity = .zero
        playerEntity.spriteNode.physicsBody?.collisionBitMask = PhysicsCategory.none
        
        showRestartPrompt()
    }
    
    private func killPlayer() {
        guard gameState == .playing else { return }
        gameState = .dead
        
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
        
        let label = SKLabelNode(fontNamed: "AvenirNext-Bold")
        label.name = "restartLabel"
        label.text = "You Died - Press R to Restart"
        label.fontSize = 36
        label.fontColor = .white
        label.position = CGPoint(x: 0, y: 120)
        label.zPosition = 999
        
        cameraNode.addChild(label)
    }
    
    private func restartScene() {
        guard let view = self.view else { return }
        if let scene = makeScene(for: .level1) {
            view.presentScene(scene, transition: SKTransition.fade(withDuration: 0.4))
        }
    }
    
    private func setupPauseMenuAssetBased() {
            guard let camera = self.camera else { return }
            
            pauseMenuContainer = SKNode()
            pauseMenuContainer.zPosition = 200 
            pauseMenuContainer.isHidden = true
            
            let dimmer = SKSpriteNode(color: NSColor.black.withAlphaComponent(0.6), size: self.size)
            dimmer.position = CGPoint.zero
            dimmer.zPosition = 1
            pauseMenuContainer.addChild(dimmer)
            
            let panel = SKSpriteNode(imageNamed: "frame_button")
            panel.position = CGPoint.zero
            panel.zPosition = 2
            pauseMenuContainer.addChild(panel)
            
            let verticalSpacing: CGFloat = 95
            let buttonYStart: CGFloat = 50
            
            // --- RESUME ---
            let resumeBtn = SKSpriteNode(imageNamed: "resume")
            resumeBtn.name = "resume_button_asset"
            resumeBtn.position = CGPoint(x: 0, y: buttonYStart)
            resumeBtn.zPosition = 3
            pauseMenuContainer.addChild(resumeBtn)
            
            // --- RESTART ---
            let restartBtn = SKSpriteNode(imageNamed: "restart")
            restartBtn.name = "restart_button_asset"
            restartBtn.position = CGPoint(x: 0, y: buttonYStart - verticalSpacing)
            restartBtn.zPosition = 3
            pauseMenuContainer.addChild(restartBtn)
            
            // --- BACK TO HOME ---
            let backHomeBtn = SKSpriteNode(imageNamed: "back_to_home")
            backHomeBtn.name = "back_home_button_asset"
            backHomeBtn.position = CGPoint(x: 0, y: buttonYStart - 1.65 * verticalSpacing)
            backHomeBtn.zPosition = 3
            pauseMenuContainer.addChild(backHomeBtn)
            
            // --- PENGATURAN (SUARA & MUSIK) ---
            let iconY: CGFloat = 118
            let iconSpacing: CGFloat = 60

            let soundIcon = SKSpriteNode(imageNamed: "sfx")
            soundIcon.name = "sound_toggle_asset"
            soundIcon.position = CGPoint(x: -iconSpacing / 1.7, y: iconY)
            soundIcon.zPosition = 3 // Lapisan paling atas
            pauseMenuContainer.addChild(soundIcon)
            
            let musicIcon = SKSpriteNode(imageNamed: "music")
            musicIcon.name = "music_toggle_asset"
            musicIcon.position = CGPoint(x: iconSpacing / 1.7, y: iconY)
            musicIcon.zPosition = 3
            pauseMenuContainer.addChild(musicIcon)
            
            camera.addChild(pauseMenuContainer)
        }
   
        // FUNGSI: SETUP TOMBOL PAUSE (DI POJOK)
        private func setupPauseButton() {
            guard let camera = self.camera else { return }
            
            let pauseButton = SKSpriteNode(imageNamed: "pause")
            pauseButton.name = "pause_button"
            pauseButton.zPosition = 100
            
            let padding: CGFloat = 50
            let xPos = (self.size.width / 2) - padding
            let yPos = (self.size.height / 2) - padding
            pauseButton.position = CGPoint(x: xPos, y: yPos)
            
            camera.addChild(pauseButton)
        }
    
        // FUNGSI: DETEKSI KLIK MOUSE (SENSOR UI)
        override func mouseDown(with event: NSEvent) {
            let location = event.location(in: self)
            let touchedNode = atPoint(location)
            
            // Cek klik tombol pause di pojok (saat game berjalan)
            if touchedNode.name == "pause_button" {
                toggleGamePause()
                return 
            }
            
            // Cek klik elemen di dalam Menu Pause (hanya responsif saat game berhenti)
            if self.isPaused, let nodeName = touchedNode.name {
                
                switch nodeName {
                case "resume_button_asset":
                    toggleGamePause()
                    
                case "restart_button_asset":
                    toggleGamePause() // Cairkan dunia sebelum memuat ulang
                    restartScene()    
                    
                case "back_home_button_asset":
                    toggleGamePause() 
                    if let mainMenu = MainMenuScene(fileNamed: "MainMenuScene") {
                        mainMenu.scaleMode = self.scaleMode
                        self.view?.presentScene(mainMenu, transition: .crossFade(withDuration: 1.0))
                    }
                    
                case "sound_toggle_asset":
                    print("On/Off Suara")
                    
                case "music_toggle_asset":
                    print("On/Off Musik")
                    
                default:
                    break
                }
                return
            }
        }
        
        // FUNGSI: KONTROL STATUS PAUSE & VISUALISASI
        private func toggleGamePause() {
            // Balikkan boolean bawaan SpriteKit (true/false)
            self.isPaused = !self.isPaused
            
            // Sinkronkan kemunculan UI dengan status game
            // Jika game paused (true), maka isHidden false (muncul)
            pauseMenuContainer.isHidden = !self.isPaused
        }
}
