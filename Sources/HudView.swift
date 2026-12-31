import UIKit

final class HudView: UIView {
    private let coordLabel = UILabel()
    private let timeLabel = UILabel()
    private let blockLabel = UILabel()
    private let fpsLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        backgroundColor = UIColor(red: 15.0 / 255.0, green: 25.0 / 255.0, blue: 40.0 / 255.0, alpha: 140.0 / 255.0)
        layer.cornerRadius = 10
        layer.borderColor = UIColor(red: 100.0 / 255.0, green: 180.0 / 255.0, blue: 255.0 / 255.0, alpha: 120.0 / 255.0).cgColor
        layer.borderWidth = 1.5
        isUserInteractionEnabled = false
        isOpaque = false

        for label in [coordLabel, timeLabel, blockLabel, fpsLabel] {
            label.textColor = .white
            label.font = .monospacedSystemFont(ofSize: 15, weight: .medium)
            label.numberOfLines = 1
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.7
            addSubview(label)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        var y: CGFloat = 8
        for label in [coordLabel, timeLabel, blockLabel, fpsLabel] {
            label.frame = CGRect(x: 12, y: y, width: bounds.width - 24, height: 22)
            y += 22
        }
    }

    func update(
        px: Float, py: Float, pz: Float,
        time: Float, biome: Biome, block: BlockType,
        fps: Int, blockCount: Int
    ) {
        coordLabel.text = String(format: "XYZ: %.1f, %.1f, %.1f", px, py, pz)

        let hour = Int(time * 24)
        let minute = Int((time * 24 - Float(hour)) * 60)
        let emoji = (hour >= 6 && hour <= 19) ? "☀" : "☾"
        timeLabel.text = "\(emoji) " + String(format: "%02d:%02d", hour, minute) + "  \(biome.displayName)"

        blockLabel.text = "\(block.displayName) x\(blockCount)"
        fpsLabel.text = "FPS: \(fps)"
    }
}
