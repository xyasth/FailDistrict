import SpriteKit

final class ContactSystem {
    var treeObstacleEntities: [TreeObstacleEntity] = []
    var fruitDropEntities: [FruitDropEntity] = []
    var monitorDropEntities: [MonitorDropEntity] = []
    var holeEntities: [HoleEntity] = []
    var hydrantEntities: [FireHydrantEntity] = []

    private weak var stateManager: GameStateManager?

    init(stateManager: GameStateManager) {
        self.stateManager = stateManager
    }

    func handleBeginContact(_ contact: SKPhysicsContact) {
        guard stateManager?.state == .playing else { return }

        let maskA = contact.bodyA.categoryBitMask
        let maskB = contact.bodyB.categoryBitMask
        let nodeA = contact.bodyA.node
        let nodeB = contact.bodyB.node

        if hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.manhole) {
            let holeNode = maskA == PhysicsCategory.manhole ? nodeA : nodeB
            holeEntities.first { $0.spriteNode == holeNode }?
                .holeComponent?.didBeginContact(with: stateManager?.playerEntity, contact: contact)
            return
        }

        if handleTreeTrigger(maskA, maskB, nodeA: nodeA, nodeB: nodeB)    { return }
        if handleFruitTrigger(maskA, maskB, nodeA: nodeA, nodeB: nodeB)   { return }
        if handleMonitorTrigger(maskA, maskB, nodeA: nodeA, nodeB: nodeB) { return }
        if handleLevelExit(maskA, maskB)                                   { return }
        if handlePlayerHazard(maskA, maskB, nodeA: nodeA, nodeB: nodeB)   { return }
        if handleFruitGround(maskA, maskB, nodeA: nodeA, nodeB: nodeB)    { return }
        if handleHydrantTrigger(maskA, maskB, nodeA: nodeA, nodeB: nodeB) { return }
        if handleHydrantHazard(maskA, maskB, nodeA: nodeA, nodeB: nodeB)  { return }
        _ = handleMonitorGround(maskA, maskB, nodeA: nodeA, nodeB: nodeB)
    }

    func handleEndContact(_ contact: SKPhysicsContact) {
        let maskA = contact.bodyA.categoryBitMask
        let maskB = contact.bodyB.categoryBitMask
        let nodeA = contact.bodyA.node
        let nodeB = contact.bodyB.node

        if hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.manhole) {
            let holeNode = maskA == PhysicsCategory.manhole ? nodeA : nodeB
            holeEntities.first { $0.spriteNode == holeNode }?
                .holeComponent?.didEndContact(with: stateManager?.playerEntity, contact: contact)
        }
    }

    // MARK: - Private helpers

    private func hasPair(_ a: UInt32, _ b: UInt32, _ x: UInt32, _ y: UInt32) -> Bool {
        (a == x && b == y) || (a == y && b == x)
    }

    private func handleTreeTrigger(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.treeTrigger) else { return false }
        for entity in treeObstacleEntities where entity.matchesTriggerNode(nodeA) || entity.matchesTriggerNode(nodeB) {
            entity.handlePlayerEnteredTrigger()
            return true
        }
        return false
    }

    private func handleFruitTrigger(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.fruitTrigger) else { return false }
        for entity in fruitDropEntities where entity.matchesTriggerNode(nodeA) || entity.matchesTriggerNode(nodeB) {
            entity.handlePlayerEnteredTrigger()
            return true
        }
        return false
    }

    private func handleMonitorTrigger(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.monitorTrigger) else { return false }
        for entity in monitorDropEntities where entity.matchesTriggerNode(nodeA) || entity.matchesTriggerNode(nodeB) {
            entity.handlePlayerEnteredTrigger()
            return true
        }
        return false
    }

    private func handleLevelExit(_ maskA: UInt32, _ maskB: UInt32) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.levelExit) else { return false }
        stateManager?.transitionToNextLevel()
        return true
    }

    private func handlePlayerHazard(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        if hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.tree) {
            for entity in treeObstacleEntities where entity.matchesTreeNode(nodeA) || entity.matchesTreeNode(nodeB) {
                if entity.shouldKillPlayerOnTreeContact() { stateManager?.killPlayer(); return true }
            }
        }
        if hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.fruit) {
            for entity in fruitDropEntities where entity.matchesFruitNode(nodeA) || entity.matchesFruitNode(nodeB) {
                if entity.shouldKillPlayerOnFruitContact() { stateManager?.killPlayer(); return true }
            }
        }
        if hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.monitor) {
            for entity in monitorDropEntities where entity.matchesMonitorNode(nodeA) || entity.matchesMonitorNode(nodeB) {
                if entity.shouldKillPlayerOnMonitorContact() { stateManager?.killPlayer(); return true }
            }
        }
        return false
    }

    private func handleFruitGround(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.fruit, PhysicsCategory.ground) else { return false }
        for entity in fruitDropEntities where entity.matchesFruitNode(nodeA) || entity.matchesFruitNode(nodeB) {
            entity.handleFruitHitGround()
            return true
        }
        return false
    }

    private func handleMonitorGround(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.monitor, PhysicsCategory.ground) else { return false }
        for entity in monitorDropEntities where entity.matchesMonitorNode(nodeA) || entity.matchesMonitorNode(nodeB) {
            entity.handleMonitorHitGround()
            return true
        }
        return false
    }

    private func handleHydrantTrigger(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.hydrantTrigger) else { return false }
        guard let playerNode = stateManager?.playerEntity?.spriteNode else { return false }
        for entity in hydrantEntities where entity.matchesTriggerNode(nodeA) || entity.matchesTriggerNode(nodeB) {
            entity.handlePlayerEnteredTrigger(playerNode: playerNode)
            return true
        }
        return false
    }

    private func handleHydrantHazard(_ maskA: UInt32, _ maskB: UInt32, nodeA: SKNode?, nodeB: SKNode?) -> Bool {
        guard hasPair(maskA, maskB, PhysicsCategory.player, PhysicsCategory.hydrant) else { return false }
        let playerNode = (maskA == PhysicsCategory.player) ? nodeA : nodeB
        for entity in hydrantEntities where entity.matchesHydrantNode(nodeA) || entity.matchesHydrantNode(nodeB) {
            if entity.isLethal() {
                stateManager?.killPlayer()
            } else if let pNode = playerNode as? SKSpriteNode {
                entity.applyHazardEffect(playerNode: pNode)
                stateManager?.playerControl?.applyStun(duration: 0.4)
            }
            return true
        }
        return false
    }
}
