import SpriteKit
import GameplayKit

protocol SFXPlayable: AnyObject {
    func playSFX(_ name: String)
}

protocol HazardDelegate: AnyObject {
    var playerEntity: PlayerEntity? { get }
    var playerControl: PlayerControlComponent? { get }
    func triggerHoleDeath()
}
