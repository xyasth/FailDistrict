//
//  FireHydrantEntity.swift
//  FailDistrict
//
//  Created by Prayogo kosasih. W on 20/05/26.
//
//
//  FireHydrantEntity.swift
//  FailDistrict
//

import GameplayKit
import SpriteKit

final class FireHydrantEntity: GKEntity {
    
    // Legacy Init
    init(scene: SKScene, spriteNode: SKSpriteNode, triggerNode: SKSpriteNode?) {
        super.init()
        
        let component = FireHydrantComponent(
            scene: scene,
            spriteNode: spriteNode,
            triggerNode: triggerNode
        )
        addComponent(component)
    }
    
    init(scene: GameScene, spriteNode: SKSpriteNode, triggerNode: SKSpriteNode?, type: String) {
        super.init()
        
        let lowercasedType = type.lowercased()
        
        // Check if the type CONTAINS the keyword, allowing for sidehydrant_1, sidehydrant_2, etc.
        if lowercasedType.contains("sidehydrant") {
            addComponent(SideFireHydrantComponent(scene: scene, spriteNode: spriteNode, triggerNode: triggerNode))
        } else {
            addComponent(FireHydrantComponent(scene: scene, spriteNode: spriteNode, triggerNode: triggerNode))
        }
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: Fix 2 - Route the calls dynamically based on which component the entity actually owns
    func handlePlayerEnteredTrigger(playerNode: SKNode) {
        if let classicHydrant = component(ofType: FireHydrantComponent.self) {
            classicHydrant.handlePlayerEnteredTrigger(playerNode: playerNode)
        } else if let sideHydrant = component(ofType: SideFireHydrantComponent.self) {
            // LeftSprayHydrantComponent's method doesn't require the playerNode argument
            sideHydrant.handlePlayerEnteredTrigger()
        }
    }
    
    func matchesTriggerNode(_ node: SKNode?) -> Bool {
        if let classicHydrant = component(ofType: FireHydrantComponent.self) {
            return classicHydrant.matchesTriggerNode(node)
        } else if let sideHydrant = component(ofType: SideFireHydrantComponent.self) {
            return sideHydrant.matchesTriggerNode(node)
        }
        return false
    }
    
    func matchesHydrantNode(_ node: SKNode?) -> Bool {
        if let classicHydrant = component(ofType: FireHydrantComponent.self) {
            return classicHydrant.matchesHydrantNode(node)
        } else if let sideHydrant = component(ofType: SideFireHydrantComponent.self) {
            // Side hydrant checks against its horizontal water stream, not a falling hydrant
            return sideHydrant.matchesWaterNode(node)
        }
        return false
    }
    
    func isLethal() -> Bool {
        // Classic hydrants drop on your head and kill you. Side hydrants do not.
        if component(ofType: FireHydrantComponent.self) != nil {
            return true
        }
        return false
    }
    
    func applyHazardEffect(playerNode: SKSpriteNode) {
        if let sideHydrant = component(ofType: SideFireHydrantComponent.self) {
            sideHydrant.applyKnockback(playerNode: playerNode)
        }
    }
}
