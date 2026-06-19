import GameplayKit
import SpriteKit

final class MonitorDropEntity: GKEntity {
    init(scene: SKScene, triggerNode: SKSpriteNode?, spawnPointNode: SKNode?, audio: SFXPlayable) {
        super.init()
        addComponent(MonitorDropComponent(scene: scene, triggerNode: triggerNode,
                                           spawnPointNode: spawnPointNode, audio: audio))
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func handlePlayerEnteredTrigger() {
        component(ofType: MonitorDropComponent.self)?.handlePlayerEnteredTrigger()
    }

    func handleMonitorHitGround() {
        component(ofType: MonitorDropComponent.self)?.handleMonitorHitGround()
    }

    func shouldKillPlayerOnMonitorContact() -> Bool {
        component(ofType: MonitorDropComponent.self)?.shouldKillPlayerOnMonitorContact() ?? false
    }

    func matchesTriggerNode(_ node: SKNode?) -> Bool {
        component(ofType: MonitorDropComponent.self)?.matchesTriggerNode(node) ?? false
    }

    func matchesMonitorNode(_ node: SKNode?) -> Bool {
        component(ofType: MonitorDropComponent.self)?.matchesMonitorNode(node) ?? false
    }
}
