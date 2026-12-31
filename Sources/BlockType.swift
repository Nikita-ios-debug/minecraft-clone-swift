import UIKit

private final class JavaRandom {
    private var seed: UInt64

    init(_ seed: Int64) {
        self.seed = (UInt64(bitPattern: seed) ^ 0x5DEECE66D) & 0xFFFFFFFFFFFF
    }

    private func nextBits(_ bits: Int) -> UInt32 {
        seed = (seed &* 0x5DEECE66D &+ 0xB) & 0xFFFFFFFFFFFF
        return UInt32(seed >> (48 - bits))
    }

    func nextFloat() -> Float {
        return Float(nextBits(24)) / Float(1 << 24)
    }

    func nextInt(_ bound: Int) -> Int {
        guard bound > 0 else { return 0 }
        if (bound & -bound) == bound {
            return Int((Int64(bound) * Int64(nextBits(31))) >> 31)
        }
        var bits = 0
        var value = 0
        repeat {
            bits = Int(nextBits(31))
            value = bits % bound
        } while bits - value + (bound - 1) < 0
        return value
    }

    func nextBoolean() -> Bool {
        return nextBits(1) != 0
    }
}

private func makeColor(r: Int, g: Int, b: Int, a: Int = 255) -> UInt32 {
    let alpha = UInt32(max(0, min(255, a)))
    let red = UInt32(max(0, min(255, r)))
    let green = UInt32(max(0, min(255, g)))
    let blue = UInt32(max(0, min(255, b)))
    return (alpha << 24) | (red << 16) | (green << 8) | blue
}

private func colorComponents(_ color: UInt32) -> (r: Int, g: Int, b: Int, a: Int) {
    return (
        Int((color >> 16) & 0xFF),
        Int((color >> 8) & 0xFF),
        Int(color & 0xFF),
        Int((color >> 24) & 0xFF)
    )
}

private func clampByte(_ value: Int) -> Int {
    return max(0, min(255, value))
}

enum BlockType: Int, Codable, CaseIterable {
    case air = 0
    case grass
    case dirt
    case stone
    case wood
    case leaves
    case sand
    case water
    case glass
    case brick
    case snow
    case coal
    case iron
    case gold
    case diamond
    case sandstone
    case tallGrass

    var id: Int { rawValue }

    var displayName: String {
        switch self {
        case .air: return "Воздух"
        case .grass: return "Трава"
        case .dirt: return "Земля"
        case .stone: return "Камень"
        case .wood: return "Дерево"
        case .leaves: return "Листва"
        case .sand: return "Песок"
        case .water: return "Вода"
        case .glass: return "Стекло"
        case .brick: return "Кирпич"
        case .snow: return "Снег"
        case .coal: return "Уголь"
        case .iron: return "Железо"
        case .gold: return "Золото"
        case .diamond: return "Алмаз"
        case .sandstone: return "Песчаник"
        case .tallGrass: return "Трава высокая"
        }
    }

    var isSolid: Bool {
        return self != .air && self != .water && self != .tallGrass
    }

    var isTransparent: Bool {
        return self == .air || self == .water || self == .glass ||
            self == .leaves || self == .tallGrass
    }

    private var baseRGBA: (r: Int, g: Int, b: Int, a: Int) {
        switch self {
        case .air: return (0, 0, 0, 0)
        case .grass: return (76, 175, 80, 255)
        case .dirt: return (121, 85, 56, 255)
        case .stone: return (130, 130, 135, 255)
        case .wood: return (109, 76, 45, 255)
        case .leaves: return (56, 142, 60, 255)
        case .sand: return (238, 224, 170, 255)
        case .water: return (64, 140, 235, 200)
        case .glass: return (200, 235, 255, 90)
        case .brick: return (178, 76, 62, 255)
        case .snow: return (245, 250, 255, 255)
        case .coal: return (40, 40, 40, 255)
        case .iron: return (210, 175, 150, 255)
        case .gold: return (250, 210, 70, 255)
        case .diamond: return (90, 230, 240, 255)
        case .sandstone: return (220, 205, 150, 255)
        case .tallGrass: return (90, 190, 70, 255)
        }
    }

    func baseColor() -> UIColor {
        let c = baseRGBA
        return UIColor(
            red: CGFloat(c.r) / 255.0,
            green: CGFloat(c.g) / 255.0,
            blue: CGFloat(c.b) / 255.0,
            alpha: CGFloat(c.a) / 255.0
        )
    }

    static func fromId(_ id: Int) -> BlockType {
        return BlockType(rawValue: id) ?? .air
    }

    func generateTextureImage() -> UIImage {
        if self == .air { return UIImage() }

        let size = 64
        var pixels = [UInt32](repeating: 0, count: size * size)
        let base = baseRGBA
        let rnd = JavaRandom(Int64(id) * 987654321)

        for y in 0..<size {
            for x in 0..<size {
                let n1 = (rnd.nextFloat() - 0.5) * 0.28
                let n2 = Float(sin(Double(x) * 0.4 + Double(y) * 0.3) * 0.08)
                let n = n1 + n2
                let r = clampByte(Int(Float(base.r) * (1 + n)))
                let g = clampByte(Int(Float(base.g) * (1 + n)))
                let b = clampByte(Int(Float(base.b) * (1 + n)))
                pixels[y * size + x] = makeColor(r: r, g: g, b: b, a: base.a)
            }
        }

        func put(_ x: Int, _ y: Int, _ color: UInt32) {
            if x >= 0 && x < size && y >= 0 && y < size {
                pixels[y * size + x] = color
            }
        }

        switch self {
        case .grass:
            for y in 0..<size {
                for x in 0..<size {
                    if Float(y) > Float(size) * 0.65 {
                        let dirt = colorComponents(makeColor(r: 121, g: 85, b: 56))
                        let n = (rnd.nextFloat() - 0.5) * 0.3
                        put(x, y, makeColor(
                            r: clampByte(Int(Float(dirt.r) * (1 + n))),
                            g: clampByte(Int(Float(dirt.g) * (1 + n))),
                            b: clampByte(Int(Float(dirt.b) * (1 + n)))
                        ))
                    } else if Float(y) > Float(size) * 0.55 {
                        if rnd.nextFloat() > 0.5 {
                            put(x, y, makeColor(r: 60, g: 140, b: 60))
                        }
                    } else {
                        if rnd.nextFloat() > 0.85 {
                            put(x, y, makeColor(r: 110, g: 200, b: 90))
                        } else if rnd.nextFloat() > 0.9 {
                            put(x, y, makeColor(r: 40, g: 100, b: 40))
                        }
                    }
                }
            }

        case .dirt:
            for _ in 0..<200 {
                let x = rnd.nextInt(size)
                let y = rnd.nextInt(size)
                put(x, y, rnd.nextBoolean() ? makeColor(r: 80, g: 55, b: 35) : makeColor(r: 150, g: 110, b: 75))
            }

        case .stone:
            for _ in 0..<5 {
                var x = rnd.nextInt(size)
                var y = rnd.nextInt(size)
                for _ in 0..<15 {
                    put(x, y, makeColor(r: 90, g: 90, b: 95))
                    x += rnd.nextInt(3) - 1
                    y += rnd.nextInt(3) - 1
                }
            }
            for _ in 0..<100 {
                let x = rnd.nextInt(size)
                let y = rnd.nextInt(size)
                put(x, y, makeColor(r: 170, g: 170, b: 175))
            }

        case .wood:
            for y in 0..<size {
                for x in 0..<size {
                    if x % 8 == 2 || x % 8 == 6 {
                        put(x, y, makeColor(r: 60, g: 40, b: 20))
                    } else if x % 8 == 0 {
                        put(x, y, makeColor(r: 140, g: 100, b: 65))
                    }
                }
            }
            for _ in 0..<3 {
                let cx = rnd.nextInt(size)
                let cy = rnd.nextInt(size)
                for dx in -2...2 {
                    for dy in -2...2 {
                        if dx * dx + dy * dy <= 4 {
                            put(cx + dx, cy + dy, makeColor(r: 50, g: 30, b: 15))
                        }
                    }
                }
            }

        case .leaves:
            for _ in 0..<400 {
                let x = rnd.nextInt(size)
                let y = rnd.nextInt(size)
                let color: UInt32
                switch rnd.nextInt(4) {
                case 0: color = makeColor(r: 30, g: 90, b: 30)
                case 1: color = makeColor(r: 80, g: 160, b: 70)
                case 2: color = makeColor(r: 40, g: 110, b: 40)
                default: color = makeColor(r: 100, g: 180, b: 80)
                }
                put(x, y, color)
            }
            for _ in 0..<50 {
                let x = rnd.nextInt(size)
                let y = rnd.nextInt(size)
                put(x, y, makeColor(r: 0, g: 0, b: 0, a: 0))
            }

        case .sand:
            for _ in 0..<600 {
                let x = rnd.nextInt(size)
                let y = rnd.nextInt(size)
                put(x, y, rnd.nextBoolean() ? makeColor(r: 255, g: 240, b: 190) : makeColor(r: 210, g: 195, b: 145))
            }

        case .water:
            for y in 0..<size {
                for x in 0..<size {
                    let wave = Float(sin(Double(x) * 0.3 + Double(y) * 0.5) * 0.15 + cos(Double(x) * 0.2 - Double(y) * 0.4) * 0.1)
                    put(x, y, makeColor(
                        r: clampByte(Int(Float(64) + 100 * wave)),
                        g: clampByte(Int(Float(140) + 100 * wave)),
                        b: clampByte(Int(Float(235) + 50 * wave)),
                        a: 200
                    ))
                }
            }
            for _ in 0..<30 {
                let x = rnd.nextInt(size)
                let y = rnd.nextInt(size)
                put(x, y, makeColor(r: 200, g: 230, b: 255, a: 255))
            }

        case .glass:
            for y in 0..<size {
                for x in 0..<size {
                    if x == 0 || y == 0 || x == size - 1 || y == size - 1 {
                        put(x, y, makeColor(r: 150, g: 220, b: 240, a: 255))
                    } else if (x + y) % 16 == 0 {
                        put(x, y, makeColor(r: 220, g: 245, b: 255, a: 120))
                    } else {
                        put(x, y, makeColor(r: 180, g: 230, b: 255, a: 60))
                    }
                }
            }

        case .brick:
            for y in 0..<size {
                for x in 0..<size {
                    if y % 16 == 0 {
                        put(x, y, makeColor(r: 90, g: 40, b: 30))
                    } else if (x + (y / 16) * 16) % 32 == 0 {
                        put(x, y, makeColor(r: 90, g: 40, b: 30))
                    }
                }
            }

        case .snow:
            for _ in 0..<100 {
                let x = rnd.nextInt(size)
                let y = rnd.nextInt(size)
                put(x, y, makeColor(r: 255, g: 255, b: 255))
            }
            for _ in 0..<50 {
                let x = rnd.nextInt(size)
                let y = rnd.nextInt(size)
                put(x, y, makeColor(r: 200, g: 220, b: 240))
            }

        case .coal, .iron, .gold, .diamond:
            let colors: [UInt32]
            switch self {
            case .coal: colors = [makeColor(r: 30, g: 30, b: 30), makeColor(r: 60, g: 60, b: 60)]
            case .iron: colors = [makeColor(r: 180, g: 140, b: 120), makeColor(r: 240, g: 220, b: 200)]
            case .gold: colors = [makeColor(r: 200, g: 160, b: 40), makeColor(r: 255, g: 240, b: 150)]
            default: colors = [makeColor(r: 60, g: 200, b: 210), makeColor(r: 200, g: 255, b: 255)]
            }
            for _ in 0..<15 {
                let cx = rnd.nextInt(size)
                let cy = rnd.nextInt(size)
                let radius = 2 + rnd.nextInt(2)
                for dx in -radius...radius {
                    for dy in -radius...radius {
                        if dx * dx + dy * dy <= radius * radius {
                            put(cx + dx, cy + dy, colors[rnd.nextInt(colors.count)])
                        }
                    }
                }
            }

        case .sandstone:
            for y in 0..<size {
                for x in 0..<size {
                    if y % 8 == 0 {
                        put(x, y, makeColor(r: 190, g: 175, b: 130))
                    } else if y % 8 == 4 {
                        put(x, y, makeColor(r: 240, g: 225, b: 180))
                    }
                }
            }

        case .tallGrass:
            for y in 0..<size {
                for x in 0..<size {
                    let mod = x % 6
                    let isBlade = (mod == 1 || mod == 2) && y > 6
                    let isTip = (mod == 1 || mod == 2) && y >= 6 && y <= 10
                    if isTip {
                        put(x, y, makeColor(r: 110, g: 210, b: 90))
                    } else if isBlade {
                        put(x, y, makeColor(r: 70, g: 170, b: 60))
                    } else {
                        put(x, y, makeColor(r: 0, g: 0, b: 0, a: 0))
                    }
                }
            }

        case .air:
            break
        }

        var bytes = [UInt8](repeating: 0, count: size * size * 4)
        for i in 0..<(size * size) {
            let color = pixels[i]
            bytes[i * 4] = UInt8((color >> 16) & 0xFF)
            bytes[i * 4 + 1] = UInt8((color >> 8) & 0xFF)
            bytes[i * 4 + 2] = UInt8(color & 0xFF)
            bytes[i * 4 + 3] = UInt8((color >> 24) & 0xFF)
        }

        return BlockType.makeImage(bytes: bytes, size: size)
    }

    private static func makeImage(bytes: [UInt8], size: Int) -> UIImage {
        let data = Data(bytes)
        guard let provider = CGDataProvider(data: data as CFData) else { return UIImage() }
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue)
        guard let cgImage = CGImage(
            width: size,
            height: size,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: size * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: bitmapInfo,
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        ) else {
            return UIImage()
        }
        return UIImage(cgImage: cgImage, scale: 1, orientation: .up)
    }
}
