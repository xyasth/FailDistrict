import Cocoa
import SpriteKit
import GameplayKit

class ViewController: NSViewController {

    @IBOutlet var skView: SKView!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        if let scene = GameScene(fileNamed: "GameScene") {
            scene.levelID = .level1
            
            scene.scaleMode = .aspectFill
            
            if let view = self.skView {
                view.presentScene(scene)
                
                view.ignoresSiblingOrder = false
                view.showsFPS = true
                view.showsNodeCount = true
                view.showsPhysics = true
            }
        }
    }
}
