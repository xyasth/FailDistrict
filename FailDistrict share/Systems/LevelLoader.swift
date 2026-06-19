import SpriteKit
import GameplayKit

struct LevelData {
    let playerEntity: PlayerEntity
    let groundEntities: [GroundEntity]
    let holeEntities: [HoleEntity]
    let hydrantEntities: [FireHydrantEntity]
    let treeObstacleEntities: [TreeObstacleEntity]
    let fruitDropEntities: [FruitDropEntity]
    let monitorDropEntities: [MonitorDropEntity]
    let streetLampComponents: [StreetLampComponent]
    let cameraNode: SKCameraNode
    let cameraController: CameraController
    let mapSize: CGSize
}

final class LevelLoader {
    func load(scene: SKScene, hazardDelegate: HazardDelegate, audio: AudioManager) -> LevelData {
        let mapSize = parseMapSize(scene: scene)
        let grounds = loadGrounds(scene: scene)
        let player = loadPlayer(scene: scene, audio: audio)
        let holes = loadHoles(scene: scene, hazardDelegate: hazardDelegate, audio: audio)
        let hydrants = loadHydrants(scene: scene, audio: audio)
        let trees = loadTrees(scene: scene, audio: audio)
        let fruits = loadFruits(scene: scene, audio: audio)
        let monitors = loadMonitors(scene: scene, audio: audio)
        let lamps = loadStreetLamps(scene: scene)
        let (cameraNode, cameraController) = setupCamera(scene: scene, target: player.spriteNode, mapSize: mapSize)

        setupLevelExit(scene: scene)
        hideTriggerNodes(scene: scene)

        return LevelData(
            playerEntity: player,
            groundEntities: grounds,
            holeEntities: holes,
            hydrantEntities: hydrants,
            treeObstacleEntities: trees,
            fruitDropEntities: fruits,
            monitorDropEntities: monitors,
            streetLampComponents: lamps,
            cameraNode: cameraNode,
            cameraController: cameraController,
            mapSize: mapSize
        )
    }

    // MARK: - Private parsers

    private func parseMapSize(scene: SKScene) -> CGSize {
        if let bg = scene.childNode(withName: "//mapBackground") as? SKSpriteNode {
            return bg.size
        }
        return CGSize(width: 1280, height: 800)
    }

    private func loadGrounds(scene: SKScene) -> [GroundEntity] {
        var entities: [GroundEntity] = []
        for node in scene.children {
            guard node.name == "ground_placeholder", let sprite = node as? SKSpriteNode else { continue }
            let entity = GroundEntity(size: sprite.size, position: sprite.position)
            entity.spriteNode.zPosition = sprite.zPosition
            entities.append(entity)
            scene.addChild(entity.spriteNode)
            sprite.removeFromParent()
        }
        return entities
    }

    private func loadPlayer(scene: SKScene, audio: AudioManager) -> PlayerEntity {
        var startPosition = CGPoint(x: 100, y: 150)
        if let spawnNode = scene.childNode(withName: "//player_spawn") {
            startPosition = spawnNode.position
            spawnNode.removeFromParent()
        }
        let entity = PlayerEntity(position: startPosition, audio: audio)
        scene.addChild(entity.spriteNode)
        return entity
    }

    private func loadHoles(scene: SKScene, hazardDelegate: HazardDelegate, audio: AudioManager) -> [HoleEntity] {
        scene.children.compactMap { node -> HoleEntity? in
            guard let sprite = node as? SKSpriteNode, let name = sprite.name,
                  name == "manhole" || name == "movehole" || name == "chasehole" else { return nil }
            return HoleEntity(node: sprite, scene: scene, hazardDelegate: hazardDelegate, audio: audio, type: name)
        }
    }

    private func loadHydrants(scene: SKScene, audio: AudioManager) -> [FireHydrantEntity] {
        let nodes = scene.children.compactMap { node -> SKSpriteNode? in
            guard let sprite = node as? SKSpriteNode, let name = sprite.name else { return nil }
            guard (name.hasPrefix("hydrant_") || name.hasPrefix("sidehydrant")),
                  !name.hasSuffix("_trigger") else { return nil }
            return sprite
        }
        return nodes.map { hydrantNode in
            let triggerName = "\(hydrantNode.name ?? "")_trigger"
            let trigger = scene.childNode(withName: "//\(triggerName)") as? SKSpriteNode
            return FireHydrantEntity(scene: scene, spriteNode: hydrantNode, triggerNode: trigger,
                                     type: hydrantNode.name ?? "", audio: audio)
        }
    }

    private func loadTrees(scene: SKScene, audio: AudioManager) -> [TreeObstacleEntity] {
        var entities: [TreeObstacleEntity] = []
        let indexed = scene.children.compactMap { node -> SKSpriteNode? in
            guard let sprite = node as? SKSpriteNode, let name = sprite.name else { return nil }
            guard name.hasPrefix("tree_"), !name.hasSuffix("_trigger") else { return nil }
            return sprite
        }
        for treeNode in indexed {
            let trigger = scene.childNode(withName: "//\(treeNode.name ?? "")_trigger") as? SKSpriteNode
            entities.append(TreeObstacleEntity(scene: scene, treeNode: treeNode, triggerNode: trigger, audio: audio))
        }
        if entities.isEmpty, let treeNode = scene.childNode(withName: "//tree") as? SKSpriteNode {
            let trigger = scene.childNode(withName: "//treeTrigger") as? SKSpriteNode
            entities.append(TreeObstacleEntity(scene: scene, treeNode: treeNode, triggerNode: trigger, audio: audio))
        }
        return entities
    }

    private func loadFruits(scene: SKScene, audio: AudioManager) -> [FruitDropEntity] {
        var entities: [FruitDropEntity] = []
        let indexed = scene.children.compactMap { node -> SKSpriteNode? in
            guard let sprite = node as? SKSpriteNode, let name = sprite.name else { return nil }
            guard name.hasPrefix("fruit_"), !name.hasSuffix("_trigger") else { return nil }
            return sprite
        }
        for fruitNode in indexed {
            let trigger = scene.childNode(withName: "//\(fruitNode.name ?? "")_trigger") as? SKSpriteNode
            entities.append(FruitDropEntity(fruitNode: fruitNode, triggerNode: trigger, audio: audio))
        }
        if entities.isEmpty, let fruitNode = scene.childNode(withName: "//fruit") as? SKSpriteNode {
            let trigger = scene.childNode(withName: "//fruitTrigger") as? SKSpriteNode
            entities.append(FruitDropEntity(fruitNode: fruitNode, triggerNode: trigger, audio: audio))
        }
        return entities
    }

    private func loadMonitors(scene: SKScene, audio: AudioManager) -> [MonitorDropEntity] {
        var entities: [MonitorDropEntity] = []
        let triggerNodes = scene.children.compactMap { node -> SKSpriteNode? in
            guard let sprite = node as? SKSpriteNode, let name = sprite.name else { return nil }
            guard name.hasSuffix("_monitorTrigger") else { return nil }
            return sprite
        }
        for triggerNode in triggerNodes {
            let base = triggerNode.name?.replacingOccurrences(of: "_monitorTrigger", with: "") ?? ""
            let spawnNode = scene.childNode(withName: "//\(base)_monitorSpawn")
            entities.append(MonitorDropEntity(scene: scene, triggerNode: triggerNode,
                                               spawnPointNode: spawnNode, audio: audio))
        }
        if entities.isEmpty, let trigger = scene.childNode(withName: "//monitorTrigger") as? SKSpriteNode {
            let spawnNode = scene.childNode(withName: "//monitorSpawnPoint")
            entities.append(MonitorDropEntity(scene: scene, triggerNode: trigger,
                                               spawnPointNode: spawnNode, audio: audio))
        }
        return entities
    }

    private func loadStreetLamps(scene: SKScene) -> [StreetLampComponent] {
        scene.children.compactMap { node -> StreetLampComponent? in
            guard let sprite = node as? SKSpriteNode,
                  sprite.name?.hasPrefix("strit_lamp") == true else { return nil }
            return StreetLampComponent(lampNode: sprite)
        }
    }

    private func setupCamera(scene: SKScene, target: SKNode, mapSize: CGSize) -> (SKCameraNode, CameraController) {
        let cameraNode = SKCameraNode()
        cameraNode.setScale(1.0)
        scene.addChild(cameraNode)
        scene.camera = cameraNode

        // Use visible scene size so the camera Y is correct on all screen aspect ratios.
        // With aspectFill, a wide screen (e.g. iPhone landscape) crops the scene vertically.
        // visibleSize.height reflects what's actually on-screen in scene coordinates.
        let visibleSize = visibleSceneSize(scene: scene)
        let controller = CameraController(cameraNode: cameraNode, targetNode: target,
                                           viewSize: visibleSize, mapSize: mapSize)
        cameraNode.position.x = target.position.x
        cameraNode.position.y = visibleSize.height / 2
        return (cameraNode, controller)
    }

    // Returns the portion of the scene that is actually visible on screen
    // after aspectFill scaling is applied.
    private func visibleSceneSize(scene: SKScene) -> CGSize {
        guard let view = scene.view else { return scene.size }
        let scale = max(view.bounds.width / scene.size.width,
                        view.bounds.height / scene.size.height)
        return CGSize(width: view.bounds.width / scale,
                      height: view.bounds.height / scale)
    }

    private func setupLevelExit(scene: SKScene) {
        guard let exitNode = scene.childNode(withName: "//level_exit") else { return }
        if exitNode.physicsBody == nil {
            if let sprite = exitNode as? SKSpriteNode {
                exitNode.physicsBody = SKPhysicsBody(rectangleOf: sprite.size)
            } else {
                let size = CGSize(width: max(exitNode.frame.width, 32), height: max(exitNode.frame.height, 120))
                exitNode.physicsBody = SKPhysicsBody(rectangleOf: size)
            }
        }
        exitNode.physicsBody?.isDynamic = false
        exitNode.physicsBody?.affectedByGravity = false
        exitNode.physicsBody?.allowsRotation = false
        exitNode.physicsBody?.categoryBitMask = PhysicsCategory.levelExit
        exitNode.physicsBody?.collisionBitMask = PhysicsCategory.none
        exitNode.physicsBody?.contactTestBitMask = PhysicsCategory.player
    }

    private func hideTriggerNodes(scene: SKScene) {
        for node in scene.children where node.name?.lowercased().contains("trigger") == true {
            node.alpha = 0
        }
    }
}
