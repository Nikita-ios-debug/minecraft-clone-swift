import Foundation

final class DayNightCycle {
    var timeOfDay: Float = 0.25
    private let dayDuration: Float = 240

    func update(dt: Float) {
        timeOfDay += dt / dayDuration
        if timeOfDay > 1 { timeOfDay -= 1 }
    }

    func sunAngle() -> Float {
        return timeOfDay * 2 * Float.pi - Float.pi / 2
    }

    func dayFactor() -> Float {
        let a = sunAngle()
        return max(0, min(1, sin(a) * 1.5 + 0.5))
    }

    func sunColor() -> [Float] {
        let f = dayFactor()
        return [0.6 + 0.4 * f, 0.7 + 0.3 * f, 1.0]
    }

    func sunDirection() -> [Float] {
        return [sin(sunAngle()), 0.8, 0.3]
    }
}
