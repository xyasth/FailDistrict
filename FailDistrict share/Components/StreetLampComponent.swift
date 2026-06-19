//
//  StreetLampComponent.swift
//  FailDistrict
//
//  Created by Yuslam Asyrofi on 24/05/26.
//

import SpriteKit
import GameplayKit

final class StreetLampComponent: GKComponent {
    private weak var lampNode: SKSpriteNode?
    
    init(lampNode: SKSpriteNode) {
        self.lampNode = lampNode
        super.init()
        
        toggleLamp()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    private func toggleLamp() {
        let on  = SKAction.setTexture(SKTexture(imageNamed: "strit_lamp_on"))
        let off = SKAction.setTexture(SKTexture(imageNamed: "strit_lamp_off"))

        // A burst of rapid flickers — feels like the lamp is glitching
        let flickerBurst = SKAction.sequence([
            off, SKAction.wait(forDuration: 0.05),
            on,  SKAction.wait(forDuration: 0.05),
            off, SKAction.wait(forDuration: 0.08),
            on,  SKAction.wait(forDuration: 0.04),
            off, SKAction.wait(forDuration: 0.06),
            on
        ])

        // The main pattern: mostly on, with occasional glitch bursts and dark moments
        let mainSequence = SKAction.sequence([
            on,
            SKAction.wait(forDuration: 2.0, withRange: 1.5), // stay on 1.25–2.75s (random)
            flickerBurst,                                     // glitch!
            SKAction.wait(forDuration: 0.5, withRange: 0.4), // brief recovery
            flickerBurst,                                     // glitch again
            SKAction.wait(forDuration: 1.0, withRange: 0.5), // settle back on
            off,
            SKAction.wait(forDuration: 0.3, withRange: 0.2), // fully dark for a moment
        ])

        lampNode?.run(SKAction.repeatForever(mainSequence))
    }
}
