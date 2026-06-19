import SpriteKit
import GameplayKit

class HoleEntity: GKEntity {
    let spriteNode: SKSpriteNode

    var holeComponent: HoleComponent? {
        if let c = component(ofType: ChaseHoleComponent.self)  { return c }
        if let c = component(ofType: MovingHoleComponent.self) { return c }
        return component(ofType: HoleComponent.self)
    }

    init(node: SKSpriteNode, scene: SKScene, hazardDelegate: HazardDelegate, audio: SFXPlayable, type: String) {
        self.spriteNode = node
        super.init()

        if spriteNode.physicsBody == nil {
            spriteNode.physicsBody = SKPhysicsBody(rectangleOf: spriteNode.size)
            spriteNode.physicsBody?.isDynamic = false
        }
        spriteNode.physicsBody?.categoryBitMask = PhysicsCategory.manhole
        spriteNode.physicsBody?.collisionBitMask = PhysicsCategory.none
        spriteNode.physicsBody?.contactTestBitMask = PhysicsCategory.player

        switch type {
        case "movehole":
            let visual = scene.children.first {
                $0.name == "MHole"
                && abs($0.position.x - node.position.x) < 5
                && abs($0.position.y - node.position.y) < 5
            }
            addComponent(MovingHoleComponent(node: spriteNode, hazardDelegate: hazardDelegate,
                                             audio: audio, frontVisualNode: visual))
        case "chasehole":
            let visual = scene.children.first {
                $0.name == "CHole"
                && abs($0.position.x - node.position.x) < 5
                && abs($0.position.y - node.position.y) < 5
            }
            addComponent(ChaseHoleComponent(node: spriteNode, hazardDelegate: hazardDelegate,
                                            audio: audio, frontVisualNode: visual))
        default:
            addComponent(HoleComponent(node: spriteNode, hazardDelegate: hazardDelegate, audio: audio))
        }
    }

    required init?(coder: NSCoder) { fatalError() }
}
