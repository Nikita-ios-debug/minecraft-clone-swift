import SceneKit
import UIKit

final class ChunkRenderer {
    private let world: World

    private static let materialLock = NSLock()
    private static var materials: [BlockType: SCNMaterial] = [:]

    init(world: World) {
        self.world = world
    }

    private static func material(for type: BlockType) -> SCNMaterial {
        materialLock.lock()
        defer { materialLock.unlock() }
        if let existing = materials[type] {
            return existing
        }

        let material = SCNMaterial()
        material.diffuse.contents = type.generateTextureImage()
        material.diffuse.minificationFilter = .nearest
        material.diffuse.magnificationFilter = .nearest
        material.diffuse.wrapS = .clamp
        material.diffuse.wrapT = .clamp
        material.lightingModel = .lambert

        if type.isTransparent {
            material.isDoubleSided = true
            material.transparencyMode = .aOne
            material.writesToDepthBuffer = false
            material.readsFromDepthBuffer = true
        }

        materials[type] = material
        return material
    }

    func buildNode(for key: ChunkKey) -> SCNNode {
        let node = SCNNode()
        let blocks = world.blocksInChunk(key)
        var byType: [BlockType: [BlockPosition]] = [:]
        for (pos, type) in blocks {
            byType[type, default: []].append(pos)
        }

        for (type, positions) in byType {
            guard let geometry = buildGeometry(positions: positions, type: type) else { continue }
            geometry.materials = [ChunkRenderer.material(for: type)]
            let child = SCNNode(geometry: geometry)
            if type.isTransparent {
                child.renderingOrder = 10
            }
            node.addChildNode(child)
        }
        return node
    }

    private func buildGeometry(positions: [BlockPosition], type: BlockType) -> SCNGeometry? {
        var vertices: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var uvs: [CGPoint] = []
        var colors: [SCNVector4] = []
        var indices: [Int32] = []

        let h: Float = 0.5

        func addQuad(
            _ p0: SCNVector3, _ p1: SCNVector3, _ p2: SCNVector3, _ p3: SCNVector3,
            _ normal: SCNVector3, _ ao: Float
        ) {
            let base = Int32(vertices.count)
            vertices.append(contentsOf: [p0, p1, p2, p3])
            normals.append(contentsOf: [normal, normal, normal, normal])
            uvs.append(contentsOf: [
                CGPoint(x: 0, y: 1),
                CGPoint(x: 1, y: 1),
                CGPoint(x: 1, y: 0),
                CGPoint(x: 0, y: 0)
            ])
            let color = SCNVector4(x: ao, y: ao, z: ao, w: 1)
            colors.append(contentsOf: [color, color, color, color])
            indices.append(contentsOf: [base, base + 1, base + 2, base, base + 2, base + 3])
        }

        for p in positions {
            let cx = Float(p.x)
            let cy = Float(p.y)
            let cz = Float(p.z)

            if shouldRender(p.adding(1, 0, 0), type: type) {
                addQuad(
                    SCNVector3(x: cx + h, y: cy - h, z: cz - h),
                    SCNVector3(x: cx + h, y: cy - h, z: cz + h),
                    SCNVector3(x: cx + h, y: cy + h, z: cz + h),
                    SCNVector3(x: cx + h, y: cy + h, z: cz - h),
                    SCNVector3(x: 1, y: 0, z: 0), 1
                )
            }
            if shouldRender(p.adding(-1, 0, 0), type: type) {
                addQuad(
                    SCNVector3(x: cx - h, y: cy - h, z: cz + h),
                    SCNVector3(x: cx - h, y: cy - h, z: cz - h),
                    SCNVector3(x: cx - h, y: cy + h, z: cz - h),
                    SCNVector3(x: cx - h, y: cy + h, z: cz + h),
                    SCNVector3(x: -1, y: 0, z: 0), 1
                )
            }
            if shouldRender(p.adding(0, 1, 0), type: type) {
                addQuad(
                    SCNVector3(x: cx - h, y: cy + h, z: cz - h),
                    SCNVector3(x: cx - h, y: cy + h, z: cz + h),
                    SCNVector3(x: cx + h, y: cy + h, z: cz + h),
                    SCNVector3(x: cx + h, y: cy + h, z: cz - h),
                    SCNVector3(x: 0, y: 1, z: 0), 1
                )
            }
            if shouldRender(p.adding(0, -1, 0), type: type) {
                addQuad(
                    SCNVector3(x: cx - h, y: cy - h, z: cz + h),
                    SCNVector3(x: cx - h, y: cy - h, z: cz - h),
                    SCNVector3(x: cx + h, y: cy - h, z: cz - h),
                    SCNVector3(x: cx + h, y: cy - h, z: cz + h),
                    SCNVector3(x: 0, y: -1, z: 0), 0.7
                )
            }
            if shouldRender(p.adding(0, 0, 1), type: type) {
                addQuad(
                    SCNVector3(x: cx + h, y: cy - h, z: cz + h),
                    SCNVector3(x: cx - h, y: cy - h, z: cz + h),
                    SCNVector3(x: cx - h, y: cy + h, z: cz + h),
                    SCNVector3(x: cx + h, y: cy + h, z: cz + h),
                    SCNVector3(x: 0, y: 0, z: 1), 1
                )
            }
            if shouldRender(p.adding(0, 0, -1), type: type) {
                addQuad(
                    SCNVector3(x: cx - h, y: cy - h, z: cz - h),
                    SCNVector3(x: cx + h, y: cy - h, z: cz - h),
                    SCNVector3(x: cx + h, y: cy + h, z: cz - h),
                    SCNVector3(x: cx - h, y: cy + h, z: cz - h),
                    SCNVector3(x: 0, y: 0, z: -1), 1
                )
            }
        }

        guard !vertices.isEmpty else { return nil }

        let colorData = colors.withUnsafeBufferPointer { Data(buffer: $0) }
        let colorSource = SCNGeometrySource(
            data: colorData,
            semantic: .color,
            vectorCount: colors.count,
            usesFloatComponents: true,
            componentsPerVector: 4,
            bytesPerComponent: MemoryLayout<Float>.stride,
            dataOffset: 0,
            dataStride: MemoryLayout<SCNVector4>.stride
        )
        let sources = [
            SCNGeometrySource(vertices: vertices),
            SCNGeometrySource(normals: normals),
            SCNGeometrySource(textureCoordinates: uvs),
            colorSource
        ]
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        return SCNGeometry(sources: sources, elements: [element])
    }

    private func shouldRender(_ neighbor: BlockPosition, type: BlockType) -> Bool {
        let nt = world.getBlock(at: neighbor)
        if nt == .air { return true }
        if nt == .water { return type != .water }
        if nt == .glass { return type != .glass }
        if nt == .leaves { return type != .leaves }
        if nt == .tallGrass { return type != .tallGrass }
        return !nt.isTransparent
    }
}

final class ChunkBuilder {
    private let renderer: ChunkRenderer
    private let queue = DispatchQueue(label: "chunk.build", qos: .userInitiated)
    private let lock = NSLock()
    private var queued = Set<ChunkKey>()
    private var queueOrder: [ChunkKey] = []
    private var inFlight = Set<ChunkKey>()

    var onReady: ((ChunkKey, SCNNode) -> Void)?

    init(world: World) {
        renderer = ChunkRenderer(world: world)
    }

    func isPending(_ key: ChunkKey) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return queued.contains(key) || inFlight.contains(key)
    }

    func request(_ key: ChunkKey) {
        lock.lock()
        if !queued.contains(key) {
            queued.insert(key)
            queueOrder.append(key)
        }
        lock.unlock()
    }

    func processOne() {
        lock.lock()
        guard !queueOrder.isEmpty else {
            lock.unlock()
            return
        }
        let key = queueOrder.removeFirst()
        queued.remove(key)
        if inFlight.contains(key) {
            queueOrder.append(key)
            queued.insert(key)
            lock.unlock()
            return
        }
        inFlight.insert(key)
        lock.unlock()

        queue.async { [weak self] in
            guard let self = self else { return }
            let node = self.renderer.buildNode(for: key)
            DispatchQueue.main.async {
                self.lock.lock()
                self.inFlight.remove(key)
                self.lock.unlock()
                self.onReady?(key, node)
            }
        }
    }
}
