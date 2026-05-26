//
//  HoleComponents.swift
//  FailDistrict
//
//  Created by Prayogo kosasih. W on 18/05/26.
//

import SpriteKit
import GameplayKit

// MARK: - Base Hole

class HoleComponent: GKComponent, Contactable {
    
    // MARK: State
    let node: SKSpriteNode
    weak var scene: GameScene?
    private(set) var isTriggered = false
    
    // MARK: Init
    init(node: SKSpriteNode, scene: GameScene) {
        self.node = node
        self.scene = scene
        super.init()
    }
    
    required init?(coder: NSCoder) { fatalError() }
    
    // MARK: Contactable (unused — kill logic is position-polled, not contact-driven)
    func didBeginContact(with other: GKEntity?, contact: SKPhysicsContact) {}
    func didEndContact(with other: GKEntity?, contact: SKPhysicsContact) {}
    
    // MARK: Update
    override func update(deltaTime seconds: TimeInterval) {
        guard !isTriggered else { return }
        guard let player = scene?.playerEntity?.spriteNode else { return }
        
        guard isPlayerOverHole(player) else { return }
        guard isPlayerAtHoleLevel(player) else { return }
        
        // Players ascending through a jump pass safely over the hole.
        let dy = player.physicsBody?.velocity.dy ?? 0
        guard dy <= 0 else { return }
        
        triggerFall(for: player)
    }
    
    // MARK: Spatial helpers
    
    // True when the player's centre is at least playerWidth/3 inside both hole edges,
    // so a glancing one-pixel contact at the rim never triggers a fall.
    private func isPlayerOverHole(_ player: SKSpriteNode) -> Bool {
        let inset     = player.size.width / 3
        let leftEdge  = node.position.x - node.size.width / 2 + inset
        let rightEdge = node.position.x + node.size.width / 2 - inset
        return player.position.x > leftEdge && player.position.x < rightEdge
    }
    
    // True when the player's feet are at or just below the hole's top surface.
    // This guards against triggering the fall while the player is airborne above the hole.
    private func isPlayerAtHoleLevel(_ player: SKSpriteNode) -> Bool {
        let playerFeet = player.position.y - player.size.height / 2
        let holeTop    = node.position.y  + node.size.height / 2
        return playerFeet <= holeTop + 4
    }
    
    // MARK: Fall sequence
    func triggerFall(for playerNode: SKSpriteNode) {
        guard !isTriggered else { return }
        isTriggered = true
        
        scene?.playSFX("sfx_manhole.mp3")
        
        // Clear jump state immediately so executeJump() cannot fire while falling.
        // This prevents it from fighting velocity.dy = -400 and crashing the physics engine.
        if let control = scene?.playerControl {
            control.isMovingLeft    = false
            control.isMovingRight   = false
            control.currentJumpBuffer  = 0
            control.currentCoyoteTime  = 0
        }
        
        // Zero both masks: collisionBitMask lets the player fall through ground,
        // contactTestBitMask stops allContactedBodies() from reporting ground contact
        // so checkPlayerGroundedState() never sets isGrounded = true during the fall.
        playerNode.physicsBody?.collisionBitMask   = PhysicsCategory.none
        playerNode.physicsBody?.contactTestBitMask = PhysicsCategory.none
        playerNode.physicsBody?.velocity           = CGVector(dx: 0, dy: -400)
        playerNode.zPosition = 0
        
        let fall    = SKAction.wait(forDuration: 0.25)
        let freeze  = SKAction.run { [weak playerNode] in
            playerNode?.physicsBody?.isDynamic = false
            playerNode?.physicsBody?.velocity  = .zero
        }
        let fadeOut = SKAction.fadeOut(withDuration: 0.15)
        let die     = SKAction.run { [weak self] in self?.scene?.triggerHoleDeath() }
        
        playerNode.run(SKAction.sequence([fall, freeze, fadeOut, die]))
    }
}

// MARK: - Moving Hole

class MovingHoleComponent: HoleComponent {
    
    private let originalX: CGFloat
    private let maxSlideDistance: CGFloat = 200
    private weak var frontVisualNode: SKNode?
    
    override init(node: SKSpriteNode, scene: GameScene) {
        self.originalX = node.position.x          // must be set before super.init
        super.init(node: node, scene: scene)
        
        frontVisualNode = scene.children.first {
            $0.name == "MHole"
            && abs($0.position.x - node.position.x) < 5
            && abs($0.position.y - node.position.y) < 5
        }
    }
    
    required init?(coder: NSCoder) { fatalError() }
    
    override func update(deltaTime seconds: TimeInterval) {
        super.update(deltaTime: seconds)
        guard !isTriggered else { return }
        
        guard let player   = scene?.playerEntity?.spriteNode,
              let velocity = player.physicsBody?.velocity else { return }
        
        let distanceX = player.position.x - node.position.x
        
        // Only slide while the player is genuinely airborne (|dy| > 50 filters out
        // the near-zero dy of normal walking, preventing the hole from chasing on foot).
        guard abs(velocity.dy) > 50 else { return }
        
        // Slide only when the player is to the left and moving right toward the hole.
        guard distanceX > -300, distanceX < 0, velocity.dx > 0 else { return }
        
        // Chase the player's predicted landing spot but don't exceed maxSlideDistance.
        let predictedX = player.position.x + velocity.dx * 0.3
        guard node.position.x < predictedX,
              node.position.x < originalX + maxSlideDistance else { return }
        
        let step = 450 * CGFloat(seconds)
        node.position.x          += step
        frontVisualNode?.position.x += step
    }
}

// MARK: - Chasing Hole

class ChaseHoleComponent: HoleComponent {
    
    private let originalX: CGFloat
    private let aggroRadius: CGFloat = 600
    private weak var frontVisualNode: SKNode?
    
    override init(node: SKSpriteNode, scene: GameScene) {
        self.originalX = node.position.x          // must be set before super.init
        super.init(node: node, scene: scene)
        
        frontVisualNode = scene.children.first {
            $0.name == "CHole"
            && abs($0.position.x - node.position.x) < 5
            && abs($0.position.y - node.position.y) < 5
        }
    }
    
    required init?(coder: NSCoder) { fatalError() }
    
    override func update(deltaTime seconds: TimeInterval) {
        super.update(deltaTime: seconds)
        guard !isTriggered, let player = scene?.playerEntity?.spriteNode else { return }
        
        // Only chase while the player is within aggroRadius of the hole's origin.
        guard abs(player.position.x - originalX) <= aggroRadius else { return }
        
        let direction: CGFloat = player.position.x > node.position.x ? 1 : -1
        let newX = node.position.x + 180 * CGFloat(seconds) * direction
        
        // Respect the aggro boundary so the hole never wanders too far from home.
        guard abs(newX - originalX) <= aggroRadius else { return }
        
        node.position.x             = newX
        frontVisualNode?.position.x = newX
    }
}
