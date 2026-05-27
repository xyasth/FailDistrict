//
//  CameraController.swift
//  FailDistrict
//
//  Created by Hansel Meinhard on 13/05/26.
//

import SpriteKit

class CameraController {
    let cameraNode: SKCameraNode
    let targetNode: SKNode
    let viewSize: CGSize
    let mapSize: CGSize
    let smoothing: CGFloat = 0.1
    
    init(cameraNode: SKCameraNode, targetNode: SKNode, viewSize: CGSize, mapSize: CGSize) {
        self.cameraNode = cameraNode
        self.targetNode = targetNode
        self.viewSize = viewSize
        self.mapSize = mapSize
    }
    
    func update() {
        // Auto zoom-in when viewport larger than map, so no black bars appear.
        let scaleToFitWidth = mapSize.width / max(viewSize.width, 1)
        let scaleToFitHeight = mapSize.height / max(viewSize.height, 1)
        let fittedScale = min(1.0, scaleToFitWidth, scaleToFitHeight)
        cameraNode.xScale = fittedScale
        cameraNode.yScale = fittedScale
        
        // Horizontal Smooth Follow
        let distanceX = targetNode.position.x - cameraNode.position.x
        cameraNode.position.x += distanceX * smoothing
        
        // Camera Bounds dengan kalkulasi skala zoom
        let visibleWidth = viewSize.width * cameraNode.xScale
        let visibleHeight = viewSize.height * cameraNode.yScale
        
        let cameraMinX = visibleWidth / 2
        let cameraMaxX = mapSize.width - (visibleWidth / 2)
        let cameraMinY = visibleHeight / 2
        let cameraMaxY = mapSize.height - (visibleHeight / 2)
        
        // Clamp X; jika layar lebih lebar dari map, pakai tengah map
        if cameraMinX >= cameraMaxX {
            cameraNode.position.x = mapSize.width / 2
        } else if cameraNode.position.x < cameraMinX {
            cameraNode.position.x = cameraMinX
        } else if cameraNode.position.x > cameraMaxX {
            cameraNode.position.x = cameraMaxX
        }
        
        // Clamp Y; ini hilangkan area hitam atas/bawah saat fullscreen
        if cameraMinY >= cameraMaxY {
            cameraNode.position.y = mapSize.height / 2
        } else if cameraNode.position.y < cameraMinY {
            cameraNode.position.y = cameraMinY
        } else if cameraNode.position.y > cameraMaxY {
            cameraNode.position.y = cameraMaxY
        }
    }
}
