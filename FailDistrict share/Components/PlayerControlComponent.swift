import SpriteKit
import GameplayKit

class PlayerControlComponent: GKComponent {
    let node: SKSpriteNode
    private weak var audio: SFXPlayable?

    let moveSpeed: CGFloat = 450.0
    let jumpVelocity: CGFloat = 850.0

    var isMovingLeft = false
    var isMovingRight = false

    var jumpBufferTime: TimeInterval = 0.15
    var currentJumpBuffer: TimeInterval = 0

    var coyoteTime: TimeInterval = 0.15
    var currentCoyoteTime: TimeInterval = 0

    var isGrounded = false
    private var wasGrounded = false

    var walkFrames: [SKTexture] = []
    var idleFrame: SKTexture!
    var jumpFrame: SKTexture!
    var fallFrame: SKTexture!
    var isAnimating = false

    var stunTimer: TimeInterval = 0
    var isStunned: Bool { stunTimer > 0 }

    init(node: SKSpriteNode, audio: SFXPlayable) {
        self.node = node
        self.audio = audio
        self.idleFrame = SKTexture(imageNamed: "PlayerIdle")
        self.jumpFrame = SKTexture(imageNamed: "jump")
        self.fallFrame = SKTexture(imageNamed: "jump")
        self.walkFrames = [
            SKTexture(imageNamed: "PlayerWalk1"),
            SKTexture(imageNamed: "PlayerWalk2")
        ]
        super.init()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func handleKeyDown(_ keyCode: UInt16) {
        switch keyCode {
        case 0, 123: isMovingLeft = true
        case 2, 124: isMovingRight = true
        case 49, 13, 126: currentJumpBuffer = jumpBufferTime
        default: break
        }
    }

    func handleKeyUp(_ keyCode: UInt16) {
        switch keyCode {
        case 0, 123: isMovingLeft = false
        case 2, 124: isMovingRight = false
        case 49, 13, 126:
            if let dy = node.physicsBody?.velocity.dy, dy > 0 {
                node.physicsBody?.velocity.dy = dy * 0.5
            }
        default: break
        }
    }

    func applyStun(duration: TimeInterval) {
        stunTimer = duration
    }

    override func update(deltaTime seconds: TimeInterval) {
        wasGrounded = isGrounded
        isGrounded = false
        updateGroundedState()

        if isGrounded && !wasGrounded {
            audio?.playSFX("sfx_land.mp3")
        }

        if isGrounded {
            currentCoyoteTime = coyoteTime
        } else {
            currentCoyoteTime -= seconds
        }
        currentJumpBuffer -= seconds

        if isStunned {
            stunTimer -= seconds
            if isAnimating { stopWalkingAnimation() }
            currentJumpBuffer = 0
        } else {
            var directionModifier: CGFloat = 0
            if isMovingLeft  { directionModifier -= 1; node.xScale = -abs(node.xScale) }
            if isMovingRight { directionModifier += 1; node.xScale =  abs(node.xScale) }

            node.physicsBody?.velocity.dx = moveSpeed * directionModifier

            if isGrounded {
                if directionModifier != 0 {
                    if !isAnimating { startWalkingAnimation() }
                } else {
                    if isAnimating { stopWalkingAnimation() }
                    node.texture = idleFrame
                }
            } else {
                if isAnimating { stopWalkingAnimation() }
                if let dy = node.physicsBody?.velocity.dy {
                    node.texture = dy > 0 ? jumpFrame : fallFrame
                }
            }
            if currentJumpBuffer > 0 && currentCoyoteTime > 0 { executeJump() }
        }
    }

    private func updateGroundedState() {
        guard let body = node.physicsBody else { return }
        for contactedBody in body.allContactedBodies() {
            guard contactedBody.categoryBitMask == PhysicsCategory.ground,
                  let groundNode = contactedBody.node,
                  node.position.y > groundNode.position.y + (groundNode.frame.height / 2) * 0.8
            else { continue }
            isGrounded = true
            return
        }
    }

    private func executeJump() {
        node.physicsBody?.velocity.dy = jumpVelocity
        currentJumpBuffer = 0
        currentCoyoteTime = 0
        audio?.playSFX("sfx_jump.mp3")
    }

    private func startWalkingAnimation() {
        isAnimating = true
        node.run(SKAction.repeatForever(SKAction.animate(with: walkFrames, timePerFrame: 0.15)),
                 withKey: "walkAnimation")
    }

    private func stopWalkingAnimation() {
        isAnimating = false
        node.removeAction(forKey: "walkAnimation")
    }
}
