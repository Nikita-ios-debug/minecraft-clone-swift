import SceneKit

final class Player {
    let node = SCNNode()
    let cameraNode = SCNNode()

    var x: Float = 0
    var y: Float = 20
    var z: Float = 0
    var vx: Float = 0
    var vy: Float = 0
    var vz: Float = 0
    var yaw: Float = 0
    var pitch: Float = 0
    var isGrounded = false
    var inWater = false

    private let walkSpeed: Float = 5
    private let runSpeed: Float = 8
    private let swimSpeed: Float = 3
    private let jumpForce: Float = 9
    private let gravity: Float = -25
    private let waterGravity: Float = -5

    init() {
        let camera = SCNCamera()
        camera.zNear = 0.1
        camera.zFar = 150
        camera.fieldOfView = 75
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(x: 0, y: 0.7, z: 0)
        node.addChildNode(cameraNode)
        syncNode()
    }

    func spawn(px: Float, py: Float, pz: Float) {
        x = px
        y = py
        z = pz
        vx = 0
        vy = 0
        vz = 0
        syncNode()
    }

    func rotate(dYaw: Float, dPitch: Float) {
        yaw -= dYaw
        pitch = max(-1.4, min(1.4, pitch - dPitch))
        syncNode()
    }

    func move(dirX: Float, dirZ: Float, run: Bool) {
        let speed: Float
        if inWater {
            speed = swimSpeed
        } else if run {
            speed = runSpeed
        } else {
            speed = walkSpeed
        }

        let fwdX = -sin(yaw)
        let fwdZ = -cos(yaw)
        let rgtX = cos(yaw)
        let rgtZ = -sin(yaw)
        var mvX: Float = 0
        var mvZ: Float = 0
        if dirZ < 0 {
            mvX += fwdX
            mvZ += fwdZ
        }
        if dirZ > 0 {
            mvX -= fwdX
            mvZ -= fwdZ
        }
        if dirX > 0 {
            mvX += rgtX
            mvZ += rgtZ
        }
        if dirX < 0 {
            mvX -= rgtX
            mvZ -= rgtZ
        }

        let len = sqrt(mvX * mvX + mvZ * mvZ)
        if len > 0 {
            mvX /= len
            mvZ /= len
        }

        let targetVX = mvX * speed
        let targetVZ = mvZ * speed
        vx += (targetVX - vx) * 0.25
        vz += (targetVZ - vz) * 0.25
    }

    func jump() {
        if inWater {
            vy = 4
        } else if isGrounded {
            vy = jumpForce
            isGrounded = false
        }
    }

    func forwardVector() -> SCNVector3 {
        let cp = cos(pitch)
        return SCNVector3(x: -sin(yaw) * cp, y: sin(pitch), z: -cos(yaw) * cp)
    }

    func eyePos() -> SCNVector3 {
        return SCNVector3(x: x, y: y + 0.7, z: z)
    }

    func gravityStep(dt: Float) {
        vy += (inWater ? waterGravity : gravity) * dt
        if inWater {
            vy *= 0.9
        }
    }

    func syncNode() {
        node.position = SCNVector3(x: x, y: y, z: z)
        node.eulerAngles.y = yaw
        cameraNode.eulerAngles.x = pitch
    }
}
