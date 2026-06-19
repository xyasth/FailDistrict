import SpriteKit
import GameplayKit

// MARK: - Base Hole

class HoleComponent: GKComponent, Contactable {
    let node: SKSpriteNode
    private(set) var isTriggered = false
    fileprivate weak var hazardDelegate: HazardDelegate?
    private weak var audio: SFXPlayable?

    init(node: SKSpriteNode, hazardDelegate: HazardDelegate, audio: SFXPlayable) {
        self.node = node
        self.hazardDelegate = hazardDelegate
        self.audio = audio
        super.init()
    }

    required init?(coder: NSCoder) { fatalError() }

    func didBeginContact(with other: GKEntity?, contact: SKPhysicsContact) {}
    func didEndContact(with other: GKEntity?, contact: SKPhysicsContact) {}

    override func update(deltaTime seconds: TimeInterval) {
        guard !isTriggered else { return }
        guard let player = hazardDelegate?.playerEntity?.spriteNode else { return }
        guard isPlayerOverHole(player), isPlayerAtHoleLevel(player) else { return }
        let dy = player.physicsBody?.velocity.dy ?? 0
        guard dy <= 0 else { return }
        triggerFall(for: player)
    }

    private func isPlayerOverHole(_ player: SKSpriteNode) -> Bool {
        let inset = player.size.width / 3
        let leftEdge  = node.position.x - node.size.width / 2 + inset
        let rightEdge = node.position.x + node.size.width / 2 - inset
        return player.position.x > leftEdge && player.position.x < rightEdge
    }

    private func isPlayerAtHoleLevel(_ player: SKSpriteNode) -> Bool {
        let playerFeet = player.position.y - player.size.height / 2
        let holeTop    = node.position.y  + node.size.height / 2
        return playerFeet <= holeTop + 4
    }

    func triggerFall(for playerNode: SKSpriteNode) {
        guard !isTriggered else { return }
        isTriggered = true

        audio?.playSFX("sfx_manhole.mp3")

        if let control = hazardDelegate?.playerControl {
            control.isMovingLeft   = false
            control.isMovingRight  = false
            control.currentJumpBuffer = 0
            control.currentCoyoteTime = 0
        }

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
        let die     = SKAction.run { [weak self] in self?.hazardDelegate?.triggerHoleDeath() }

        playerNode.run(SKAction.sequence([fall, freeze, fadeOut, die]))
    }
}

// MARK: - Moving Hole

class MovingHoleComponent: HoleComponent {
    private let originalX: CGFloat
    private let maxSlideDistance: CGFloat = 200
    private weak var frontVisualNode: SKNode?

    init(node: SKSpriteNode, hazardDelegate: HazardDelegate, audio: SFXPlayable, frontVisualNode: SKNode?) {
        self.originalX = node.position.x
        self.frontVisualNode = frontVisualNode
        super.init(node: node, hazardDelegate: hazardDelegate, audio: audio)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func update(deltaTime seconds: TimeInterval) {
        super.update(deltaTime: seconds)
        guard !isTriggered else { return }

        guard let player   = hazardDelegate?.playerEntity?.spriteNode,
              let velocity = player.physicsBody?.velocity else { return }

        let distanceX = player.position.x - node.position.x
        guard abs(velocity.dy) > 50 else { return }
        guard distanceX > -300, distanceX < 0, velocity.dx > 0 else { return }

        let predictedX = player.position.x + velocity.dx * 0.3
        guard node.position.x < predictedX,
              node.position.x < originalX + maxSlideDistance else { return }

        let step = 450 * CGFloat(seconds)
        node.position.x             += step
        frontVisualNode?.position.x += step
    }
}

// MARK: - Chasing Hole

class ChaseHoleComponent: HoleComponent {
    private let originalX: CGFloat
    private let aggroRadius: CGFloat = 600
    private weak var frontVisualNode: SKNode?

    init(node: SKSpriteNode, hazardDelegate: HazardDelegate, audio: SFXPlayable, frontVisualNode: SKNode?) {
        self.originalX = node.position.x
        self.frontVisualNode = frontVisualNode
        super.init(node: node, hazardDelegate: hazardDelegate, audio: audio)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func update(deltaTime seconds: TimeInterval) {
        super.update(deltaTime: seconds)
        guard !isTriggered, let player = hazardDelegate?.playerEntity?.spriteNode else { return }
        guard abs(player.position.x - originalX) <= aggroRadius else { return }

        let direction: CGFloat = player.position.x > node.position.x ? 1 : -1
        let newX = node.position.x + 180 * CGFloat(seconds) * direction
        guard abs(newX - originalX) <= aggroRadius else { return }

        node.position.x             = newX
        frontVisualNode?.position.x = newX
    }
}
