//
//  FireHydrantComponent.swift
//  FailDistrict
//
//  Created by Prayogo kosasih. W on 20/05/26.
//
import SpriteKit
import GameplayKit

final class FireHydrantComponent: GKComponent {
    private weak var scene: SKScene?
    private weak var spriteNode: SKSpriteNode?
    private weak var triggerNode: SKSpriteNode?
    
    private var fallingNode: SKSpriteNode?
    private var isTriggered = false
    
    init(scene: SKScene, spriteNode: SKSpriteNode, triggerNode: SKSpriteNode?) {
        self.scene = scene
        self.spriteNode = spriteNode
        self.triggerNode = triggerNode
        super.init()
        
        setupProgrammaticPhysics()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    func matchesTriggerNode(_ node: SKNode?) -> Bool {
        return triggerNode != nil && (node === triggerNode)
    }
    
    func matchesHydrantNode(_ node: SKNode?) -> Bool {
        return fallingNode != nil && (node === fallingNode)
    }
    
    private func setupProgrammaticPhysics() {
        guard let spriteNode else { return }
        
        if spriteNode.physicsBody == nil {
            spriteNode.physicsBody = SKPhysicsBody(rectangleOf: spriteNode.size)
        }
        spriteNode.physicsBody?.isDynamic = false
        spriteNode.physicsBody?.affectedByGravity = false
        spriteNode.physicsBody?.categoryBitMask = 0
        spriteNode.physicsBody?.contactTestBitMask = 0
        spriteNode.physicsBody?.collisionBitMask = 0
        
        guard let triggerNode else { return }
        
        if triggerNode.physicsBody == nil {
            triggerNode.physicsBody = SKPhysicsBody(rectangleOf: triggerNode.size)
        }
        triggerNode.physicsBody?.isDynamic = false
        triggerNode.physicsBody?.affectedByGravity = false
        triggerNode.physicsBody?.categoryBitMask = PhysicsCategory.hydrantTrigger
        triggerNode.physicsBody?.contactTestBitMask = PhysicsCategory.player
        triggerNode.physicsBody?.collisionBitMask = PhysicsCategory.none
    }
    
    func handlePlayerEnteredTrigger(playerNode: SKNode) {
        guard !isTriggered, let scene = scene, let spriteNode = spriteNode else { return }
        isTriggered = true

        (scene as? GameScene)?.playSFX("sfx_hydrant.mp3")

        // Remove trigger from parent to prevent redundant SpriteKit physics callbacks
        triggerNode?.removeFromParent()
        triggerNode = nil
        
        // 1. Hide the editor node so it stops interfering
        spriteNode.isHidden = true
        
        // ==========================================
        // 2. CREATE NEW WATER PILLAR
        // ==========================================
        let waterNode = SKSpriteNode(texture: SKTexture(imageNamed: "1"))
        waterNode.zPosition = spriteNode.zPosition
        
        // Anchor at bottom-center so it grows straight up from the ground
        waterNode.anchorPoint = CGPoint(x: 0.5, y: 0.0)
        waterNode.position = CGPoint(
            x: spriteNode.position.x,
            y: spriteNode.position.y - (spriteNode.size.height / 2.0)
        )
        scene.addChild(waterNode)
        
        // Turn it into a solid wall immediately
        waterNode.physicsBody = SKPhysicsBody(
            rectangleOf: waterNode.size,
            center: CGPoint(x: 0, y: waterNode.size.height / 2.0)
        )
        waterNode.physicsBody?.isDynamic = false
        waterNode.physicsBody?.categoryBitMask = PhysicsCategory.ground
        waterNode.physicsBody?.collisionBitMask = PhysicsCategory.player
        
        // ==========================================
        // 3. ANIMATION SEQUENCE
        // ==========================================
        let phase1Textures = [SKTexture(imageNamed: "1"), SKTexture(imageNamed: "2"), SKTexture(imageNamed: "3")]
        let phase1 = SKAction.animate(with: phase1Textures, timePerFrame: 0.1, resize: true, restore: false)
        
        let loopTextures = [SKTexture(imageNamed: "4"), SKTexture(imageNamed: "5")]
        let loopOnce = SKAction.animate(with: loopTextures, timePerFrame: 0.1, resize: true, restore: false)
        let loopPhase = SKAction.repeat(loopOnce, count: 16)
        let endFrame = SKAction.animate(with: [SKTexture(imageNamed: "6")], timePerFrame: 0.1, resize: true, restore: false)
        let phase2 = SKAction.sequence([loopPhase, endFrame])
        
        // Action to spawn and shoot the independent hydrant at the exact peak of Phase 1
        let launchHydrant = SKAction.run { [weak self, weak playerNode, weak waterNode] in
            guard let self = self,
                  let scene = self.scene,
                  let playerNode = playerNode,
                  let waterNode = waterNode,
                  let originalSpriteNode = self.spriteNode else { return }
            
            self.fallingNode = SKSpriteNode(texture: SKTexture(imageNamed: "OBSTACLESS-16"))
            guard let fallingNode = self.fallingNode else { return }
            
            // LOCK THE SIZE TO YOUR .SKS SETTINGS
            fallingNode.size = originalSpriteNode.size
            
            // Start the hydrant at the top of the tall frame 3 water pillar
            fallingNode.position = CGPoint(
                x: waterNode.position.x,
                y: waterNode.position.y + waterNode.size.height + (fallingNode.size.height / 2.0)
            )
            fallingNode.zPosition = 10
            scene.addChild(fallingNode)
            
            // Shoot up and spin simultaneously
            let shootUp = SKAction.moveBy(x: 0, y: 800, duration: 0.5)
            shootUp.timingMode = .easeOut
            let spin = SKAction.rotate(byAngle: -.pi * 4, duration: 0.5)
            let flyGroup = SKAction.group([shootUp, spin])
            
            // Drop sequence
            let drop = SKAction.run {
                fallingNode.position.x = playerNode.position.x // Snap to player's current X position
                fallingNode.zRotation = 0 // Snap back to upright for the fall
                
                fallingNode.physicsBody = SKPhysicsBody(rectangleOf: originalSpriteNode.size)
                fallingNode.physicsBody?.isDynamic = true
                fallingNode.physicsBody?.affectedByGravity = false
                fallingNode.physicsBody?.categoryBitMask = PhysicsCategory.hydrant
                fallingNode.physicsBody?.contactTestBitMask = PhysicsCategory.player
                fallingNode.physicsBody?.collisionBitMask = PhysicsCategory.none
                
                let fallDown = SKAction.moveBy(x: 0, y: -2000, duration: 0.5)
                let remove = SKAction.removeFromParent()
                fallingNode.run(SKAction.sequence([SKAction.group([fallDown, spin]), remove]))
            }
            
            fallingNode.run(SKAction.sequence([flyGroup, drop]))
        }
        
        // Cleanup the water puddle after frame 6
        let removeWater = SKAction.run { [weak waterNode] in
            waterNode?.physicsBody?.categoryBitMask = 0
            waterNode?.physicsBody?.collisionBitMask = 0
            waterNode?.removeFromParent()
            // original spriteNode remains hidden because the obstacle is completely destroyed
        }
        
        // Run the master sequence on the water node
        waterNode.run(SKAction.sequence([phase1, launchHydrant, phase2, removeWater]))
    }
}
