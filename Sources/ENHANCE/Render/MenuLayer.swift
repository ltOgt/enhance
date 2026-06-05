import AppKit
import QuartzCore

/// HUD action list shown beside the floating capture. Selection moves with
/// vertical cursor travel; the view tells us by how many rows to move.
final class MenuLayer: CALayer {
    let menuActions = MenuAction.allCases
    private(set) var selectedIndex = 0

    private let rowHeight: CGFloat = 26
    private let menuWidth: CGFloat = 250
    private let padding: CGFloat = 12
    private let headerHeight: CGFloat = 30

    private let background = CAShapeLayer()
    private let border = Theme.makeStrokeLayer()
    private let highlight = CAShapeLayer()
    private var rowLayers: [CATextLayer] = []
    private let header = CATextLayer()

    private var menuHeight: CGFloat {
        headerHeight + CGFloat(menuActions.count) * rowHeight + padding * 2
    }

    override init() {
        super.init()
        isHidden = true

        background.fillColor = NSColor.black.withAlphaComponent(0.78).cgColor
        addSublayer(background)

        highlight.fillColor = Theme.primary.withAlphaComponent(0.22).cgColor
        highlight.strokeColor = Theme.primary.cgColor
        highlight.lineWidth = 1
        addSublayer(highlight)

        border.lineWidth = 1.5
        addSublayer(border)

        let scale = NSScreen.main?.backingScaleFactor ?? 2

        header.string = "▼ TACTICAL OPS"
        header.font = Theme.textFont as CFTypeRef
        header.fontSize = 13
        header.foregroundColor = Theme.primary.cgColor
        header.contentsScale = scale
        Theme.applyGlow(to: header, radius: 4)
        addSublayer(header)

        for action in menuActions {
            let row = CATextLayer()
            row.string = action.label
            row.font = Theme.textFont as CFTypeRef
            row.fontSize = 12
            row.foregroundColor = Theme.primaryDim.cgColor
            row.contentsScale = scale
            rowLayers.append(row)
            addSublayer(row)
        }
    }

    override init(layer: Any) {
        super.init(layer: layer)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Place the menu beside the floating image, clamped on-screen.
    func show(beside session: CaptureSession, in bounds: CGRect) {
        selectedIndex = 0

        let corners = session.transformedCorners
        let maxX = corners.map(\.x).max() ?? session.position.x
        let minX = corners.map(\.x).min() ?? session.position.x

        var originX = maxX + 24
        if originX + menuWidth > bounds.maxX - 8 {
            originX = minX - 24 - menuWidth // flip to the left side
        }
        var originY = session.position.y - menuHeight / 2
        originY = min(max(originY, bounds.minY + 8), bounds.maxY - menuHeight - 8)

        withoutImplicitAnimation {
            frame = CGRect(x: originX, y: originY, width: menuWidth, height: menuHeight)
            layoutRows()
            isHidden = false
        }
        Theme.applyMarchingAnts(to: border, dash: [10, 6], duration: 1.2)
    }

    func hide() {
        withoutImplicitAnimation { isHidden = true }
    }

    /// Move the highlight by whole rows (positive = down the list). Clamped.
    func moveSelection(by delta: Int) {
        let newIndex = min(max(selectedIndex + delta, 0), menuActions.count - 1)
        guard newIndex != selectedIndex else { return }
        selectedIndex = newIndex
        withoutImplicitAnimation { layoutRows() }
    }

    var selectedAction: MenuAction { menuActions[selectedIndex] }

    private func layoutRows() {
        let rect = CGRect(origin: .zero, size: CGSize(width: menuWidth, height: menuHeight))
        background.path = CGPath(rect: rect, transform: nil)

        let borderPath = CGMutablePath()
        borderPath.addRect(rect)
        borderPath.addPath(CrosshairLayer.bracketPath(box: rect.insetBy(dx: -4, dy: -4), arm: 12))
        border.path = borderPath

        header.frame = CGRect(
            x: padding, y: menuHeight - padding - headerHeight + 6,
            width: menuWidth - padding * 2, height: 18
        )

        // Rows are listed top → bottom; layer space is bottom-left origin.
        for (i, row) in rowLayers.enumerated() {
            let y = menuHeight - padding - headerHeight - CGFloat(i + 1) * rowHeight
            row.frame = CGRect(x: padding + 18, y: y + 5, width: menuWidth - padding * 2 - 18, height: 16)
            let selected = i == selectedIndex
            row.foregroundColor = (selected ? Theme.primary : Theme.primaryDim).cgColor
            row.string = (selected ? "▶ " : "  ") + menuActions[i].label
        }

        let highlightY = menuHeight - padding - headerHeight - CGFloat(selectedIndex + 1) * rowHeight
        highlight.path = CGPath(
            rect: CGRect(x: 6, y: highlightY, width: menuWidth - 12, height: rowHeight),
            transform: nil
        )
    }
}
