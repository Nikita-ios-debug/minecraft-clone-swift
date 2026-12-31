import Foundation

final class WorldGenerator {
    let seed: Int
    let biomeMapper: BiomeMapper

    private let terrainNoise: PerlinNoise
    private let detailNoise: PerlinNoise
    private let treeNoise: PerlinNoise
    private let caveNoiseA: PerlinNoise
    private let caveNoiseB: PerlinNoise
    private let oreNoise: PerlinNoise
    private let structureNoise: PerlinNoise
    private var heightCache: [Int64: Int] = [:]

    init(seed: Int) {
        self.seed = seed
        biomeMapper = BiomeMapper(seed: seed)
        terrainNoise = PerlinNoise(seed: seed &+ 10)
        detailNoise = PerlinNoise(seed: seed &+ 30)
        treeNoise = PerlinNoise(seed: seed &+ 40)
        caveNoiseA = PerlinNoise(seed: seed &+ 50)
        caveNoiseB = PerlinNoise(seed: seed &+ 60)
        oreNoise = PerlinNoise(seed: seed &+ 80)
        structureNoise = PerlinNoise(seed: seed &+ 90)
    }

    private func heightKey(x: Int, z: Int) -> Int64 {
        let high = UInt64(UInt32(bitPattern: Int32(x))) << 32
        let low = UInt64(UInt32(bitPattern: Int32(z)))
        return Int64(bitPattern: high | low)
    }

    func surfaceHeight(x: Int, z: Int) -> Int {
        let key = heightKey(x: x, z: z)
        if let cached = heightCache[key] {
            return cached
        }

        let b = biomeMapper.biome(at: x, z: z)
        let s = 0.015
        let n = terrainNoise.fbm(x: Double(x) * s, y: Double(z) * s, octaves: 5)
        let d = detailNoise.noise(x: Double(x) * 0.08, y: Double(z) * 0.08) * 3

        let mountainFactor: Double
        switch b {
        case .mountains:
            mountainFactor = pow(max(0, min(1, n * 1.5 + 0.5)), 1.5)
        case .plains:
            mountainFactor = 0.15
        case .forest:
            mountainFactor = 0.15
        case .desert:
            mountainFactor = 0.10
        case .tundra:
            mountainFactor = 0.20
        case .ocean:
            mountainFactor = 0.0
        }

        let height = Double(b.baseHeight) + n * 8.0 * (0.5 + mountainFactor * 2.0) + d
        let result = max(0, Int(height))
        heightCache[key] = result
        return result
    }

    func generateBlock(at pos: BlockPosition) -> BlockType {
        let b = biomeMapper.biome(at: pos.x, z: pos.z)
        let h = surfaceHeight(x: pos.x, z: pos.z)

        if pos.y > h {
            if b == .ocean && pos.y <= 0 {
                return .water
            }
            return .air
        }

        if pos.y == h {
            switch b {
            case .ocean:
                return .sand
            case .desert:
                return .sand
            case .mountains:
                return h > 22 ? .snow : .stone
            case .tundra:
                return h > 15 ? .snow : .dirt
            case .plains, .forest:
                return .grass
            }
        }

        if pos.y > h - 4 {
            switch b {
            case .mountains:
                return .stone
            default:
                return .dirt
            }
        }

        if pos.y > 1 && pos.y < h - 4 {
            let worm = caveNoiseA.noise3D(x: Double(pos.x) * 0.05, y: Double(pos.y) * 0.08, z: Double(pos.z) * 0.05)
            let room = caveNoiseB.noise3D(x: Double(pos.x) * 0.08, y: Double(pos.y) * 0.08, z: Double(pos.z) * 0.08)
            if worm > 0.35 || room > 0.55 {
                return .air
            }
        }

        if pos.y < h - 3 {
            let ore = oreNoise.noise3D(x: Double(pos.x) * 0.3, y: Double(pos.y) * 0.3, z: Double(pos.z) * 0.3)
            if ore > 0.6 {
                if pos.y < 4 && ore > 0.85 { return .diamond }
                if pos.y < 8 && ore > 0.80 { return .gold }
                if pos.y < 14 && ore > 0.75 { return .iron }
                if pos.y < 20 && ore > 0.70 { return .coal }
                return .stone
            }
        }

        return .stone
    }

    func shouldGenerateTree(x: Int, z: Int) -> Bool {
        let b = biomeMapper.biome(at: x, z: z)
        if b.treeDensity == 0.0 { return false }
        return treeNoise.noise(x: Double(x) * 0.25, y: Double(z) * 0.25) > (1.0 - b.treeDensity * 10)
    }

    func buildTree(x: Int, baseY: Int, z: Int, world: World, biome: Biome) {
        let h: Int
        switch biome {
        case .forest: h = Int.random(in: 5...8)
        case .plains: h = Int.random(in: 4...6)
        case .tundra: h = Int.random(in: 3...5)
        default: h = Int.random(in: 4...7)
        }

        for dy in 0..<h {
            let p = BlockPosition(x: x, y: baseY + dy, z: z)
            if world.getBlock(at: p) == .air {
                world.setBlock(.wood, at: p, markModified: false)
            }
        }

        let topY = baseY + h
        let crownRadius: Int
        switch biome {
        case .tundra: crownRadius = 1
        case .forest: crownRadius = 3
        default: crownRadius = 2
        }

        for dx in -crownRadius...crownRadius {
            for dz in -crownRadius...crownRadius {
                for dy in -1...crownRadius {
                    let dist = dx * dx + dz * dz + dy * dy
                    if dist > crownRadius * crownRadius + 1 { continue }
                    let p = BlockPosition(x: x + dx, y: topY + dy, z: z + dz)
                    if world.getBlock(at: p) == .air {
                        let noise = treeNoise.noise(x: Double(x + dx) * 0.5, y: Double(z + dz) * 0.5)
                        if noise > -0.6 {
                            world.setBlock(.leaves, at: p, markModified: false)
                        }
                    }
                }
            }
        }
    }

    func generateChunk(key: ChunkKey, into world: World) {
        let minX = key.x * world.chunkSize
        let minZ = key.z * world.chunkSize

        for x in minX..<(minX + world.chunkSize) {
            for z in minZ..<(minZ + world.chunkSize) {
                let h = surfaceHeight(x: x, z: z)
                let b = biomeMapper.biome(at: x, z: z)

                for y in 0...max(h, 0) {
                    let blk = generateBlock(at: BlockPosition(x: x, y: y, z: z))
                    if blk != .air {
                        world.setBlock(blk, at: BlockPosition(x: x, y: y, z: z), markModified: false)
                    }
                }

                if b == .ocean {
                    let lower = max(h + 1, 0)
                    if lower <= 0 {
                        for y in lower...0 {
                            world.setBlock(.water, at: BlockPosition(x: x, y: y, z: z), markModified: false)
                        }
                    }
                }

                if b == .mountains && h > 22 {
                    world.setBlock(.snow, at: BlockPosition(x: x, y: h + 1, z: z), markModified: false)
                }
                if b == .tundra && h > 15 {
                    world.setBlock(.snow, at: BlockPosition(x: x, y: h + 1, z: z), markModified: false)
                }

                if shouldGenerateTree(x: x, z: z) {
                    if b != .ocean && b != .desert {
                        buildTree(x: x, baseY: h + 1, z: z, world: world, biome: b)
                    }
                }

                if (b == .plains || b == .forest) && h > 1 {
                    let decorNoise = detailNoise.noise(x: Double(x) * 0.5, y: Double(z) * 0.5)
                    if decorNoise > 0.5 {
                        let p = BlockPosition(x: x, y: h + 1, z: z)
                        if world.getBlock(at: p) == .air {
                            world.setBlock(.tallGrass, at: p, markModified: false)
                        }
                    }
                }
            }
        }

        generateStructures(key: key, world: world)
    }

    private func generateStructures(key: ChunkKey, world: World) {
        let centerX = key.x * 16 + 8
        let centerZ = key.z * 16 + 8
        let structNoise = structureNoise.noise(x: Double(centerX) * 0.005, y: Double(centerZ) * 0.005)
        let biome = biomeMapper.biome(at: centerX, z: centerZ)

        if structNoise > 0.65 && (biome == .plains || biome == .forest) {
            generateVillage(cx: centerX, cz: centerZ, world: world)
        } else if structNoise > 0.70 && biome == .desert {
            generateDesertTemple(cx: centerX, cz: centerZ, world: world)
        } else if structNoise > 0.55 && structNoise < 0.62 && biome == .mountains {
            generateMine(cx: centerX, cz: centerZ, world: world)
        }
    }

    private func generateVillage(cx: Int, cz: Int, world: World) {
        let baseH = surfaceHeight(x: cx, z: cz)
        if baseH < 1 { return }
        let houseCount = Int.random(in: 3...5)
        for i in 0..<houseCount {
            let angle = Double(i) * (2.0 * Double.pi / Double(houseCount))
            let hx = cx + Int(cos(angle) * 6)
            let hz = cz + Int(sin(angle) * 6)
            let h = surfaceHeight(x: hx, z: hz)
            if h < 1 { continue }
            buildHouse(x: hx, baseY: h, z: hz, world: world)
        }
        buildWell(x: cx, baseY: baseH, z: cz, world: world)
    }

    private func buildHouse(x: Int, baseY: Int, z: Int, world: World) {
        for dx in 0..<4 {
            for dz in 0..<4 {
                for dy in 0..<3 {
                    if dx == 0 || dx == 3 || dz == 0 || dz == 3 {
                        world.setBlock(.wood, at: BlockPosition(x: x + dx, y: baseY + dy, z: z + dz), markModified: false)
                    }
                }
            }
        }
        world.setBlock(.air, at: BlockPosition(x: x + 1, y: baseY, z: z), markModified: false)
        world.setBlock(.air, at: BlockPosition(x: x + 1, y: baseY + 1, z: z), markModified: false)

        for dx in -1...4 {
            for dz in -1...4 {
                world.setBlock(.brick, at: BlockPosition(x: x + dx, y: baseY + 3, z: z + dz), markModified: false)
            }
        }
        for dx in 0...3 {
            for dz in 0...3 {
                world.setBlock(.brick, at: BlockPosition(x: x + dx, y: baseY + 4, z: z + dz), markModified: false)
            }
        }
        world.setBlock(.brick, at: BlockPosition(x: x + 1, y: baseY + 5, z: z + 1), markModified: false)
        world.setBlock(.brick, at: BlockPosition(x: x + 2, y: baseY + 5, z: z + 1), markModified: false)
        world.setBlock(.brick, at: BlockPosition(x: x + 1, y: baseY + 5, z: z + 2), markModified: false)
        world.setBlock(.brick, at: BlockPosition(x: x + 2, y: baseY + 5, z: z + 2), markModified: false)

        world.setBlock(.glass, at: BlockPosition(x: x + 2, y: baseY + 1, z: z + 1), markModified: false)
    }

    private func buildWell(x: Int, baseY: Int, z: Int, world: World) {
        for dx in -1...1 {
            for dz in -1...1 {
                for dy in -2...0 {
                    let p = BlockPosition(x: x + dx, y: baseY + dy, z: z + dz)
                    if dx == 0 && dz == 0 {
                        world.setBlock(.water, at: p, markModified: false)
                    } else {
                        world.setBlock(.stone, at: p, markModified: false)
                    }
                }
            }
        }
        for dx in -1...1 {
            for dz in -1...1 {
                if abs(dx) + abs(dz) == 2 {
                    world.setBlock(.wood, at: BlockPosition(x: x + dx, y: baseY + 2, z: z + dz), markModified: false)
                }
            }
        }
    }

    private func generateDesertTemple(cx: Int, cz: Int, world: World) {
        let baseH = surfaceHeight(x: cx, z: cz)
        if baseH < 1 { return }
        let size = 7
        for layer in 0..<4 {
            let half = (size - layer * 2) / 2
            for dx in -half...half {
                for dz in -half...half {
                    world.setBlock(.sandstone, at: BlockPosition(x: cx + dx, y: baseH + layer, z: cz + dz), markModified: false)
                }
            }
        }
        world.setBlock(.air, at: BlockPosition(x: cx, y: baseH, z: cz), markModified: false)
        world.setBlock(.air, at: BlockPosition(x: cx, y: baseH + 1, z: cz), markModified: false)
        world.setBlock(.gold, at: BlockPosition(x: cx, y: baseH + 2, z: cz), markModified: false)
    }

    private func generateMine(cx: Int, cz: Int, world: World) {
        let baseH = surfaceHeight(x: cx, z: cz)
        for dx in -3...3 {
            for dy in 0...2 {
                for dz in -3...3 {
                    let y = baseH - 5 - dy
                    if y < 1 { continue }
                    if dx == -3 || dx == 3 || dz == -3 || dz == 3 {
                        if dy == 0 {
                            world.setBlock(.wood, at: BlockPosition(x: cx + dx, y: y, z: cz + dz), markModified: false)
                        }
                    } else {
                        world.setBlock(.air, at: BlockPosition(x: cx + dx, y: y, z: cz + dz), markModified: false)
                    }
                }
            }
        }
        for dx in stride(from: -3, through: 3, by: 3) {
            for dz in stride(from: -3, through: 3, by: 3) {
                for dy in 0...2 {
                    world.setBlock(.wood, at: BlockPosition(x: cx + dx, y: baseH - 5 - dy, z: cz + dz), markModified: false)
                }
            }
        }
        for dx in -2...2 {
            for dz in -2...2 {
                if dx == 0 && dz == 0 { continue }
                let y = baseH - 6
                let p = BlockPosition(x: cx + dx, y: y, z: cz + dz)
                if world.getBlock(at: p) == .stone {
                    world.setBlock(.iron, at: p, markModified: false)
                }
            }
        }
    }
}
