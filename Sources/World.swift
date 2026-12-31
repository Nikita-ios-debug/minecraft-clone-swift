import SceneKit

struct BlockPosition: Hashable, Codable {
    let x: Int
    let y: Int
    let z: Int

    func adding(_ dx: Int, _ dy: Int, _ dz: Int) -> BlockPosition {
        return BlockPosition(x: x + dx, y: y + dy, z: z + dz)
    }
}

struct ChunkKey: Hashable {
    let x: Int
    let z: Int
}

func floorDiv(_ a: Int, _ b: Int) -> Int {
    let q = a / b
    let r = a % b
    return (r != 0 && ((r < 0) != (b < 0))) ? q - 1 : q
}

final class World {
    let blockSize: CGFloat = 1.0
    let chunkSize = 16

    private var blocks: [BlockPosition: BlockType] = [:]
    private var modified: Set<BlockPosition> = []
    private let lock = NSLock()

    var modifiedBlocks: [BlockPosition] {
        lock.lock()
        defer { lock.unlock() }
        return Array(modified)
    }

    func chunkKey(for pos: BlockPosition) -> ChunkKey {
        return ChunkKey(x: floorDiv(pos.x, chunkSize), z: floorDiv(pos.z, chunkSize))
    }

    func getBlock(at pos: BlockPosition) -> BlockType {
        lock.lock()
        defer { lock.unlock() }
        return blocks[pos] ?? .air
    }

    func setBlock(_ type: BlockType, at pos: BlockPosition, markModified: Bool = true) {
        lock.lock()
        if type == .air {
            blocks.removeValue(forKey: pos)
        } else {
            blocks[pos] = type
        }
        if markModified {
            modified.insert(pos)
        }
        lock.unlock()
    }

    func isSolid(at pos: BlockPosition) -> Bool {
        return getBlock(at: pos).isSolid
    }

    func blocksInChunk(_ key: ChunkKey) -> [(BlockPosition, BlockType)] {
        let minX = key.x * chunkSize
        let minZ = key.z * chunkSize
        let maxX = minX + chunkSize
        let maxZ = minZ + chunkSize
        lock.lock()
        defer { lock.unlock() }
        return blocks.compactMap { entry in
            let p = entry.key
            if p.x >= minX && p.x < maxX && p.z >= minZ && p.z < maxZ {
                return (p, entry.value)
            }
            return nil
        }
    }
}
