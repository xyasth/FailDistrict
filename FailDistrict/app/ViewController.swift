import Cocoa
import SpriteKit
import GameplayKit

class ViewController: NSViewController {

    @IBOutlet var skView: SKView!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        // Membuka MainMenuScene terlebih dahulu
        if let scene = MainMenuScene(fileNamed: "MainMenuScene") {
            
            scene.scaleMode = .resizeFill
            
            if let view = self.skView {
                view.presentScene(scene)
                
                // OPTIMASI RENDER
                // Ubah menjadi 'true' agar urutan tumpukan gambar mutlak mengikuti nilai zPosition yang sudah kita atur (100, 200, dsb)
                view.ignoresSiblingOrder = true
                
//                view.showsFPS = true
//                view.showsNodeCount = true
                view.preferredFramesPerSecond = 120
                
                // ESTETIKA UI
                // Matikan garis hijau (x-ray) fisika agar tampilan Main Menu yang rapi tidak terganggu
                view.showsPhysics = false
            }
        }
    }
    
    override func viewDidAppear() {
            super.viewDidAppear()
            
            // Cek apakah jendela (window) sudah ada dan pastikan belum full screen
            if let window = self.view.window {
                if !window.styleMask.contains(.fullScreen) {
                    // Berikan perintah yang sama persis seperti saat user menekan tombol hijau di pojok kiri atas Mac
                    window.toggleFullScreen(nil)
                }
            }
        }
}
