import Foundation

final class PerlinNoise {
    private let p: [Int]

    init(seed: Int = 0) {
        var arr = Array(0..<256)
        var state = UInt64(UInt32(bitPattern: Int32(seed))) & 0xFFFFFFFF
        state = (state + 0x9E3779B97F4A7C15) & 0xFFFFFFFF

        func next() -> UInt64 {
            state = (state &* 6364136223846793005 &+ 1442695040888963407) & 0xFFFFFFFFFFFF
            return state
        }

        for i in stride(from: 255, through: 1, by: -1) {
            let j = Int(next() % UInt64(i + 1))
            let t = arr[i]
            arr[i] = arr[j]
            arr[j] = t
        }
        p = (0..<512).map { arr[$0 % 256] }
    }

    func noise(x: Double, y: Double) -> Double {
        let xi = Int(floor(x)) & 255
        let yi = Int(floor(y)) & 255
        let xf = x - floor(x)
        let yf = y - floor(y)
        let u = fade(xf)
        let v = fade(yf)
        let aa = p[p[xi] + yi]
        let ab = p[p[xi] + yi + 1]
        let ba = p[p[xi + 1] + yi]
        let bb = p[p[xi + 1] + yi + 1]
        let x1 = lerp(grad(aa, xf, yf), grad(ba, xf - 1, yf), u)
        let x2 = lerp(grad(ab, xf, yf - 1), grad(bb, xf - 1, yf - 1), u)
        return lerp(x1, x2, v)
    }

    func noise3D(x: Double, y: Double, z: Double) -> Double {
        let xi = Int(floor(x)) & 255
        let yi = Int(floor(y)) & 255
        let zi = Int(floor(z)) & 255
        let xf = x - floor(x)
        let yf = y - floor(y)
        let zf = z - floor(z)
        let u = fade(xf)
        let v = fade(yf)
        let w = fade(zf)
        let aaa = p[p[p[xi] + yi] + zi]
        let aba = p[p[p[xi] + yi + 1] + zi]
        let aab = p[p[p[xi] + yi] + zi + 1]
        let abb = p[p[p[xi] + yi + 1] + zi + 1]
        let baa = p[p[p[xi + 1] + yi] + zi]
        let bba = p[p[p[xi + 1] + yi + 1] + zi]
        let bab = p[p[p[xi + 1] + yi] + zi + 1]
        let bbb = p[p[p[xi + 1] + yi + 1] + zi + 1]
        let y1 = lerp(
            lerp(grad3(aaa, xf, yf, zf), grad3(baa, xf - 1, yf, zf), u),
            lerp(grad3(aba, xf, yf - 1, zf), grad3(bba, xf - 1, yf - 1, zf), u),
            v
        )
        let y2 = lerp(
            lerp(grad3(aab, xf, yf, zf - 1), grad3(bab, xf - 1, yf, zf - 1), u),
            lerp(grad3(abb, xf, yf - 1, zf - 1), grad3(bbb, xf - 1, yf - 1, zf - 1), u),
            v
        )
        return lerp(y1, y2, w)
    }

    func fbm(x: Double, y: Double, octaves: Int = 4) -> Double {
        var total = 0.0
        var amp = 1.0
        var freq = 1.0
        var maxValue = 0.0
        for _ in 0..<octaves {
            total += noise(x: x * freq, y: y * freq) * amp
            maxValue += amp
            amp *= 0.5
            freq *= 2.0
        }
        return total / maxValue
    }

    private func fade(_ t: Double) -> Double {
        return t * t * t * (t * (t * 6 - 15) + 10)
    }

    private func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
        return a + t * (b - a)
    }

    private func grad(_ h: Int, _ x: Double, _ y: Double) -> Double {
        let hh = h & 3
        let u = hh < 2 ? x : y
        let v = hh < 2 ? y : x
        return (hh & 2) == 0 ? u : v
    }

    private func grad3(_ h: Int, _ x: Double, _ y: Double, _ z: Double) -> Double {
        let hh = h & 15
        let u = hh < 8 ? x : y
        let v = hh < 4 ? y : (hh == 12 || hh == 14 ? x : z)
        return ((hh & 1) == 0 ? u : -u) + ((hh & 2) == 0 ? v : -v)
    }
}
