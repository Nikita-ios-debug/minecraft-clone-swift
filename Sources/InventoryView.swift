import UIKit

final class InventoryView: UIView {
    let blockTypes: [BlockType] = [
        .grass, .dirt, .stone, .wood,
        .leaves, .sand, .brick, .glass,
        .snow, .coal, .iron, .gold,
        .diamond, .sandstone, .tallGrass
    ]

    private var storedSelectedIndex = 0
    var selectedIndex: Int {
        get { return storedSelectedIndex }
        set {
            storedSelectedIndex = max(0, min(blockTypes.count - 1, newValue))
            setNeedsDisplay()
        }
    }

    var selectedType: BlockType {
        return blockTypes[selectedIndex]
    }

    private let cellSize: CGFloat = 34
    private let padding: CGFloat = 4
    private let rows = 2
    private let cols = 8

    override init(frame: CGRect) {
        super.init(frame: CGRect(x: frame.origin.x, y: frame.origin.y, width: 308, height: 80))
        backgroundColor = .clear
        isOpaque = false
        isMultipleTouchEnabled = false
        contentMode = .redraw
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
    }

    override var intrinsicContentSize: CGSize {
        return CGSize(
            width: CGFloat(cols) * (cellSize + padding) + padding,
            height: CGFloat(rows) * (cellSize + padding) + padding
        )
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }

        let bgPath = UIBezierPath(roundedRect: bounds, cornerRadius: 8)
        UIColor(red: 10.0 / 255.0, green: 20.0 / 255.0, blue: 35.0 / 255.0, alpha: 160.0 / 255.0).setFill()
        bgPath.fill()

        for (i, type) in blockTypes.enumerated() {
            let col = i % cols
            let row = i / cols
            let x = padding + CGFloat(col) * (cellSize + padding)
            let y = padding + CGFloat(row) * (cellSize + padding)
            let cellRect = CGRect(x: x, y: y, width: cellSize, height: cellSize)
            let cellPath = UIBezierPath(roundedRect: cellRect, cornerRadius: 6)
            type.baseColor().setFill()
            cellPath.fill()

            if i == selectedIndex {
                ctx.setStrokeColor(UIColor.white.cgColor)
                ctx.setLineWidth(3)
                ctx.addPath(cellPath.cgPath)
                ctx.strokePath()
            }
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let loc = touch.location(in: self)
        let col = Int((loc.x - padding) / (cellSize + padding))
        let row = Int((loc.y - padding) / (cellSize + padding))
        if col >= 0 && col < cols && row >= 0 && row < rows {
            let index = row * cols + col
            if index < blockTypes.count {
                selectedIndex = index
                return
            }
        }
        super.touchesBegan(touches, with: event)
    }
}
