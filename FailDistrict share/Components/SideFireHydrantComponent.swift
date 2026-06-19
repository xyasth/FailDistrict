import SpriteKit
import GameplayKit

final class SideFireHydrantComponent: GKComponent {
    private weak var scene: SKScene?
    private weak var spriteNode: SKSpriteNode?
    private weak var triggerNode: SKSpriteNode?
    private weak var audio: SFXPlayable?

    private var isTriggered = false
    private var waterNode: SKSpriteNode?

    init(scene: SKScene, spriteNode: SKSpriteNode, triggerNode: SKSpriteNode?, audio: SFXPlayable) {
        self.scene = scene
        self.spriteNode = spriteNode
        self.triggerNode = triggerNode
        self.audio = audio
        super.init()
        setupPhysics()
    }

    required init?(coder: NSCoder) { fatalError() }

    func matchesTriggerNode(_ node: SKNode?) -> Bool { triggerNode != nil && node === triggerNode }
    func matchesWaterNode(_ node: SKNode?) -> Bool { waterNode != nil && node === waterNode }

    private func setupPhysics() {
        if let triggerNode {
            if triggerNode.physicsBody == nil { triggerNode.physicsBody = SKPhysicsBody(rectangleOf: triggerNode.size) }
            triggerNode.physicsBody?.isDynamic = false
            triggerNode.physicsBody?.affectedByGravity = false
            triggerNode.physicsBody?.categoryBitMask = PhysicsCategory.hydrantTrigger
            triggerNode.physicsBody?.contactTestBitMask = PhysicsCategory.player
            triggerNode.physicsBody?.collisionBitMask = PhysicsCategory.none
        }
        if let spriteNode {
            if spriteNode.physicsBody == nil { spriteNode.physicsBody = SKPhysicsBody(rectangleOf: spriteNode.size) }
            spriteNode.physicsBody?.isDynamic = false
            spriteNode.physicsBody?.categoryBitMask = PhysicsCategory.ground
        }
    }

    func handlePlayerEnteredTrigger() {
        guard !isTriggered, let scene, let spriteNode else { return }
        isTriggered = true
        audio?.playSFX("sfx_hydrant.mp3")
        triggerNode?.removeFromParent()

        spriteNode.isHidden = true

        let texture1 = SKTexture(imageNamed: "water1")
        let texture2 = SKTexture(imageNamed: "water2")
        let water = SKSpriteNode(texture: texture1)
        waterNode = water

        water.anchorPoint = CGPoint(x: 1.0, y: 0.5)
        let originalRightEdgeX = spriteNode.position.x + (spriteNode.size.width / 2.0)
        water.position = CGPoint(x: originalRightEdgeX, y: spriteNode.position.y)
        water.zPosition = spriteNode.zPosition + 1

        let scaleFactor = spriteNode.size.height / 158.0
        water.xScale = scaleFactor
        water.yScale = scaleFactor
        scene.addChild(water)

        let sprayDuration = SKAction.repeat(
            SKAction.animate(with: [texture1, texture2], timePerFrame: 0.15, resize: true, restore: false),
            count: 13
        )
        let removeWater = SKAction.run { [weak water, weak spriteNode] in
            water?.physicsBody?.categoryBitMask = 0
            water?.physicsBody?.collisionBitMask = 0
            water?.removeFromParent()
            spriteNode?.isHidden = false
        }
        water.run(SKAction.sequence([sprayDuration, removeWater]))

        let maxPhysicsWidth = 470.0 * scaleFactor
        let maxPhysicsHeight = 150.0 * scaleFactor
        water.physicsBody = SKPhysicsBody(
            rectangleOf: CGSize(width: maxPhysicsWidth, height: maxPhysicsHeight),
            center: CGPoint(x: -maxPhysicsWidth / 2.0, y: 0)
        )
        water.physicsBody?.isDynamic = false
        water.physicsBody?.categoryBitMask = PhysicsCategory.hydrant
        water.physicsBody?.contactTestBitMask = PhysicsCategory.player
        water.physicsBody?.collisionBitMask = PhysicsCategory.none
    }

    func applyKnockback(playerNode: SKSpriteNode) {
        guard let body = playerNode.physicsBody else { return }
        body.velocity = CGVector(dx: -1000, dy: body.velocity.dy)
    }
}
