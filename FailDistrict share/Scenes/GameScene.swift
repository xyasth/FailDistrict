import SpriteKit
import GameplayKit

final class GameScene: SKScene, SKPhysicsContactDelegate {

    // MARK: - Level identity (set before presenting)
    enum LevelID {
        case level1, level2, level3

        var sceneFileName: String {
            switch self {
            case .level1: return "GameScene"
            case .level2: return "GameScene2"
            case .level3: return "GameScene3"
            }
        }

        var next: LevelID? {
            switch self {
            case .level1: return .level2
            case .level2: return .level3
            case .level3: return nil
            }
        }
    }

    var levelID: LevelID = .level1

    // MARK: - Systems
    private let audio = AudioManager()
    private var stateManager: GameStateManager!
    private var contactSystem: ContactSystem!

    // MARK: - Level data
    private var levelData: LevelData?

    // MARK: - ECS update loop
    private lazy var controlSystem = GKComponentSystem(componentClass: PlayerControlComponent.self)
    private var lastUpdateTime: TimeInterval = 0

    // MARK: - Lifecycle

    override func didMove(to view: SKView) {
        physicsWorld.contactDelegate = self
        physicsWorld.gravity = CGVector(dx: 0, dy: -15.0)
        backgroundColor = .black

        audio.preloadSFX()
        audio.setupBackgroundMusic()

        stateManager = GameStateManager(scene: self, audio: audio)
        stateManager.levelID = levelID

        let data = LevelLoader().load(scene: self, hazardDelegate: stateManager, audio: audio)
        levelData = data

        stateManager.playerEntity = data.playerEntity
        stateManager.playerControl = data.playerEntity.component(ofType: PlayerControlComponent.self)

        controlSystem.addComponent(foundIn: data.playerEntity)

        contactSystem = ContactSystem(stateManager: stateManager)
        contactSystem.holeEntities         = data.holeEntities
        contactSystem.hydrantEntities      = data.hydrantEntities
        contactSystem.treeObstacleEntities = data.treeObstacleEntities
        contactSystem.fruitDropEntities    = data.fruitDropEntities
        contactSystem.monitorDropEntities  = data.monitorDropEntities

        let visibleSize = visibleSceneSize(in: view)
        stateManager.setupPauseButton(camera: data.cameraNode, sceneSize: visibleSize)
        stateManager.setupPauseMenu(in: view)

        #if os(iOS)
        setupMobileControls(camera: data.cameraNode, visibleSize: visibleSize)
        #endif
    }

    override func willMove(from view: SKView) {
        stateManager?.tearDown()
    }

    // MARK: - Update loop

    override func update(_ currentTime: TimeInterval) {
        if lastUpdateTime == 0 { lastUpdateTime = currentTime }
        let dt = currentTime - lastUpdateTime
        lastUpdateTime = currentTime

        guard stateManager?.state == .playing else { return }

        controlSystem.update(deltaTime: dt)
        levelData?.holeEntities.forEach { $0.update(deltaTime: dt) }
    }

    override func didSimulatePhysics() {
        levelData?.cameraController.update()
    }

    // MARK: - Physics contacts

    func didBegin(_ contact: SKPhysicsContact) {
        contactSystem?.handleBeginContact(contact)
    }

    func didEnd(_ contact: SKPhysicsContact) {
        contactSystem?.handleEndContact(contact)
    }

    // MARK: - Helpers

    private func visibleSceneSize(in view: SKView) -> CGSize {
        let scale = max(view.bounds.width / size.width, view.bounds.height / size.height)
        return CGSize(width: view.bounds.width / scale, height: view.bounds.height / scale)
    }

    // MARK: - Input (macOS)

    #if os(macOS)
    override func keyDown(with event: NSEvent) {
        let keyCode = event.keyCode
        let char = event.charactersIgnoringModifiers

        if stateManager?.state == .dead && char?.lowercased() == "r" {
            stateManager?.restartScene()
            return
        }
        if stateManager?.state == .playing && keyCode == 53 {
            stateManager?.togglePause()
            return
        }
        guard stateManager?.state == .playing, !isPaused else { return }
        levelData?.playerEntity.component(ofType: PlayerControlComponent.self)?
            .handleKeyDown(keyCode)
    }

    override func keyUp(with event: NSEvent) {
        levelData?.playerEntity.component(ofType: PlayerControlComponent.self)?
            .handleKeyUp(event.keyCode)
    }

    override func mouseDown(with event: NSEvent) {
        let touched = atPoint(event.location(in: self))
        stateManager?.handleTap(touchedNodeName: touched.name)
    }
    #endif

    // MARK: - Mobile Controls (iOS)

    #if os(iOS)
    private var activeTouchDirections: [UITouch: String] = [:]

    private static let controlButtonNames: Set<String> = ["btn_left", "btn_right", "btn_jump"]

    private func setupMobileControls(camera: SKCameraNode, visibleSize: CGSize) {
        let hw = visibleSize.width / 2
        let hh = visibleSize.height / 2

        // Buttons sit ~90pt in from each edge (scene coords) so thumbs don't have to
        // reach the very corner of the phone. Raised a little from the very bottom too.
        let btnY: CGFloat  = -hh + 90
        let radius: CGFloat = 70

        let leftBtn  = makeControlButton(name: "btn_left",  symbol: "◀", position: CGPoint(x: -hw + 175, y: btnY), radius: radius)
        let rightBtn = makeControlButton(name: "btn_right", symbol: "▶", position: CGPoint(x: -hw + 340, y: btnY), radius: radius)
        let jumpBtn  = makeControlButton(name: "btn_jump",  symbol: "▲", position: CGPoint(x:  hw - 175, y: btnY), radius: radius)

        [leftBtn, rightBtn, jumpBtn].forEach { camera.addChild($0) }
    }

    private func makeControlButton(name: String, symbol: String, position: CGPoint, radius: CGFloat) -> SKNode {
        let container = SKNode()
        container.position = position
        container.zPosition = 200

        let circle = SKShapeNode(circleOfRadius: radius)
        circle.fillColor = UIColor(white: 1, alpha: 0.15)
        circle.strokeColor = UIColor(white: 1, alpha: 0.45)
        circle.lineWidth = 3
        circle.name = name
        container.addChild(circle)

        let label = SKLabelNode(text: symbol)
        label.fontName = "Helvetica-Bold"
        label.fontSize = radius * 0.85
        label.fontColor = UIColor(white: 1, alpha: 0.75)
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.name = name
        container.addChild(label)

        return container
    }

    private func controlButton(at location: CGPoint) -> String? {
        var node: SKNode? = atPoint(location)
        while let n = node {
            if let name = n.name, GameScene.controlButtonNames.contains(name) { return name }
            node = n.parent
        }
        return nil
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let location = touch.location(in: self)

            if stateManager?.state == .playing, !isPaused,
               let btn = controlButton(at: location) {
                activeTouchDirections[touch] = btn
                applyButtonInput(btn, began: true)
            } else {
                let touchedNode = atPoint(location)
                stateManager?.handleTap(touchedNodeName: touchedNode.name)
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard stateManager?.state == .playing, !isPaused else { return }
        for touch in touches {
            guard activeTouchDirections[touch] != nil else { continue }

            let currentBtn = controlButton(at: touch.location(in: self))
            let previousBtn = activeTouchDirections[touch]
            guard currentBtn != previousBtn else { continue }

            if let prev = previousBtn { applyButtonInput(prev, began: false) }

            if let current = currentBtn {
                activeTouchDirections[touch] = current
                applyButtonInput(current, began: true)
            } else {
                activeTouchDirections.removeValue(forKey: touch)
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            if let btn = activeTouchDirections.removeValue(forKey: touch) {
                applyButtonInput(btn, began: false)
            }
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        touchesEnded(touches, with: event)
    }

    private func applyButtonInput(_ button: String, began: Bool) {
        guard let control = levelData?.playerEntity.component(ofType: PlayerControlComponent.self) else { return }
        switch button {
        case "btn_left":  control.isMovingLeft = began
        case "btn_right": control.isMovingRight = began
        case "btn_jump":  if began { control.currentJumpBuffer = control.jumpBufferTime }
        default: break
        }
    }
    #endif
}
