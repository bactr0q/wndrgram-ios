import Foundation
import UIKit
import Display
import AsyncDisplayKit
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import AccountContext
import AyuSettings

// The WndrGram settings entry screen: a header, quick toggles, search over
// every row and a grid of category cards. The settings themselves stay in
// AyuMenuController, which a card opens filtered to its groups.

private let ayuHubHaptic = HapticFeedback()

private func ayuHubFont(_ size: CGFloat, _ weight: UIFont.Weight, rounded: Bool = false) -> UIFont {
    var font = UIFont.systemFont(ofSize: size, weight: weight)
    if rounded, let descriptor = font.fontDescriptor.withDesign(.rounded) {
        font = UIFont(descriptor: descriptor, size: size)
    }
    return UIFontMetrics.default.scaledFont(for: font, maximumPointSize: size * 1.6)
}

private struct AyuHubPalette {
    let isDark: Bool
    let background: UIColor
    let card: UIColor
    let text: UIColor
    let secondaryText: UIColor
    let separator: UIColor
    let accent: UIColor

    init(theme: PresentationTheme) {
        let list = theme.list
        self.isDark = theme.overallDarkAppearance
        self.background = list.blocksBackgroundColor
        self.card = list.itemBlocksBackgroundColor
        self.text = list.itemPrimaryTextColor
        self.secondaryText = list.itemSecondaryTextColor
        self.separator = list.itemBlocksSeparatorColor
        self.accent = list.itemAccentColor
    }

    func pastel(_ tint: AyuIconTint) -> UIColor {
        return self.card.mixedWith(tint.main, alpha: self.isDark ? 0.13 : 0.2)
    }
}

private class AyuHubPressable: UIControl {
    var action: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)

        self.isAccessibilityElement = true
        self.accessibilityTraits = .button
        self.addTarget(self, action: #selector(self.pressed), for: .touchUpInside)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func pressed() {
        self.action?()
    }

    override func accessibilityActivate() -> Bool {
        self.action?()
        return true
    }

    override var isHighlighted: Bool {
        didSet {
            if self.isHighlighted == oldValue {
                return
            }
            let transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.96, y: 0.96) : CGAffineTransform.identity
            UIView.animate(withDuration: self.isHighlighted ? 0.18 : 0.42, delay: 0.0, usingSpringWithDamping: self.isHighlighted ? 1.0 : 0.6, initialSpringVelocity: 0.0, options: [.allowUserInteraction, .beginFromCurrentState], animations: {
                self.transform = transform
            }, completion: nil)
        }
    }

    /// `frame` cannot be set while the press transform is applied.
    func place(_ frame: CGRect) {
        self.bounds = CGRect(origin: CGPoint(), size: frame.size)
        self.center = CGPoint(x: frame.midX, y: frame.midY)
    }
}

private final class AyuHubCard: AyuHubPressable {
    private static let iconSide: CGFloat = 52.0

    private let clippingView = UIView()
    private let decorationView = UIImageView()
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let subtitleLabel = UILabel()

    init(category: AyuHubCategory, palette: AyuHubPalette) {
        super.init(frame: CGRect())

        self.clippingView.isUserInteractionEnabled = false
        self.clippingView.clipsToBounds = true
        self.clippingView.layer.cornerRadius = 28.0
        self.clippingView.layer.cornerCurve = .continuous
        self.clippingView.backgroundColor = palette.pastel(category.tint)
        self.addSubview(self.clippingView)

        self.decorationView.image = AyuIconArt.shapeImage(category.shape, tint: category.tint, side: 120.0)
        self.decorationView.alpha = 0.13
        self.clippingView.addSubview(self.decorationView)

        self.iconView.image = AyuIconArt.tile(category.shape, tint: category.tint, glyph: category.glyph, side: AyuHubCard.iconSide)
        self.clippingView.addSubview(self.iconView)

        self.titleLabel.text = category.title
        self.titleLabel.font = ayuHubFont(17.0, .semibold)
        self.titleLabel.textColor = palette.text
        self.titleLabel.adjustsFontSizeToFitWidth = true
        self.titleLabel.minimumScaleFactor = 0.75
        self.clippingView.addSubview(self.titleLabel)

        self.subtitleLabel.text = category.subtitle
        self.subtitleLabel.font = ayuHubFont(13.0, .regular)
        self.subtitleLabel.textColor = palette.secondaryText
        self.clippingView.addSubview(self.subtitleLabel)

        self.accessibilityLabel = category.title
        self.accessibilityHint = category.subtitle
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static var preferredHeight: CGFloat {
        return 16.0 + AyuHubCard.iconSide + 14.0 + ceil(ayuHubFont(17.0, .semibold).lineHeight) + 2.0 + ceil(ayuHubFont(13.0, .regular).lineHeight) + 18.0
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        let size = self.bounds.size
        self.clippingView.frame = self.bounds
        self.decorationView.frame = CGRect(x: size.width - 82.0, y: -38.0, width: 120.0, height: 120.0)
        self.iconView.frame = CGRect(x: 16.0, y: 16.0, width: AyuHubCard.iconSide, height: AyuHubCard.iconSide)
        let subtitleHeight = ceil(self.subtitleLabel.font.lineHeight)
        let titleHeight = ceil(self.titleLabel.font.lineHeight)
        let subtitleY = size.height - 16.0 - subtitleHeight
        self.subtitleLabel.frame = CGRect(x: 16.0, y: subtitleY, width: size.width - 28.0, height: subtitleHeight)
        self.titleLabel.frame = CGRect(x: 16.0, y: subtitleY - 2.0 - titleHeight, width: size.width - 28.0, height: titleHeight)
    }
}

private final class AyuHubPill: AyuHubPressable {
    private let tint: AyuIconTint
    private let glyph: AyuIconGlyph
    private let palette: AyuHubPalette
    private let gradientLayer = CAGradientLayer()
    private let backgroundView = UIView()
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let stateLabel = UILabel()
    private var isOn: Bool?

    init(title: String, tint: AyuIconTint, glyph: AyuIconGlyph, palette: AyuHubPalette) {
        self.tint = tint
        self.glyph = glyph
        self.palette = palette

        super.init(frame: CGRect())

        self.backgroundView.isUserInteractionEnabled = false
        self.backgroundView.clipsToBounds = true
        self.backgroundView.layer.cornerCurve = .continuous
        self.backgroundView.backgroundColor = palette.card
        self.addSubview(self.backgroundView)

        self.gradientLayer.colors = [UIColor(rgb: tint.colors.0).cgColor, UIColor(rgb: tint.colors.1).cgColor]
        self.gradientLayer.startPoint = CGPoint(x: 0.0, y: 0.0)
        self.gradientLayer.endPoint = CGPoint(x: 1.0, y: 1.0)
        self.backgroundView.layer.addSublayer(self.gradientLayer)

        self.titleLabel.text = title
        self.titleLabel.font = ayuHubFont(16.0, .semibold)
        self.titleLabel.adjustsFontSizeToFitWidth = true
        self.titleLabel.minimumScaleFactor = 0.75
        self.stateLabel.font = ayuHubFont(12.0, .regular)
        self.stateLabel.adjustsFontSizeToFitWidth = true
        self.stateLabel.minimumScaleFactor = 0.75
        self.backgroundView.addSubview(self.iconView)
        self.backgroundView.addSubview(self.titleLabel)
        self.backgroundView.addSubview(self.stateLabel)

        self.accessibilityLabel = title
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static var preferredHeight: CGFloat {
        return max(58.0, ceil(ayuHubFont(16.0, .semibold).lineHeight) + ceil(ayuHubFont(12.0, .regular).lineHeight) + 22.0)
    }

    func update(isOn: Bool, note: String?, animated: Bool) {
        let state = note ?? (isOn ? "Включено" : "Выключено")
        self.stateLabel.text = state
        self.accessibilityValue = state
        if isOn {
            self.accessibilityTraits = [.button, .selected]
        } else {
            self.accessibilityTraits = .button
        }
        if self.isOn == isOn {
            return
        }
        self.isOn = isOn
        self.iconView.image = AyuIconArt.glyphImage(self.glyph, rgb: isOn ? self.tint.ink : self.tint.colors.0, side: 24.0)
        self.titleLabel.textColor = isOn ? UIColor(rgb: self.tint.ink) : self.palette.text
        self.stateLabel.textColor = isOn ? UIColor(rgb: self.tint.ink, alpha: 0.85) : self.palette.secondaryText
        CATransaction.begin()
        CATransaction.setDisableActions(!animated)
        self.gradientLayer.opacity = isOn ? 1.0 : 0.0
        CATransaction.commit()
        UIView.animate(withDuration: animated ? 0.3 : 0.0, animations: {
            self.backgroundView.layer.cornerRadius = isOn ? 20.0 : self.bounds.height * 0.5
        })
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        let size = self.bounds.size
        self.backgroundView.frame = self.bounds
        self.backgroundView.layer.cornerRadius = self.isOn == true ? 20.0 : size.height * 0.5
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        self.gradientLayer.frame = self.bounds
        CATransaction.commit()
        self.iconView.frame = CGRect(x: 18.0, y: floor((size.height - 24.0) * 0.5), width: 24.0, height: 24.0)
        let titleHeight = ceil(self.titleLabel.font.lineHeight)
        let stateHeight = ceil(self.stateLabel.font.lineHeight)
        let textX: CGFloat = 54.0
        let textWidth = max(0.0, size.width - textX - 12.0)
        let textY = floor((size.height - titleHeight - stateHeight) * 0.5)
        self.titleLabel.frame = CGRect(x: textX, y: textY, width: textWidth, height: titleHeight)
        self.stateLabel.frame = CGRect(x: textX, y: textY + titleHeight, width: textWidth, height: stateHeight)
    }
}

private final class AyuHubResultRow: AyuHubPressable {
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let pathLabel = UILabel()

    init(row: AyuMenuCatalogRow, palette: AyuHubPalette) {
        super.init(frame: CGRect())

        self.backgroundColor = palette.card
        self.layer.cornerRadius = 22.0
        self.layer.cornerCurve = .continuous

        self.iconView.image = AyuMenuController.rowIcon(title: row.title, group: row.group, side: 36.0)
        self.titleLabel.text = row.title
        self.titleLabel.font = ayuHubFont(16.0, .regular)
        self.titleLabel.textColor = palette.text
        self.titleLabel.adjustsFontSizeToFitWidth = true
        self.titleLabel.minimumScaleFactor = 0.8
        self.pathLabel.text = row.group
        self.pathLabel.font = ayuHubFont(13.0, .regular)
        self.pathLabel.textColor = palette.secondaryText
        self.addSubview(self.iconView)
        self.addSubview(self.titleLabel)
        self.addSubview(self.pathLabel)

        self.accessibilityLabel = row.title
        self.accessibilityValue = row.group
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static var preferredHeight: CGFloat {
        return max(60.0, ceil(ayuHubFont(16.0, .regular).lineHeight) + ceil(ayuHubFont(13.0, .regular).lineHeight) + 22.0)
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        let size = self.bounds.size
        self.iconView.frame = CGRect(x: 14.0, y: floor((size.height - 36.0) * 0.5), width: 36.0, height: 36.0)
        let titleHeight = ceil(self.titleLabel.font.lineHeight)
        let pathHeight = ceil(self.pathLabel.font.lineHeight)
        let textWidth = max(0.0, size.width - 62.0 - 14.0)
        let textY = floor((size.height - titleHeight - pathHeight) * 0.5)
        self.titleLabel.frame = CGRect(x: 62.0, y: textY, width: textWidth, height: titleHeight)
        self.pathLabel.frame = CGRect(x: 62.0, y: textY + titleHeight, width: textWidth, height: pathHeight)
    }
}

private final class AyuHubHero: UIView {
    private struct Satellite {
        let view: UIImageView
        let offset: CGPoint
        let duration: Double
    }

    private static let markSide: CGFloat = 120.0

    private let markView = UIImageView()
    private let markGlyphView = UIImageView()
    private var satellites: [Satellite] = []
    private let titleLabel = UILabel()
    private let versionLabel = UILabel()
    private let statusView = UIView()
    private let statusDot = UIView()
    private let statusLabel = UILabel()

    init(palette: AyuHubPalette) {
        super.init(frame: CGRect())

        let items: [(AyuIconShape, AyuIconTint, CGFloat, CGPoint, Double)] = [
            (.flower, .coral, 46.0, CGPoint(x: -126.0, y: 31.0), 26.0),
            (.blob, .blue, 34.0, CGPoint(x: -90.0, y: 105.0), -19.0),
            (.cookie, .green, 40.0, CGPoint(x: 131.0, y: 34.0), -30.0),
            (.clam, .yellow, 28.0, CGPoint(x: 97.0, y: 108.0), 22.0),
            (.pill, .deep, 24.0, CGPoint(x: -159.0, y: 94.0), 34.0),
            (.scallop, .blue, 22.0, CGPoint(x: 162.0, y: 101.0), 18.0)
        ]
        for (shape, tint, side, offset, duration) in items {
            let view = UIImageView(image: AyuIconArt.shapeImage(shape, tint: tint, side: side))
            view.bounds = CGRect(x: 0.0, y: 0.0, width: side, height: side)
            self.addSubview(view)
            self.satellites.append(Satellite(view: view, offset: offset, duration: duration))
        }

        self.markView.image = AyuIconArt.shapeImage(.scallop, tint: .lilac, side: AyuHubHero.markSide)
        self.addSubview(self.markView)
        self.markGlyphView.image = AyuIconArt.glyphImage(.mark, rgb: 0xFFFFFF, side: 67.0)
        self.addSubview(self.markGlyphView)

        self.titleLabel.text = "WndrGram"
        self.titleLabel.font = ayuHubFont(30.0, .bold, rounded: true)
        self.titleLabel.textColor = palette.text
        self.titleLabel.textAlignment = .center
        self.addSubview(self.titleLabel)

        let info = Bundle.main.infoDictionary
        let version = (info?["CFBundleShortVersionString"] as? String) ?? ""
        let build = (info?["CFBundleVersion"] as? String) ?? ""
        self.versionLabel.text = "Версия \(version) (\(build))"
        self.versionLabel.font = ayuHubFont(14.0, .regular)
        self.versionLabel.textColor = palette.secondaryText
        self.versionLabel.textAlignment = .center
        self.addSubview(self.versionLabel)

        self.statusView.layer.cornerCurve = .continuous
        self.addSubview(self.statusView)
        self.statusDot.layer.cornerRadius = 4.0
        self.statusView.addSubview(self.statusDot)
        self.statusLabel.font = ayuHubFont(13.0, .semibold)
        self.statusLabel.textColor = palette.text
        self.statusView.addSubview(self.statusLabel)

        self.isAccessibilityElement = true
        self.accessibilityTraits = .header
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static var preferredHeight: CGFloat {
        return AyuHubHero.markSide + 12.0 + ceil(ayuHubFont(30.0, .bold, rounded: true).lineHeight) + 2.0 + ceil(ayuHubFont(14.0, .regular).lineHeight) + 10.0 + ceil(ayuHubFont(13.0, .semibold).lineHeight) + 14.0
    }

    func update(isGhost: Bool, palette: AyuHubPalette) {
        let tint: AyuIconTint = isGhost ? .green : .yellow
        self.statusDot.backgroundColor = tint.main
        self.statusView.backgroundColor = palette.pastel(tint)
        self.statusLabel.text = isGhost ? "Призрак включён" : "Призрак выключен"
        self.accessibilityLabel = "WndrGram. \(self.versionLabel.text ?? ""). \(self.statusLabel.text ?? "")"
        self.setNeedsLayout()
    }

    func updateRotation(enabled: Bool) {
        let key = "ayuHubRotation"
        var views: [(UIView, Double)] = [(self.markView, 48.0)]
        for satellite in self.satellites {
            views.append((satellite.view, satellite.duration))
        }
        for (view, duration) in views {
            if !enabled {
                view.layer.removeAnimation(forKey: key)
            } else if view.layer.animation(forKey: key) == nil {
                let animation = CABasicAnimation(keyPath: "transform.rotation.z")
                animation.fromValue = 0.0
                animation.toValue = duration < 0.0 ? -2.0 * Double.pi : 2.0 * Double.pi
                animation.duration = abs(duration)
                animation.repeatCount = .infinity
                animation.isRemovedOnCompletion = false
                view.layer.add(animation, forKey: key)
            }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        let width = self.bounds.width
        let centerX = width * 0.5
        let markSide = AyuHubHero.markSide
        // Narrow screens pull the satellites in so none is cut off.
        let spread = min(1.0, max(0.6, (width * 0.5 - 14.0) / 173.0))
        self.markView.bounds = CGRect(x: 0.0, y: 0.0, width: markSide, height: markSide)
        self.markView.center = CGPoint(x: centerX, y: markSide * 0.5)
        self.markGlyphView.frame = CGRect(x: centerX - 33.5, y: markSide * 0.5 - 33.5, width: 67.0, height: 67.0)
        for satellite in self.satellites {
            satellite.view.center = CGPoint(x: centerX + satellite.offset.x * spread, y: satellite.offset.y)
        }
        var y = markSide + 12.0
        let titleHeight = ceil(self.titleLabel.font.lineHeight)
        self.titleLabel.frame = CGRect(x: 0.0, y: y, width: width, height: titleHeight)
        y += titleHeight + 2.0
        let versionHeight = ceil(self.versionLabel.font.lineHeight)
        self.versionLabel.frame = CGRect(x: 0.0, y: y, width: width, height: versionHeight)
        y += versionHeight + 10.0
        let labelHeight = ceil(self.statusLabel.font.lineHeight)
        let labelWidth = min(width - 60.0, ceil(self.statusLabel.sizeThatFits(CGSize(width: width, height: labelHeight)).width))
        let statusSize = CGSize(width: labelWidth + 41.0, height: labelHeight + 14.0)
        self.statusView.frame = CGRect(x: floor((width - statusSize.width) * 0.5), y: y, width: statusSize.width, height: statusSize.height)
        self.statusView.layer.cornerRadius = statusSize.height * 0.5
        self.statusDot.frame = CGRect(x: 13.0, y: floor((statusSize.height - 8.0) * 0.5), width: 8.0, height: 8.0)
        self.statusLabel.frame = CGRect(x: 28.0, y: 7.0, width: labelWidth, height: labelHeight)
    }
}

/// Lets a drag that starts on a card scroll.
private final class AyuHubScrollView: UIScrollView {
    override func touchesShouldCancel(in view: UIView) -> Bool {
        return !(view is UITextField)
    }
}

public final class AyuHubController: ViewController, UIScrollViewDelegate, UITextFieldDelegate {
    private struct QuickToggle {
        let title: String
        let tint: AyuIconTint
        let glyph: AyuIconGlyph
        let isOn: (AyuSettingsData) -> Bool
        let set: (Bool) -> Void
        let needsRestart: Bool
    }

    private let context: AccountContext
    private let openDebugMenu: (() -> Void)?

    private var presentationData: PresentationData
    private var presentationDataDisposable: Disposable?
    private var settingsDisposable: Disposable?
    private var settings = AyuSettings.current
    private let initialSettings = AyuSettings.current

    private let rows: [AyuMenuCatalogRow]
    private let categories: [AyuHubCategory]
    private let toggles: [QuickToggle]

    private let scrollView = AyuHubScrollView()
    private let searchBackground = UIView()
    private let searchIcon = UIImageView()
    private let searchField = UITextField()
    private var hero: AyuHubHero?
    private var pills: [AyuHubPill] = []
    private let sectionLabel = UILabel()
    private var cards: [AyuHubCard] = []
    private var resultRows: [AyuHubResultRow] = []
    private let emptyLabel = UILabel()

    private var query = ""
    private var validLayout: ContainerViewLayout?
    private var didAnimateIn = false

    public init(context: AccountContext, openDebugMenu: (() -> Void)?) {
        self.context = context
        self.openDebugMenu = openDebugMenu
        self.presentationData = context.sharedContext.currentPresentationData.with { $0 }

        // Only read for its list of groups and rows.
        let menu = AyuMenuController(context: context, openDebugMenu: openDebugMenu)
        let rows = menu.catalog
        self.rows = rows
        self.categories = AyuHubCategory.make(groupTitles: menu.catalogGroups, rowTitles: { group in
            return rows.filter { $0.group == group }.map { $0.title }
        })
        self.toggles = [
            QuickToggle(title: "Призрак", tint: .lilac, glyph: .ghost, isOn: { $0.isGhostModeEnabled }, set: { value in
                AyuSettings.shared.setGhostMode(value)
            }, needsRestart: false),
            QuickToggle(title: "Удалённые", tint: .coral, glyph: .restore, isOn: { $0.saveDeletedMessages }, set: { value in
                AyuSettings.shared.update { $0.saveDeletedMessages = value }
            }, needsRestart: false),
            QuickToggle(title: "Premium", tint: .yellow, glyph: .star, isOn: { $0.localPremium }, set: { value in
                AyuSettings.shared.update { $0.localPremium = value }
            }, needsRestart: true),
            QuickToggle(title: "Стример", tint: .blue, glyph: .camera, isOn: { $0.streamerMode }, set: { value in
                AyuSettings.shared.update { $0.streamerMode = value }
            }, needsRestart: false)
        ]

        super.init(navigationBarPresentationData: NavigationBarPresentationData(presentationData: self.presentationData))

        self.statusBar.statusBarStyle = self.presentationData.theme.rootController.statusBarStyle.style
        self.navigationItem.backBarButtonItem = UIBarButtonItem(title: self.presentationData.strings.Common_Back, style: .plain, target: nil, action: nil)
        self.scrollToTop = { [weak self] in
            guard let self else {
                return
            }
            self.scrollView.setContentOffset(CGPoint(x: 0.0, y: -self.scrollView.contentInset.top), animated: true)
        }

        self.presentationDataDisposable = (context.sharedContext.presentationData
        |> deliverOnMainQueue).start(next: { [weak self] presentationData in
            guard let self else {
                return
            }
            let previousTheme = self.presentationData.theme
            self.presentationData = presentationData
            if previousTheme !== presentationData.theme {
                self.statusBar.statusBarStyle = presentationData.theme.rootController.statusBarStyle.style
                self.navigationBar?.updatePresentationData(NavigationBarPresentationData(presentationData: presentationData), transition: .immediate)
                if self.isNodeLoaded {
                    self.rebuild()
                }
            }
            if self.isNodeLoaded {
                self.updateRotation()
            }
        })

        NotificationCenter.default.addObserver(self, selector: #selector(self.contentSizeChanged), name: UIContentSizeCategory.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(self.reduceMotionChanged), name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
    }

    required init(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        self.presentationDataDisposable?.dispose()
        self.settingsDisposable?.dispose()
    }

    override public func loadDisplayNode() {
        self.displayNode = ASDisplayNode()
        self.displayNodeDidLoad()
    }

    override public func displayNodeDidLoad() {
        super.displayNodeDidLoad()

        self.scrollView.alwaysBounceVertical = true
        self.scrollView.keyboardDismissMode = .onDrag
        self.scrollView.contentInsetAdjustmentBehavior = .never
        self.scrollView.delegate = self
        self.displayNode.view.addSubview(self.scrollView)

        self.searchBackground.layer.cornerCurve = .continuous
        self.searchBackground.addSubview(self.searchIcon)
        self.searchIcon.contentMode = .center
        self.searchField.returnKeyType = .search
        self.searchField.clearButtonMode = .always
        self.searchField.autocorrectionType = .no
        self.searchField.autocapitalizationType = .none
        self.searchField.delegate = self
        self.searchField.accessibilityLabel = "Поиск настроек"
        self.searchField.addTarget(self, action: #selector(self.searchChanged), for: .editingChanged)
        self.searchBackground.addSubview(self.searchField)
        self.searchBackground.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(self.searchTapped)))

        self.sectionLabel.text = "Разделы"
        self.sectionLabel.accessibilityTraits = .header
        self.emptyLabel.text = "Ничего не найдено"
        self.emptyLabel.textAlignment = .center

        self.rebuild()

        self.settingsDisposable = (AyuSettings.shared.signal
        |> deliverOnMainQueue).start(next: { [weak self] settings in
            guard let self else {
                return
            }
            self.settings = settings
            self.refreshValues(animated: true)
        })
    }

    override public func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        self.updateRotation()
    }

    override public func containerLayoutUpdated(_ layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) {
        super.containerLayoutUpdated(layout, transition: transition)

        self.validLayout = layout
        self.scrollView.frame = CGRect(origin: CGPoint(), size: layout.size)
        let bottomInset = max(max(layout.intrinsicInsets.bottom, layout.safeInsets.bottom), layout.inputHeight ?? 0.0) + 24.0
        let insets = UIEdgeInsets(top: self.cleanNavigationHeight + 8.0, left: 0.0, bottom: bottomInset, right: 0.0)
        if self.scrollView.contentInset != insets {
            let wasAtTop = self.scrollView.contentOffset.y <= -self.scrollView.contentInset.top + 1.0
            self.scrollView.contentInset = insets
            self.scrollView.verticalScrollIndicatorInsets = insets
            if wasAtTop {
                self.scrollView.contentOffset = CGPoint(x: 0.0, y: -insets.top)
            }
        }
        self.updateContentLayout()

        if !self.didAnimateIn {
            self.didAnimateIn = true
            self.animateIn()
        }
    }

    // MARK: - Content

    private var reducesMotion: Bool {
        return UIAccessibility.isReduceMotionEnabled || self.presentationData.reduceMotion
    }

    private var isSearching: Bool {
        return !self.query.isEmpty
    }

    /// Recreates the views: on load, on theme changes and on text size changes.
    private func rebuild() {
        let palette = AyuHubPalette(theme: self.presentationData.theme)
        self.displayNode.backgroundColor = palette.background
        self.scrollView.backgroundColor = palette.background
        self.scrollView.indicatorStyle = palette.isDark ? .white : .black

        self.hero?.removeFromSuperview()
        for view in self.pills {
            view.removeFromSuperview()
        }
        for view in self.cards {
            view.removeFromSuperview()
        }

        let hero = AyuHubHero(palette: palette)
        self.hero = hero
        self.scrollView.addSubview(hero)

        self.searchBackground.backgroundColor = palette.card
        self.searchIcon.image = UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(pointSize: 16.0, weight: .medium))
        self.searchIcon.tintColor = palette.secondaryText
        self.searchField.font = ayuHubFont(17.0, .regular)
        self.searchField.textColor = palette.text
        self.searchField.tintColor = palette.accent
        self.searchField.keyboardAppearance = palette.isDark ? .dark : .light
        self.searchField.attributedPlaceholder = NSAttributedString(string: "Поиск настроек", attributes: [.foregroundColor: palette.secondaryText])
        self.scrollView.addSubview(self.searchBackground)

        self.pills = self.toggles.map { toggle in
            let pill = AyuHubPill(title: toggle.title, tint: toggle.tint, glyph: toggle.glyph, palette: palette)
            pill.action = { [weak self] in
                guard let self else {
                    return
                }
                ayuHubHaptic.impact(.medium)
                toggle.set(!toggle.isOn(self.settings))
            }
            self.scrollView.addSubview(pill)
            return pill
        }

        self.sectionLabel.font = ayuHubFont(20.0, .bold, rounded: true)
        self.sectionLabel.textColor = palette.text
        self.scrollView.addSubview(self.sectionLabel)

        self.cards = self.categories.map { category in
            let card = AyuHubCard(category: category, palette: palette)
            card.action = { [weak self] in
                ayuHubHaptic.tap()
                self?.open(title: category.title, groups: category.groups, highlightedRow: nil)
            }
            self.scrollView.addSubview(card)
            return card
        }

        self.emptyLabel.font = ayuHubFont(17.0, .regular)
        self.emptyLabel.textColor = palette.secondaryText
        self.scrollView.addSubview(self.emptyLabel)

        self.rebuildResults()
        self.refreshValues(animated: false)
        self.updateContentLayout()
        self.updateRotation()
    }

    private func rebuildResults() {
        for view in self.resultRows {
            view.removeFromSuperview()
        }
        self.resultRows.removeAll()
        guard self.isSearching else {
            return
        }
        let palette = AyuHubPalette(theme: self.presentationData.theme)
        let words = AyuHubController.normalized(self.query).split(separator: " ")
        var matches: [(row: AyuMenuCatalogRow, rank: Int)] = []
        for row in self.rows {
            let title = AyuHubController.normalized(row.title)
            let everything = "\(title) \(AyuHubController.normalized(row.subtitle ?? "")) \(AyuHubController.normalized(row.group))"
            if words.allSatisfy({ everything.contains($0) }) {
                matches.append((row: row, rank: words.allSatisfy({ title.contains($0) }) ? 0 : 1))
            }
        }
        let ordered = matches.filter { $0.rank == 0 } + matches.filter { $0.rank != 0 }
        for match in ordered.prefix(60) {
            let row = match.row
            let view = AyuHubResultRow(row: row, palette: palette)
            view.action = { [weak self] in
                guard let self else {
                    return
                }
                ayuHubHaptic.tap()
                self.searchField.resignFirstResponder()
                let category = self.categories.first(where: { $0.groups.contains(row.group) })
                self.open(title: category?.title ?? row.group, groups: category?.groups ?? [row.group], highlightedRow: row.title)
            }
            self.scrollView.addSubview(view)
            self.resultRows.append(view)
        }
    }

    private static func normalized(_ text: String) -> String {
        return text.lowercased().replacingOccurrences(of: "ё", with: "е")
    }

    private func refreshValues(animated: Bool) {
        let palette = AyuHubPalette(theme: self.presentationData.theme)
        self.hero?.update(isGhost: self.settings.isGhostModeEnabled, palette: palette)
        for (pill, toggle) in zip(self.pills, self.toggles) {
            let isOn = toggle.isOn(self.settings)
            let needsRestart = toggle.needsRestart && isOn != toggle.isOn(self.initialSettings)
            pill.update(isOn: isOn, note: needsRestart ? "Нужен перезапуск" : nil, animated: animated)
        }
    }

    private func updateRotation() {
        self.hero?.updateRotation(enabled: !self.reducesMotion)
    }

    // MARK: - Layout

    private func updateContentLayout() {
        guard let layout = self.validLayout else {
            return
        }
        let available = layout.size.width - layout.safeInsets.left - layout.safeInsets.right - 32.0
        let width = max(0.0, min(760.0, available))
        let x = layout.safeInsets.left + 16.0 + floor((available - width) * 0.5)
        let spacing: CGFloat = 10.0
        let isLargeText = self.traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        let searching = self.isSearching
        var y: CGFloat = 0.0

        if let hero = self.hero {
            let heroHeight = AyuHubHero.preferredHeight
            hero.bounds = CGRect(x: 0.0, y: 0.0, width: width, height: heroHeight)
            hero.center = CGPoint(x: x + width * 0.5, y: heroHeight * 0.5)
            hero.alpha = searching ? 0.0 : 1.0
            hero.accessibilityElementsHidden = searching
            if !searching {
                y = heroHeight + 18.0
            }
        }

        let searchHeight = max(46.0, ceil(self.searchField.font?.lineHeight ?? 20.0) + 22.0)
        self.searchBackground.frame = CGRect(x: x, y: y, width: width, height: searchHeight)
        self.searchBackground.layer.cornerRadius = searchHeight * 0.5
        self.searchIcon.frame = CGRect(x: 12.0, y: 0.0, width: 30.0, height: searchHeight)
        self.searchField.frame = CGRect(x: 46.0, y: 0.0, width: max(0.0, width - 58.0), height: searchHeight)
        y += searchHeight + 14.0

        // Everything below the search field keeps its place while the results cover it.
        let pillColumns = width >= 560.0 && !isLargeText ? self.pills.count : 2
        let pillHeight = AyuHubPill.preferredHeight
        var contentY = y
        contentY = self.placeGrid(self.pills, columns: pillColumns, height: pillHeight, spacing: spacing, x: x, y: contentY, width: width)
        contentY += 22.0
        let sectionHeight = ceil(self.sectionLabel.font.lineHeight)
        self.sectionLabel.frame = CGRect(x: x + 4.0, y: contentY, width: max(0.0, width - 8.0), height: sectionHeight)
        contentY += sectionHeight + 12.0
        let columns = isLargeText ? 1 : max(2, min(4, Int(width / 180.0)))
        contentY = self.placeGrid(self.cards, columns: columns, height: AyuHubCard.preferredHeight, spacing: spacing, x: x, y: contentY, width: width)

        for view in self.pills {
            view.alpha = searching ? 0.0 : 1.0
        }
        for view in self.cards {
            view.alpha = searching ? 0.0 : 1.0
        }
        self.sectionLabel.alpha = searching ? 0.0 : 1.0
        self.emptyLabel.alpha = searching && self.resultRows.isEmpty ? 1.0 : 0.0

        if searching {
            let emptyHeight = ceil(self.emptyLabel.font.lineHeight)
            self.emptyLabel.frame = CGRect(x: x, y: y + 40.0, width: width, height: emptyHeight)
            let resultColumns = width >= 640.0 ? 2 : 1
            y = self.placeGrid(self.resultRows, columns: resultColumns, height: AyuHubResultRow.preferredHeight, spacing: 8.0, x: x, y: y, width: width)
            if self.resultRows.isEmpty {
                y += 40.0 + emptyHeight
            }
        } else {
            y = contentY
        }
        self.scrollView.contentSize = CGSize(width: layout.size.width, height: y)
    }

    /// Returns the bottom of the grid. A lone last item spans the whole width of a two-column grid.
    private func placeGrid(_ views: [AyuHubPressable], columns: Int, height: CGFloat, spacing: CGFloat, x: CGFloat, y: CGFloat, width: CGFloat) -> CGFloat {
        guard !views.isEmpty else {
            return y
        }
        let columns = max(1, columns)
        let itemWidth = floor((width - spacing * CGFloat(columns - 1)) / CGFloat(columns))
        for (index, view) in views.enumerated() {
            let column = index % columns
            let row = index / columns
            let isLone = columns == 2 && column == 0 && index == views.count - 1
            view.place(CGRect(x: x + CGFloat(column) * (itemWidth + spacing), y: y + CGFloat(row) * (height + spacing), width: isLone ? width : itemWidth, height: height))
        }
        let rowCount = (views.count + columns - 1) / columns
        return y + CGFloat(rowCount) * height + CGFloat(rowCount - 1) * spacing
    }

    private func animateIn() {
        if self.reducesMotion {
            return
        }
        var views: [UIView] = []
        if let hero = self.hero {
            views.append(hero)
        }
        views.append(self.searchBackground)
        views.append(contentsOf: self.pills)
        views.append(self.sectionLabel)
        views.append(contentsOf: self.cards)
        for (index, view) in views.enumerated() {
            view.alpha = 0.0
            view.transform = CGAffineTransform(translationX: 0.0, y: 26.0).scaledBy(x: 0.95, y: 0.95)
            UIView.animate(withDuration: 0.55, delay: 0.05 + 0.028 * Double(min(index, 16)), usingSpringWithDamping: 0.82, initialSpringVelocity: 0.0, options: [.allowUserInteraction], animations: {
                view.alpha = 1.0
                view.transform = CGAffineTransform.identity
            }, completion: nil)
        }
    }

    // MARK: - Actions

    private func open(title: String, groups: [String], highlightedRow: String?) {
        let controller = AyuMenuController(context: self.context, openDebugMenu: self.openDebugMenu, title: title, groupTitles: groups, highlightedRow: highlightedRow)
        (self.navigationController as? NavigationController)?.pushViewController(controller)
    }

    @objc private func searchTapped() {
        self.searchField.becomeFirstResponder()
    }

    @objc private func searchChanged() {
        let wasSearching = self.isSearching
        self.query = (self.searchField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        self.rebuildResults()
        if wasSearching == self.isSearching {
            UIView.performWithoutAnimation {
                self.updateContentLayout()
            }
        } else {
            for view in self.resultRows {
                view.alpha = 0.0
            }
            self.scrollView.setContentOffset(CGPoint(x: 0.0, y: -self.scrollView.contentInset.top), animated: false)
            UIView.animate(withDuration: self.reducesMotion ? 0.0 : 0.3, delay: 0.0, options: [.allowUserInteraction, .beginFromCurrentState], animations: {
                self.updateContentLayout()
                for view in self.resultRows {
                    view.alpha = 1.0
                }
            }, completion: nil)
            self.updateTitle()
        }
    }

    public func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    @objc private func contentSizeChanged() {
        if self.isNodeLoaded {
            self.rebuild()
        }
    }

    @objc private func reduceMotionChanged() {
        if self.isNodeLoaded {
            self.updateRotation()
        }
    }

    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        self.updateTitle()
    }

    /// The bar is titled once the header's own title has scrolled under it.
    private func updateTitle() {
        let offset = self.scrollView.contentOffset.y + self.scrollView.contentInset.top
        let title: String? = self.isSearching || offset > 150.0 ? "WndrGram" : nil
        if self.title != title {
            self.title = title
        }
    }
}
