import Foundation

enum Biome: Int, Codable, CaseIterable {
    case plains
    case forest
    case desert
    case mountains
    case tundra
    case ocean

    var displayName: String {
        switch self {
        case .plains: return "Равнины"
        case .forest: return "Лес"
        case .desert: return "Пустыня"
        case .mountains: return "Горы"
        case .tundra: return "Тундра"
        case .ocean: return "Океан"
        }
    }

    var baseHeight: Int {
        switch self {
        case .plains: return 4
        case .forest: return 5
        case .desert: return 4
        case .mountains: return 12
        case .tundra: return 3
        case .ocean: return -2
        }
    }

    var treeDensity: Double {
        switch self {
        case .plains: return 0.005
        case .forest: return 0.030
        case .desert: return 0.0
        case .mountains: return 0.002
        case .tundra: return 0.001
        case .ocean: return 0.0
        }
    }

    func surfaceBlock() -> BlockType {
        switch self {
        case .plains, .forest: return .grass
        case .desert: return .sand
        case .mountains: return .stone
        case .tundra: return .dirt
        case .ocean: return .sand
        }
    }

    func subSurfaceBlock() -> BlockType {
        switch self {
        case .plains, .forest: return .dirt
        case .desert: return .sand
        case .mountains: return .stone
        case .tundra: return .dirt
        case .ocean: return .sand
        }
    }
}

final class BiomeMapper {
    private let tempNoise: PerlinNoise
    private let humNoise: PerlinNoise
    private let heightNoise: PerlinNoise

    init(seed: Int) {
        tempNoise = PerlinNoise(seed: seed &+ 1)
        humNoise = PerlinNoise(seed: seed &+ 2)
        heightNoise = PerlinNoise(seed: seed &+ 3)
    }

    func biome(at x: Int, z: Int) -> Biome {
        let s = 0.008
        let t = tempNoise.fbm(x: Double(x) * s, y: Double(z) * s, octaves: 3)
        let h = humNoise.fbm(x: Double(x) * s, y: Double(z) * s, octaves: 3)
        let hf = heightNoise.fbm(x: Double(x) * s * 1.5, y: Double(z) * s * 1.5, octaves: 3)

        if hf > 0.45 { return .mountains }
        if hf < -0.35 { return .ocean }
        if t < -0.3 { return .tundra }
        if t > 0.35 && h < -0.1 { return .desert }
        if h > 0.15 { return .forest }
        return .plains
    }
}
