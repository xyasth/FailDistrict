import SpriteKit
import GameplayKit

final class FireHydrantComponent: GKComponent {
    private weak var scene: SKScene?
    private weak var spriteNode: SKSpriteNode?
    private weak var triggerNode: SKSpriteNode?
    private weak var audio: SFXPlayable?

    private var fallingNode: SKSpriteNode?
    private var isTriggered = false

    init(scene: SKScene, spriteNode: SKSpriteNode, triggerNode: SKSpriteNode?, audio: SFXPlayable) {
        self.scene = scene
        self.spriteNode = spriteNode
        self.triggerNode = triggerNode
        self.audio = audio
        super.init()
        setupProgrammaticPhysics()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func matchesTriggerNode(_ node: SKNode?) -> Bool { triggerNode != nil && node === triggerNode }
    func matchesHydrantNode(_ node: SKNode?) -> Bool { fallingNode != nil && node === fallingNode }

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
        guard !isTriggered, let scene, let spriteNode else { return }
        isTriggered = true

        audio?.playSFX("sfx_hydrant.mp3")
        triggerNode?.removeFromParent()
        triggerNode = nil

        spriteNode.isHidden = true

        let waterNode = SKSpriteNode(texture: SKTexture(imageNamed: "1"))
        waterNode.zPosition = spriteNode.zPosition
        waterNode.anchorPoint = CGPoint(x: 0.5, y: 0.0)
        waterNode.position = CGPoint(x: spriteNode.position.x,
                                     y: spriteNode.position.y - (spriteNode.size.height / 2.0))
        scene.addChild(waterNode)

        waterNode.physicsBody = SKPhysicsBody(
            rectangleOf: waterNode.size,
            center: CGPoint(x: 0, y: waterNode.size.height / 2.0)
        )
        waterNode.physicsBody?.isDynamic = false
        waterNode.physicsBody?.categoryBitMask = PhysicsCategory.ground
        waterNode.physicsBody?.collisionBitMask = PhysicsCategory.player

        let phase1 = SKAction.animate(
            with: [SKTexture(imageNamed: "1"), SKTexture(imageNamed: "2"), SKTexture(imageNamed: "3")],
            timePerFrame: 0.1, resize: true, restore: false
        )
        let loopOnce = SKAction.animate(
            with: [SKTexture(imageNamed: "4"), SKTexture(imageNamed: "5")],
            timePerFrame: 0.1, resize: true, restore: false
        )
        let endFrame = SKAction.animate(
            with: [SKTexture(imageNamed: "6")],
            timePerFrame: 0.1, resize: true, restore: false
        )
        let phase2 = SKAction.sequence([SKAction.repeat(loopOnce, count: 16), endFrame])

        let shootUp = SKAction.moveBy(x: 0, y: 800, duration: 0.5)
        shootUp.timingMode = .easeOut
        let spin = SKAction.rotate(byAngle: -.pi * 4, duration: 0.5)

        let launchHydrant = SKAction.run { [weak self, weak playerNode, weak waterNode] in
            guard let self,
                  let scene = self.scene,
                  let playerNode,
                  let waterNode,
                  let originalSpriteNode = self.spriteNode else { return }

            self.fallingNode = SKSpriteNode(texture: SKTexture(imageNamed: "OBSTACLESS-16"))
            guard let fallingNode = self.fallingNode else { return }

            fallingNode.size = originalSpriteNode.size
            fallingNode.position = CGPoint(
                x: waterNode.position.x,
                y: waterNode.position.y + waterNode.size.height + (fallingNode.size.height / 2.0)
            )
            fallingNode.zPosition = 10
            scene.addChild(fallingNode)

            let drop = SKAction.run {
                fallingNode.position.x = playerNode.position.x
                fallingNode.zRotation = 0
                fallingNode.physicsBody = SKPhysicsBody(rectangleOf: originalSpriteNode.size)
                fallingNode.physicsBody?.isDynamic = true
                fallingNode.physicsBody?.affectedByGravity = false
                fallingNode.physicsBody?.categoryBitMask = PhysicsCategory.hydrant
                fallingNode.physicsBody?.contactTestBitMask = PhysicsCategory.player
                fallingNode.physicsBody?.collisionBitMask = PhysicsCategory.none

                let fallDown = SKAction.moveBy(x: 0, y: -2000, duration: 0.5)
                fallingNode.run(SKAction.sequence([SKAction.group([fallDown, spin]), .removeFromParent()]))
            }
            fallingNode.run(SKAction.sequence([SKAction.group([shootUp, spin]), drop]))
        }

        let removeWater = SKAction.run { [weak waterNode] in
            waterNode?.physicsBody?.categoryBitMask = 0
            waterNode?.physicsBody?.collisionBitMask = 0
            waterNode?.removeFromParent()
        }

        waterNode.run(SKAction.sequence([phase1, launchHydrant, phase2, removeWater]))
    }
}
