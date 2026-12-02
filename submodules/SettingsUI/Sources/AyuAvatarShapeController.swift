import Foundation
import UIKit
import Display
import AsyncDisplayKit
import TelegramPresentationData
import AccountContext
import AvatarNode
import AyuSettings

// WndrGram avatar shape picker: a grid of live previews.
final class AyuAvatarShapeController: ViewController {
    private let presentationData: PresentationData
    private let scrollView = UIScrollView()
    private var tiles: [(shape: AyuAvatarShape, button: UIButton, preview: CAShapeLayer, label: UILabel)] = []
    private let noteLabel = UILabel()
    private var selected: Int32 = AyuSettings.current.avatarShape

    private let colors: [UInt32] = [0x8E8E93, 0x00539F, 0xFF6F5E, 0x6C9BFF, 0xFFB300, 0xA970FF, 0x34B37A, 0x2FA8C9, 0xFF8FBF, 0x81D684]

    init(context: AccountContext) {
        self.presentationData = context.sharedContext.currentPresentationData.with { $0 }
        super.init(navigationBarPresentationData: NavigationBarPresentationData(presentationData: self.presentationData))
        self.title = "Форма аватарок"
        self.statusBar.statusBarStyle = self.presentationData.theme.rootController.statusBarStyle.style
        self.navigationItem.backBarButtonItem = UIBarButtonItem(title: self.presentationData.strings.Common_Back, style: .plain, target: nil, action: nil)
    }

    required init(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadDisplayNode() {
        self.displayNode = ASDisplayNode()
        self.displayNodeDidLoad()
    }

    override func displayNodeDidLoad() {
        super.displayNodeDidLoad()
        let theme = self.presentationData.theme.list
        self.displayNode.backgroundColor = theme.blocksBackgroundColor
        self.scrollView.contentInsetAdjustmentBehavior = .never
        self.scrollView.alwaysBounceVertical = true
        self.displayNode.view.addSubview(self.scrollView)

        for shape in AyuAvatarShape.allCases {
            let button = UIButton(type: .custom)
            button.tag = Int(shape.rawValue)
            button.backgroundColor = theme.itemBlocksBackgroundColor
            button.layer.cornerRadius = 24.0
            button.layer.borderColor = theme.itemAccentColor.cgColor
            button.accessibilityLabel = shape.title
            button.addTarget(self, action: #selector(self.tilePressed(_:)), for: .touchUpInside)

            let preview = CAShapeLayer()
            preview.fillColor = UIColor(rgb: self.colors[Int(shape.rawValue) % self.colors.count]).cgColor
            button.layer.addSublayer(preview)

            let label = UILabel()
            label.text = shape.title
            label.font = UIFont.systemFont(ofSize: 14.0, weight: .semibold)
            label.textColor = theme.itemPrimaryTextColor
            label.textAlignment = .center
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.7
            button.addSubview(label)

            self.scrollView.addSubview(button)
            self.tiles.append((shape, button, preview, label))
        }
        self.noteLabel.text = "Уже загруженные аватарки обновятся после перезапуска приложения."
        self.noteLabel.font = UIFont.systemFont(ofSize: 13.0)
        self.noteLabel.textColor = theme.freeTextColor
        self.noteLabel.numberOfLines = 0
        self.noteLabel.textAlignment = .center
        self.scrollView.addSubview(self.noteLabel)
        self.updateSelection()
    }

    private func updateSelection() {
        for tile in self.tiles {
            let isSelected = tile.shape.rawValue == self.selected
            tile.button.layer.borderWidth = isSelected ? 2.5 : 0.0
            tile.button.accessibilityTraits = isSelected ? [.button, .selected] : [.button]
        }
    }

    @objc private func tilePressed(_ button: UIButton) {
        let value = Int32(button.tag)
        self.selected = value
        AyuSettings.shared.update { $0.avatarShape = value }
        UISelectionFeedbackGenerator().selectionChanged()
        self.updateSelection()
        if UIAccessibility.isReduceMotionEnabled {
            return
        }
        button.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
        UIView.animate(withDuration: 0.45, delay: 0.0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.0, options: [.allowUserInteraction], animations: {
            button.transform = .identity
        }, completion: nil)
    }

    override func containerLayoutUpdated(_ layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) {
        super.containerLayoutUpdated(layout, transition: transition)
        self.scrollView.frame = CGRect(origin: CGPoint(), size: layout.size)
        let sideInset: CGFloat = 16.0 + layout.safeInsets.left
        let spacing: CGFloat = 12.0
        let width = max(1.0, layout.size.width - 16.0 - sideInset - layout.safeInsets.right)
        let columns = max(2, Int(width / 160.0))
        let tileWidth = floor((width - spacing * CGFloat(columns - 1)) / CGFloat(columns))
        let previewSize: CGFloat = 84.0
        let tileHeight: CGFloat = 148.0
        let top = self.cleanNavigationHeight + 12.0
        var bottom = top

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for i in 0 ..< self.tiles.count {
            let tile = self.tiles[i]
            let frame = CGRect(x: sideInset + CGFloat(i % columns) * (tileWidth + spacing), y: top + CGFloat(i / columns) * (tileHeight + spacing), width: tileWidth, height: tileHeight)
            tile.button.bounds = CGRect(origin: CGPoint(), size: frame.size)
            tile.button.center = CGPoint(x: frame.midX, y: frame.midY)
            tile.preview.frame = CGRect(x: floor((tileWidth - previewSize) / 2.0), y: 18.0, width: previewSize, height: previewSize)
            tile.preview.path = tile.shape.path(in: CGRect(x: 0.0, y: 0.0, width: previewSize, height: previewSize))
            tile.label.frame = CGRect(x: 8.0, y: 112.0, width: tileWidth - 16.0, height: 22.0)
            bottom = max(bottom, frame.maxY)
        }
        CATransaction.commit()

        let noteHeight = self.noteLabel.sizeThatFits(CGSize(width: width, height: 1000.0)).height
        self.noteLabel.frame = CGRect(x: sideInset, y: bottom + 16.0, width: width, height: noteHeight)
        self.scrollView.contentSize = CGSize(width: layout.size.width, height: self.noteLabel.frame.maxY + layout.intrinsicInsets.bottom + 24.0)
    }
}
