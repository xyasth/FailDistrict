import GameplayKit
import SpriteKit

final class FireHydrantEntity: GKEntity {
    init(scene: SKScene, spriteNode: SKSpriteNode, triggerNode: SKSpriteNode?, type: String, audio: SFXPlayable) {
        super.init()
        if type.lowercased().contains("sidehydrant") {
            addComponent(SideFireHydrantComponent(scene: scene, spriteNode: spriteNode,
                                                   triggerNode: triggerNode, audio: audio))
        } else {
            addComponent(FireHydrantComponent(scene: scene, spriteNode: spriteNode,
                                               triggerNode: triggerNode, audio: audio))
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func handlePlayerEnteredTrigger(playerNode: SKNode) {
        if let c = component(ofType: FireHydrantComponent.self) {
            c.handlePlayerEnteredTrigger(playerNode: playerNode)
        } else {
            component(ofType: SideFireHydrantComponent.self)?.handlePlayerEnteredTrigger()
        }
    }

    func matchesTriggerNode(_ node: SKNode?) -> Bool {
        component(ofType: FireHydrantComponent.self)?.matchesTriggerNode(node)
            ?? component(ofType: SideFireHydrantComponent.self)?.matchesTriggerNode(node)
            ?? false
    }

    func matchesHydrantNode(_ node: SKNode?) -> Bool {
        component(ofType: FireHydrantComponent.self)?.matchesHydrantNode(node)
            ?? component(ofType: SideFireHydrantComponent.self)?.matchesWaterNode(node)
            ?? false
    }

    func isLethal() -> Bool {
        component(ofType: FireHydrantComponent.self) != nil
    }

    func applyHazardEffect(playerNode: SKSpriteNode) {
        component(ofType: SideFireHydrantComponent.self)?.applyKnockback(playerNode: playerNode)
    }
}
