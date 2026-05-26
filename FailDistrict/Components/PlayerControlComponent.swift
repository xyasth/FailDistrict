import SpriteKit
import GameplayKit

class PlayerControlComponent: GKComponent {
    let node: SKSpriteNode
    
    // Setingan Movement
    let moveSpeed: CGFloat = 450.0
    let jumpVelocity: CGFloat = 850.0
    
    // Status Input
    var isMovingLeft = false
    var isMovingRight = false
    
    // Timer Fair Play
    var jumpBufferTime: TimeInterval = 0.15
    var currentJumpBuffer: TimeInterval = 0
    
    var coyoteTime: TimeInterval = 0.15
    var currentCoyoteTime: TimeInterval = 0
    
    var isGrounded = false
    private var wasGrounded = false
    
    // Variabel Animasi
    var walkFrames: [SKTexture] = []
    var idleFrame: SKTexture!
    var jumpFrame: SKTexture!
    var fallFrame: SKTexture!
    var isAnimating = false
    
    // NEW: Variabel Stun
    var stunTimer: TimeInterval = 0
    var isStunned: Bool { return stunTimer > 0 }
    
    init(node: SKSpriteNode) {
        self.node = node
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
    
    // NEW: Fungsi untuk memberikan stun
    func applyStun(duration: TimeInterval) {
        stunTimer = duration
    }
    
    override func update(deltaTime seconds: TimeInterval) {
        if isGrounded && !wasGrounded {
            (node.scene as? GameScene)?.playSFX("sfx_land.mp3")
        }

        if isGrounded {
            currentCoyoteTime = coyoteTime
        } else {
            currentCoyoteTime -= seconds
        }
        
        currentJumpBuffer -= seconds
        
        // LOGIKA KETIKA STUN
        if isStunned {
            stunTimer -= seconds
            
            // Hentikan animasi berjalan agar player terlihat terseret secara pasif
            if isAnimating {
                stopWalkingAnimation()
            }
            
            // Kosongkan input lompat agar player tidak bisa melompat saat terseret air
            currentJumpBuffer = 0
            
            // CATATAN KRITIS: Di sini kita TIDAK mengatur node.physicsBody?.velocity.dx.
            // Kita membiarkan physics bawaan (impulse dari hydrant) bekerja tanpa intervensi.
            
        } else {
            // LOGIKA PERGERAKAN NORMAL
            var directionModifier: CGFloat = 0
            if isMovingLeft {
                directionModifier -= 1
                node.xScale = -abs(node.xScale)
            }
            if isMovingRight {
                directionModifier += 1
                node.xScale = abs(node.xScale)
            }
            
            let targetVelocityX = moveSpeed * directionModifier
            node.physicsBody?.velocity.dx = targetVelocityX
            
            if isGrounded {
                // Di darat
                if directionModifier != 0 {
                    // Berjalan
                    if !isAnimating { startWalkingAnimation() }
                } else {
                    // Diam (Idle)
                    if isAnimating { stopWalkingAnimation() }
                    node.texture = idleFrame
                }
            } else {
                // Di udara (Lompat / Jatuh)
                if isAnimating { stopWalkingAnimation() }
                
                // Cek kecepatan vertikal (dy)
                if let dy = node.physicsBody?.velocity.dy {
                    if dy > 0 {
                        node.texture = jumpFrame
                    } else {
                        node.texture = fallFrame
                    }
                }
            }
            // Eksekusi Jump
            if currentJumpBuffer > 0 && currentCoyoteTime > 0 {
                executeJump()
            }
        }
        
        wasGrounded = isGrounded
        isGrounded = false
    }

    private func executeJump() {
        node.physicsBody?.velocity.dy = jumpVelocity
        currentJumpBuffer = 0
        currentCoyoteTime = 0
        (node.scene as? GameScene)?.playSFX("sfx_jump.mp3")
    }
    
    private func startWalkingAnimation() {
        isAnimating = true
        let walkAction = SKAction.animate(with: walkFrames, timePerFrame: 0.15)
        let repeatWalk = SKAction.repeatForever(walkAction)
        node.run(repeatWalk, withKey: "walkAnimation")
    }
    
    private func stopWalkingAnimation() {
        isAnimating = false
        node.removeAction(forKey: "walkAnimation")
    }
}
