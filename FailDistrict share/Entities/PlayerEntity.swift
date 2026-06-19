import SpriteKit
import GameplayKit

class PlayerEntity: GKEntity {
    var spriteNode: SKSpriteNode

    init(position: CGPoint, audio: SFXPlayable) {
        spriteNode = SKSpriteNode(imageNamed: "PlayerIdle")
        spriteNode.size = CGSize(width: 100, height: 125)
        spriteNode.zPosition = 10
        spriteNode.position = position

        if let texture = spriteNode.texture {
            spriteNode.physicsBody = SKPhysicsBody(texture: texture, size: spriteNode.size)
        } else {
            spriteNode.physicsBody = SKPhysicsBody(texture: SKTexture(imageNamed: "PlayerIdle"), size: spriteNode.size)
        }
        spriteNode.physicsBody?.allowsRotation = false
        spriteNode.physicsBody?.categoryBitMask = PhysicsCategory.player
        spriteNode.physicsBody?.collisionBitMask = PhysicsCategory.ground | PhysicsCategory.tree | PhysicsCategory.fruit | PhysicsCategory.monitor
        spriteNode.physicsBody?.contactTestBitMask = PhysicsCategory.ground | PhysicsCategory.treeTrigger | PhysicsCategory.tree | PhysicsCategory.fruitTrigger | PhysicsCategory.fruit | PhysicsCategory.monitorTrigger | PhysicsCategory.monitor
        spriteNode.physicsBody?.restitution = 0.0
        spriteNode.physicsBody?.friction = 0.0

        super.init()
        addComponent(PlayerControlComponent(node: spriteNode, audio: audio))
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
