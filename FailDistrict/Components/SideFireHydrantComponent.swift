//
//  SideFireHydrant.swift
//  FailDistrict
//
//  Created by Prayogo kosasih. W on 21/05/26.
//

//
// LeftSprayHydrantComponent.swift
//

import SpriteKit
import GameplayKit

final class SideFireHydrantComponent: GKComponent {
    
    private weak var scene: SKScene?
    private weak var spriteNode: SKSpriteNode?
    private weak var triggerNode: SKSpriteNode?
    
    private var isTriggered = false
    private var waterNode: SKSpriteNode?
    
    init(scene: SKScene, spriteNode: SKSpriteNode, triggerNode: SKSpriteNode?) {
        self.scene = scene
        self.spriteNode = spriteNode
        self.triggerNode = triggerNode
        super.init()
        setupPhysics()
    }
    
    required init?(coder: NSCoder) { fatalError() }
    
    func matchesTriggerNode(_ node: SKNode?) -> Bool { return triggerNode != nil && node === triggerNode }
    func matchesWaterNode(_ node: SKNode?) -> Bool { return waterNode != nil && node === waterNode }
    
    private func setupPhysics() {
        guard let triggerNode else { return }
        if triggerNode.physicsBody == nil { triggerNode.physicsBody = SKPhysicsBody(rectangleOf: triggerNode.size) }
        triggerNode.physicsBody?.isDynamic = false
        triggerNode.physicsBody?.affectedByGravity = false
        triggerNode.physicsBody?.categoryBitMask = PhysicsCategory.hydrantTrigger
        triggerNode.physicsBody?.contactTestBitMask = PhysicsCategory.player
        triggerNode.physicsBody?.collisionBitMask = PhysicsCategory.none
        
        if let spriteNode = self.spriteNode {
            if spriteNode.physicsBody == nil {
                spriteNode.physicsBody = SKPhysicsBody(rectangleOf: spriteNode.size)
            }
            spriteNode.physicsBody?.isDynamic = false
            spriteNode.physicsBody?.categoryBitMask = PhysicsCategory.ground
        }
    }
    
    func handlePlayerEnteredTrigger() {
        guard !isTriggered, let scene, let spriteNode else { return }

        isTriggered = true
        (scene as? GameScene)?.playSFX("sfx_hydrant.mp3")
        triggerNode?.removeFromParent()
        
        // 1. Sembunyikan hydrant biasa yang di-render oleh SKS
        spriteNode.isHidden = true
        
        let texture1 = SKTexture(imageNamed: "water1")
        let texture2 = SKTexture(imageNamed: "water2")
        let water = SKSpriteNode(texture: texture1)
        
        self.waterNode = water
        
        // 2. KUNCI POROS DI SISI KANAN (Tempat badan hydrant berada pada aset water1 & water2)
        water.anchorPoint = CGPoint(x: 1.0, y: 0.5)
        
        // Hitung letak koordinat dinding kanan dari posisi hydrant asli di scene
        let originalRightEdgeX = spriteNode.position.x + (spriteNode.size.width / 2.0)
        water.position = CGPoint(x: originalRightEdgeX, y: spriteNode.position.y)
        water.zPosition = spriteNode.zPosition + 1
        
        // 3. HITUNG SKALA PROPORSIONAL DINAMIS
        // Karena di SKS ukurannya sudah kamu perkecil, kita ambil rasio perbandingan tinggi
        // antara ukuran hydrant di SKS saat ini dengan tinggi native water1 (158)
        let scaleFactor = spriteNode.size.height / 158.0
        water.xScale = scaleFactor
        water.yScale = scaleFactor
        
        scene.addChild(water)
        
        let textures = [texture1, texture2]
        
        // 4. ANIMASI DENGAN RESIZE: TRUE
        // Menggunakan resize: true dikombinasikan dengan anchor (1.0, 0.5) memastikan
        // SpriteKit memperluas canvas ke arah kiri (air memanjang) tanpa menggeser badan hydrant di kanan.
        let animate = SKAction.animate(with: textures, timePerFrame: 0.15, resize: true, restore: false)
        let sprayDuration = SKAction.repeat(animate, count: 20)
        
        let removeWater = SKAction.run { [weak water, weak spriteNode] in
            water?.physicsBody?.categoryBitMask = 0
            water?.physicsBody?.collisionBitMask = 0
            water?.removeFromParent()
            
            // Tampilkan kembali hydrant biasa (idle) setelah semprotan air selesai
            spriteNode?.isHidden = false
        }
        
        water.run(SKAction.sequence([sprayDuration, removeWater]))
        
        // 5. SET PHYSICS BODY BERDASARKAN UKURAN MAKSIMAL (water2 = 445 × 169)
        // Kita gunakan ukuran maksimal agar hit-box air mencakup seluruh area jangkauan semprotan penuh
        let maxPhysicsWidth = 470.0 * scaleFactor
        let maxPhysicsHeight = 150.0 * scaleFactor
        
        // Karena anchor point ada di ujung kanan (1.0), letak pusat area fisika (center)
        // harus kita geser setengah lebar ke arah kiri (-) agar pas menutupi semprotan air.
        water.physicsBody = SKPhysicsBody(
            rectangleOf: CGSize(width: maxPhysicsWidth, height: maxPhysicsHeight),
            center: CGPoint(x: -maxPhysicsWidth / 2.0, y: 0)
        )
        water.physicsBody?.isDynamic = false
        water.physicsBody?.categoryBitMask = PhysicsCategory.hydrant
        water.physicsBody?.contactTestBitMask = PhysicsCategory.player
        water.physicsBody?.collisionBitMask = PhysicsCategory.none
    }
    
    func applyKnockback(playerNode: SKSpriteNode) {
        guard let body = playerNode.physicsBody else { return }
        // Dorong murni ke kiri dengan velocity konstan memanfaatkan system stun
        body.velocity = CGVector(dx: -1000, dy: body.velocity.dy)
    }
}
