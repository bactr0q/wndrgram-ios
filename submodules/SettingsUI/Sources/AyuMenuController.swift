import Foundation
import UIKit
import Display
import AsyncDisplayKit
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import AccountContext
import PresentationDataUtils
import TelegramUIPreferences
import AyuSettings
import AyuMessageArchive

// The WndrGram settings screen, opened from the "WndrGram" settings row and by
// tapping the Settings tab ten times.
//
// It looks like any other Telegram settings list (theme colours, inset grouped
// sections, headers and footers) but is built from plain UIKit controls,
// because it needs sliders, text fields and segmented controls that the
// ItemList framework does not offer.

private let ayuMenuHaptic = HapticFeedback()

private struct AyuMenuPalette {
    let accent: UIColor
    let background: UIColor
    let card: UIColor
    let separator: UIColor
    let text: UIColor
    let secondaryText: UIColor
    let sectionHeader: UIColor
    let destructive: UIColor

    init(theme: PresentationTheme) {
        let list = theme.list
        self.accent = list.itemAccentColor
        self.background = list.blocksBackgroundColor
        self.card = list.itemBlocksBackgroundColor
        self.separator = list.itemBlocksSeparatorColor
        self.text = list.itemPrimaryTextColor
        self.secondaryText = list.freeTextColor
        self.sectionHeader = list.sectionHeaderTextColor
        self.destructive = list.itemDestructiveColor
    }
}

private enum AyuMenuRow {
    case toggle(title: String, subtitle: String?, get: (AyuSettingsData) -> Bool, set: (inout AyuSettingsData, Bool) -> Void)
    case slider(title: String, range: ClosedRange<Float>, step: Float, format: (Float) -> String, get: (AyuSettingsData) -> Float, set: (inout AyuSettingsData, Float) -> Void)
    case segmented(title: String, options: [String], get: (AyuSettingsData) -> Int, set: (inout AyuSettingsData, Int) -> Void)
    case text(title: String, placeholder: String, get: (AyuSettingsData) -> String, set: (inout AyuSettingsData, String) -> Void)
    case info(title: String, value: () -> String)
    case color(title: String, get: (AyuSettingsData) -> Int32, set: (inout AyuSettingsData, Int32) -> Void)
    case button(title: String, destructive: Bool, action: () -> Void)
}

private struct AyuMenuGroup {
    let title: String
    let footer: String?
    let rows: [AyuMenuRow]
}

private extension AyuMenuRow {
    /// Title and subtitle, for search. New kinds of rows without a title here only miss the search.
    var searchTexts: (title: String, subtitle: String?)? {
        if case let .toggle(title, subtitle, _, _) = self {
            return (title, subtitle)
        }
        if case let .slider(title, _, _, _, _, _) = self {
            return (title, nil)
        }
        if case let .segmented(title, options, _, _) = self {
            return (title, options.joined(separator: ", "))
        }
        if case let .text(title, _, _, _) = self {
            return (title, nil)
        }
        if case let .info(title, _) = self {
            return (title, nil)
        }
        if case let .color(title, _, _) = self {
            return (title, nil)
        }
        if case let .button(title, _, _) = self {
            return (title, nil)
        }
        return nil
    }
}

/// One row of the menu, as the settings hub lists and searches it.
struct AyuMenuCatalogRow {
    let group: String
    let title: String
    let subtitle: String?
}

public final class AyuMenuController: ViewController {
    private let context: AccountContext
    private let openDebugMenu: (() -> Void)?

    private var presentationData: PresentationData
    private var presentationDataDisposable: Disposable?
    private var settings = AyuSettings.current
    private var settingsDisposable: Disposable?
    private var archiveDisposable: Disposable?

    private var groups: [AyuMenuGroup] = []
    private let showsGhostHero: Bool
    private var highlightedRow: String?
    private var rowViews: [String: UIView] = [:]
    /// The group being built, for the icons of rows without one of their own.
    private var buildingGroup = ""

    private let scrollView = UIScrollView()
    private let contentStack = UIStackView()

    /// Pushes the current settings into the visible controls without
    /// rebuilding them, so a slider being dragged is not torn down.
    private var refreshers: [(AyuSettingsData) -> Void] = []

    public convenience init(context: AccountContext, openDebugMenu: (() -> Void)?) {
        self.init(context: context, openDebugMenu: openDebugMenu, title: nil, groupTitles: nil, highlightedRow: nil)
    }

    /// Shows only `groupTitles` (all groups when nil) and flashes the row titled `highlightedRow`.
    init(context: AccountContext, openDebugMenu: (() -> Void)?, title: String?, groupTitles: [String]?, highlightedRow: String?) {
        self.showsGhostHero = groupTitles?.contains("Режим призрака") ?? true
        self.highlightedRow = highlightedRow
        self.context = context
        self.openDebugMenu = openDebugMenu
        self.presentationData = context.sharedContext.currentPresentationData.with { $0 }

        super.init(navigationBarPresentationData: NavigationBarPresentationData(presentationData: self.presentationData))

        self.title = title ?? "WndrGram"
        self.statusBar.statusBarStyle = self.presentationData.theme.rootController.statusBarStyle.style
        self.navigationItem.backBarButtonItem = UIBarButtonItem(title: self.presentationData.strings.Common_Back, style: .plain, target: nil, action: nil)
        self.groups = self.makeGroups()
        if let groupTitles {
            self.groups = self.groups.filter { groupTitles.contains($0.title) }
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
        })
    }

    required init(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        self.presentationDataDisposable?.dispose()
        self.settingsDisposable?.dispose()
        self.archiveDisposable?.dispose()
    }

    override public func loadDisplayNode() {
        self.displayNode = ASDisplayNode()
        self.displayNode.backgroundColor = self.presentationData.theme.list.blocksBackgroundColor
        self.displayNodeDidLoad()
    }

    override public func displayNodeDidLoad() {
        super.displayNodeDidLoad()

        self.scrollView.alwaysBounceVertical = true
        self.scrollView.keyboardDismissMode = .interactive
        self.scrollView.contentInsetAdjustmentBehavior = .never
        self.displayNode.view.addSubview(self.scrollView)

        self.contentStack.axis = .vertical
        self.contentStack.spacing = 8.0
        self.contentStack.translatesAutoresizingMaskIntoConstraints = false
        self.scrollView.addSubview(self.contentStack)
        NSLayoutConstraint.activate([
            self.contentStack.topAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.topAnchor),
            self.contentStack.leadingAnchor.constraint(equalTo: self.scrollView.frameLayoutGuide.leadingAnchor, constant: 16.0),
            self.contentStack.trailingAnchor.constraint(equalTo: self.scrollView.frameLayoutGuide.trailingAnchor, constant: -16.0),
            self.contentStack.bottomAnchor.constraint(equalTo: self.scrollView.contentLayoutGuide.bottomAnchor)
        ])

        self.rebuild()

        self.settingsDisposable = (AyuSettings.shared.signal
        |> deliverOnMainQueue).start(next: { [weak self] settings in
            guard let self else {
                return
            }
            let previous = self.settings
            self.settings = settings
            if previous.messageBubbleRadius != settings.messageBubbleRadius {
                self.applyBubbleRadius(settings.messageBubbleRadius)
            }
            self.refreshValues()
        })
        self.archiveDisposable = (AyuMessageArchive.shared.version.get()
        |> deliverOnMainQueue).start(next: { [weak self] _ in
            self?.refreshValues()
        })
    }

    /// Every row this controller shows, in order.
    var catalog: [AyuMenuCatalogRow] {
        var result: [AyuMenuCatalogRow] = []
        for group in self.groups {
            for row in group.rows {
                if let texts = row.searchTexts {
                    result.append(AyuMenuCatalogRow(group: group.title, title: texts.title, subtitle: texts.subtitle))
                }
            }
        }
        return result
    }

    /// Every group this controller shows, in order.
    var catalogGroups: [String] {
        return self.groups.map { $0.title }
    }

    static func rowIcon(title: String, group: String, side: CGFloat) -> UIImage {
        let category = AyuHubCategory.forGroup(group)
        if let icon = ayuMenuIcons[title] {
            return AyuIconArt.rowTile(title: title, symbol: icon.0, color: icon.1, fallback: category?.glyph ?? .grid, side: side)
        } else if let category {
            return AyuIconArt.tile(category.shape, tint: category.tint, glyph: category.glyph, side: side)
        } else {
            return AyuIconArt.tile(.flower, tint: .green, glyph: .grid, side: side)
        }
    }

    override public func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        guard let title = self.highlightedRow else {
            return
        }
        self.highlightedRow = nil
        guard let rowView = self.rowViews[title] else {
            return
        }
        self.scrollView.layoutIfNeeded()
        let frame = rowView.convert(rowView.bounds, to: self.scrollView).insetBy(dx: 0.0, dy: -80.0)
        let animateScroll = !UIAccessibility.isReduceMotionEnabled
        self.scrollView.scrollRectToVisible(frame, animated: animateScroll)
        let accent = self.presentationData.theme.list.itemAccentColor
        DispatchQueue.main.asyncAfter(deadline: DispatchTime.now() + (animateScroll ? 0.3 : 0.0), execute: { [weak rowView] in
            UIView.animate(withDuration: 0.25, animations: {
                rowView?.backgroundColor = accent.withAlphaComponent(0.22)
            }, completion: { _ in
                UIView.animate(withDuration: 0.6, delay: 0.5, options: [.allowUserInteraction], animations: {
                    rowView?.backgroundColor = accent.withAlphaComponent(0.0)
                }, completion: nil)
            })
            UIAccessibility.post(notification: .layoutChanged, argument: rowView)
        })
    }

    override public func containerLayoutUpdated(_ layout: ContainerViewLayout, transition: ContainedViewLayoutTransition) {
        super.containerLayoutUpdated(layout, transition: transition)

        self.scrollView.frame = CGRect(origin: CGPoint(), size: layout.size)
        let bottomInset = max(layout.intrinsicInsets.bottom, layout.safeInsets.bottom) + (layout.inputHeight ?? 0.0) + 24.0
        let insets = UIEdgeInsets(top: self.cleanNavigationHeight + 12.0, left: layout.safeInsets.left, bottom: bottomInset, right: layout.safeInsets.right)
        if self.scrollView.contentInset != insets {
            let wasAtTop = self.scrollView.contentOffset.y <= -self.scrollView.contentInset.top + 1.0
            self.scrollView.contentInset = insets
            self.scrollView.verticalScrollIndicatorInsets = insets
            if wasAtTop {
                self.scrollView.contentOffset = CGPoint(x: 0.0, y: -insets.top)
            }
        }
    }

    /// Recreates every row. Runs on load and on theme changes only.
    private func rebuild() {
        let palette = AyuMenuPalette(theme: self.presentationData.theme)
        self.displayNode.backgroundColor = palette.background
        self.scrollView.backgroundColor = palette.background

        for view in self.contentStack.arrangedSubviews {
            view.removeFromSuperview()
        }
        self.refreshers.removeAll()
        self.rowViews.removeAll()

        if self.showsGhostHero {
            self.contentStack.addArrangedSubview(self.makeGhostHero(palette: palette))
        }
        for group in self.groups {
            let groupView = self.makeGroup(group, palette: palette)
            self.contentStack.addArrangedSubview(groupView)
            self.contentStack.setCustomSpacing(24.0, after: groupView)
        }

        self.refreshValues()
    }

    private func refreshValues() {
        for refresh in self.refreshers {
            refresh(self.settings)
        }
    }

    // MARK: - Building blocks

    /// Big ghost-mode switch at the top: the setting people toggle most.
    private func makeGhostHero(palette: AyuMenuPalette) -> UIView {
        let card = UIView()
        card.backgroundColor = palette.card
        card.layer.cornerRadius = 26.0
        card.layer.cornerCurve = .continuous

        let iconBackground = UIImageView(image: AyuIconArt.tile(.cookie, tint: .lilac, glyph: .ghost, side: 48.0))

        let title = UILabel()
        title.font = UIFont.systemFont(ofSize: 17.0, weight: .semibold)
        title.textColor = palette.text
        title.text = "Режим призрака"
        let subtitle = UILabel()
        subtitle.font = UIFont.systemFont(ofSize: 13.0)
        subtitle.textColor = palette.secondaryText
        subtitle.numberOfLines = 0

        let toggle = UISwitch()
        toggle.onTintColor = palette.accent
        toggle.setContentCompressionResistancePriority(.required, for: .horizontal)
        toggle.ayuOn(.valueChanged) { [weak toggle] in
            guard let toggle else {
                return
            }
            ayuMenuHaptic.impact()
            AyuSettings.shared.setGhostMode(toggle.isOn)
        }

        for view in [iconBackground, title, subtitle, toggle] as [UIView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(view)
        }
        NSLayoutConstraint.activate([
            iconBackground.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16.0),
            iconBackground.topAnchor.constraint(equalTo: card.topAnchor, constant: 16.0),
            iconBackground.widthAnchor.constraint(equalToConstant: 48.0),
            iconBackground.heightAnchor.constraint(equalToConstant: 48.0),

            title.leadingAnchor.constraint(equalTo: iconBackground.trailingAnchor, constant: 12.0),
            title.topAnchor.constraint(equalTo: card.topAnchor, constant: 16.0),
            title.trailingAnchor.constraint(lessThanOrEqualTo: toggle.leadingAnchor, constant: -8.0),
            subtitle.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            subtitle.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 2.0),
            subtitle.trailingAnchor.constraint(equalTo: toggle.leadingAnchor, constant: -8.0),
            subtitle.bottomAnchor.constraint(lessThanOrEqualTo: card.bottomAnchor, constant: -16.0),
            card.bottomAnchor.constraint(greaterThanOrEqualTo: iconBackground.bottomAnchor, constant: 16.0),

            toggle.centerYAnchor.constraint(equalTo: iconBackground.centerYAnchor),
            toggle.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16.0)
        ])

        self.refreshers.append { settings in
            let enabled = settings.isGhostModeEnabled
            if toggle.isOn != enabled {
                toggle.setOn(enabled, animated: true)
            }
            UIView.animate(withDuration: 0.2, animations: {
                iconBackground.alpha = enabled ? 1.0 : 0.45
            })
            subtitle.text = enabled
                ? "Включён: прочтения, онлайн и «печатает» не отправляются"
                : "Выключен"
        }

        let wrapper = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        wrapper.addSubview(card)
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: wrapper.topAnchor),
            card.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor),
            card.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor, constant: -16.0)
        ])
        return wrapper
    }

    private func makeInsetLabel(_ label: UILabel) -> UIView {
        let wrapper = UIView()
        label.translatesAutoresizingMaskIntoConstraints = false
        wrapper.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: wrapper.topAnchor),
            label.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor),
            label.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 16.0),
            label.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor, constant: -16.0)
        ])
        return wrapper
    }

    private func makeGroup(_ group: AyuMenuGroup, palette: AyuMenuPalette) -> UIView {
        self.buildingGroup = group.title
        let container = UIStackView()
        container.axis = .vertical
        container.spacing = 7.0

        let header = UILabel()
        header.text = group.title.uppercased()
        header.font = UIFont.systemFont(ofSize: 13.0)
        header.textColor = palette.sectionHeader
        container.addArrangedSubview(self.makeInsetLabel(header))

        let card = UIStackView()
        card.axis = .vertical
        card.backgroundColor = palette.card
        card.layer.cornerRadius = 26.0
        card.layer.cornerCurve = .continuous
        card.clipsToBounds = true
        for (index, row) in group.rows.enumerated() {
            if index != 0 {
                let separatorWrapper = UIView()
                let separator = UIView()
                separator.backgroundColor = palette.separator
                separator.translatesAutoresizingMaskIntoConstraints = false
                separatorWrapper.addSubview(separator)
                NSLayoutConstraint.activate([
                    separatorWrapper.heightAnchor.constraint(equalToConstant: UIScreenPixel),
                    separator.topAnchor.constraint(equalTo: separatorWrapper.topAnchor),
                    separator.bottomAnchor.constraint(equalTo: separatorWrapper.bottomAnchor),
                    separator.leadingAnchor.constraint(equalTo: separatorWrapper.leadingAnchor, constant: 16.0),
                    separator.trailingAnchor.constraint(equalTo: separatorWrapper.trailingAnchor)
                ])
                card.addArrangedSubview(separatorWrapper)
            }
            let rowView = self.makeRow(row, palette: palette)
            if let title = row.searchTexts?.title {
                self.rowViews[title] = rowView
            }
            card.addArrangedSubview(rowView)
        }
        container.addArrangedSubview(card)

        if let footer = group.footer {
            let label = UILabel()
            label.text = footer
            label.numberOfLines = 0
            label.font = UIFont.systemFont(ofSize: 13.0)
            label.textColor = palette.secondaryText
            container.addArrangedSubview(self.makeInsetLabel(label))
        }
        return container
    }

    private func makeTitleLabel(_ text: String, palette: AyuMenuPalette) -> UIView {
        let label = UILabel()
        label.text = text
        label.numberOfLines = 0
        label.font = UIFont.systemFont(ofSize: 17.0)
        label.textColor = palette.text
        return self.withIcon(text, label)
    }

    /// Puts the row's coloured icon tile in front of `content`, like the
    /// rows of the iOS and Telegram settings screens.
    private func withIcon(_ title: String, _ content: UIView) -> UIView {
        let tile = UIImageView(image: AyuMenuController.rowIcon(title: title, group: self.buildingGroup, side: 32.0))
        tile.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            tile.widthAnchor.constraint(equalToConstant: 32.0),
            tile.heightAnchor.constraint(equalToConstant: 32.0)
        ])
        let stack = UIStackView(arrangedSubviews: [tile, content])
        stack.alignment = .center
        stack.spacing = 12.0
        return stack
    }

    private func padded(_ content: UIView, vertical: CGFloat = 11.0) -> UIView {
        let wrapper = UIView()
        content.translatesAutoresizingMaskIntoConstraints = false
        wrapper.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: wrapper.topAnchor, constant: vertical),
            content.bottomAnchor.constraint(equalTo: wrapper.bottomAnchor, constant: -vertical),
            content.leadingAnchor.constraint(equalTo: wrapper.leadingAnchor, constant: 16.0),
            content.trailingAnchor.constraint(equalTo: wrapper.trailingAnchor, constant: -16.0),
            wrapper.heightAnchor.constraint(greaterThanOrEqualToConstant: 44.0)
        ])
        return wrapper
    }

    private func makeRow(_ row: AyuMenuRow, palette: AyuMenuPalette) -> UIView {
        switch row {
        case let .toggle(title, subtitle, get, set):
            let texts = UIStackView(arrangedSubviews: [self.makeTitleLabel(title, palette: palette)])
            texts.axis = .vertical
            texts.spacing = 2.0
            if let subtitle {
                let label = UILabel()
                label.text = subtitle
                label.numberOfLines = 0
                label.font = UIFont.systemFont(ofSize: 13.0)
                label.textColor = palette.secondaryText
                texts.addArrangedSubview(label)
            }
            let toggle = UISwitch()
            toggle.onTintColor = palette.accent
            toggle.setContentCompressionResistancePriority(.required, for: .horizontal)
            toggle.ayuOn(.valueChanged) { [weak toggle] in
                guard let toggle else {
                    return
                }
                ayuMenuHaptic.tap()
                let value = toggle.isOn
                AyuSettings.shared.update { settings in
                    set(&settings, value)
                }
            }
            let stack = UIStackView(arrangedSubviews: [texts, toggle])
            stack.alignment = .center
            stack.spacing = 12.0
            self.refreshers.append { settings in
                let value = get(settings)
                if toggle.isOn != value {
                    toggle.setOn(value, animated: true)
                }
            }
            return self.padded(stack)

        case let .slider(title, range, step, format, get, set):
            let valueLabel = UILabel()
            valueLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 17.0, weight: .regular)
            valueLabel.textColor = palette.secondaryText
            valueLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
            let top = UIStackView(arrangedSubviews: [self.makeTitleLabel(title, palette: palette), valueLabel])
            top.spacing = 8.0

            let slider = UISlider()
            slider.minimumValue = range.lowerBound
            slider.maximumValue = range.upperBound
            slider.minimumTrackTintColor = palette.accent
            slider.maximumTrackTintColor = palette.separator
            slider.isContinuous = true
            var isDragging = false
            slider.ayuOn(.valueChanged) { [weak slider, weak valueLabel] in
                guard let slider else {
                    return
                }
                isDragging = true
                let snapped = (slider.value / step).rounded() * step
                valueLabel?.text = format(snapped)
            }
            slider.ayuOn([.touchUpInside, .touchUpOutside, .touchCancel]) { [weak slider] in
                guard let slider else {
                    return
                }
                isDragging = false
                let snapped = (slider.value / step).rounded() * step
                slider.setValue(snapped, animated: true)
                ayuMenuHaptic.tap()
                AyuSettings.shared.update { settings in
                    set(&settings, snapped)
                }
            }

            let stack = UIStackView(arrangedSubviews: [top, slider])
            stack.axis = .vertical
            stack.spacing = 8.0
            self.refreshers.append { settings in
                if isDragging {
                    return
                }
                let value = get(settings)
                slider.value = value
                valueLabel.text = format(value)
            }
            return self.padded(stack)

        case let .segmented(title, options, get, set):
            let control = UISegmentedControl(items: options)
            control.ayuOn(.valueChanged) { [weak control] in
                guard let control else {
                    return
                }
                ayuMenuHaptic.tap()
                let index = control.selectedSegmentIndex
                AyuSettings.shared.update { settings in
                    set(&settings, index)
                }
            }
            let stack = UIStackView(arrangedSubviews: [self.makeTitleLabel(title, palette: palette), control])
            stack.axis = .vertical
            stack.spacing = 10.0
            self.refreshers.append { settings in
                let index = get(settings)
                if control.selectedSegmentIndex != index {
                    control.selectedSegmentIndex = index
                }
            }
            return self.padded(stack)

        case let .text(title, placeholder, get, set):
            let field = UITextField()
            field.textColor = palette.secondaryText
            field.tintColor = palette.accent
            field.font = UIFont.systemFont(ofSize: 17.0)
            field.textAlignment = .right
            field.returnKeyType = .done
            field.attributedPlaceholder = NSAttributedString(string: placeholder, attributes: [.foregroundColor: palette.secondaryText.withAlphaComponent(0.5)])
            field.setContentCompressionResistancePriority(.required, for: .horizontal)
            field.widthAnchor.constraint(greaterThanOrEqualToConstant: 80.0).isActive = true
            field.ayuOn(.editingChanged) { [weak field] in
                let value = field?.text ?? ""
                AyuSettings.shared.update { settings in
                    set(&settings, value)
                }
            }
            field.ayuOn(.editingDidEndOnExit) { [weak field] in
                field?.resignFirstResponder()
            }
            let stack = UIStackView(arrangedSubviews: [self.makeTitleLabel(title, palette: palette), field])
            stack.alignment = .center
            stack.spacing = 12.0
            self.refreshers.append { settings in
                if !field.isFirstResponder {
                    field.text = get(settings)
                }
            }
            return self.padded(stack)

        case let .color(title, get, set):
            let presets: [Int32] = [0x8B5CF6, 0x007AFF, 0x34C759, 0xFF3B30, 0xFF9500, 0xFF2D55, 0x30B0C7, 0xFFD60A, 0xFFFFFF, 0x000000]
            let swatches = UIStackView()
            swatches.spacing = 6.0
            swatches.distribution = .fillEqually
            var buttons: [(UIButton, Int32)] = []
            for preset in presets {
                let button = UIButton(type: .custom)
                button.backgroundColor = UIColor(rgb: UInt32(bitPattern: preset))
                button.layer.cornerRadius = 13.0
                button.layer.borderColor = palette.separator.cgColor
                button.layer.borderWidth = 1.0
                button.heightAnchor.constraint(equalToConstant: 26.0).isActive = true
                button.ayuOn(.touchUpInside) {
                    ayuMenuHaptic.tap()
                    AyuSettings.shared.update { settings in
                        set(&settings, preset)
                    }
                }
                swatches.addArrangedSubview(button)
                buttons.append((button, preset))
            }
            let stack = UIStackView(arrangedSubviews: [self.makeTitleLabel(title, palette: palette), swatches])
            stack.axis = .vertical
            stack.spacing = 10.0
            if #available(iOS 14.0, *) {
                let well = UIColorWell()
                well.supportsAlpha = false
                well.addTarget(self, action: #selector(self.ayuColorWellChanged(_:)), for: .valueChanged)
                self.colorWellSetters[ObjectIdentifier(well)] = { value in
                    AyuSettings.shared.update { settings in
                        set(&settings, value)
                    }
                }
                let customRow = UIStackView(arrangedSubviews: [self.makeTitleLabel("Свой цвет", palette: palette), well])
                customRow.spacing = 12.0
                customRow.alignment = .center
                stack.addArrangedSubview(customRow)
                self.refreshers.append { settings in
                    well.selectedColor = UIColor(rgb: UInt32(bitPattern: get(settings)))
                }
            }
            self.refreshers.append { settings in
                let current = get(settings)
                for (button, preset) in buttons {
                    button.layer.borderWidth = preset == current ? 3.0 : 1.0
                    button.layer.borderColor = preset == current ? palette.accent.cgColor : palette.separator.cgColor
                }
            }
            return self.padded(stack)

        case let .info(title, value):
            let valueLabel = UILabel()
            valueLabel.font = UIFont.systemFont(ofSize: 17.0)
            valueLabel.textColor = palette.secondaryText
            valueLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
            let stack = UIStackView(arrangedSubviews: [self.makeTitleLabel(title, palette: palette), valueLabel])
            stack.alignment = .center
            stack.spacing = 12.0
            self.refreshers.append { _ in
                valueLabel.text = value()
            }
            return self.padded(stack)

        case let .button(title, destructive, action):
            let button = UIButton(type: .system)
            button.setTitle(title, for: .normal)
            button.titleLabel?.font = UIFont.systemFont(ofSize: 17.0)
            button.contentHorizontalAlignment = .leading
            button.setTitleColor(destructive ? palette.destructive : palette.accent, for: .normal)
            button.ayuOn(.touchUpInside) {
                action()
            }
            return self.padded(self.withIcon(title, button))
        }
    }

    // MARK: - Actions

    /// Bubble corners are a stock Telegram appearance setting, so the slider
    /// writes through to it and every chat re-renders immediately.
    private func applyBubbleRadius(_ radius: Int32) {
        let _ = updatePresentationThemeSettingsInteractively(accountManager: self.context.sharedContext.accountManager, { current in
            var bubble = current.chatBubbleSettings
            bubble.mainRadius = radius
            bubble.auxiliaryRadius = min(bubble.auxiliaryRadius, max(radius, 2))
            return current.withUpdatedChatBubbleSettings(bubble)
        }).start()
    }

    private func showAlert(title: String, text: String, actions: [TextAlertAction]) {
        self.present(textAlertController(context: self.context, title: title, text: text, actions: actions), in: .window(.root))
    }

    private func showNotice(_ text: String) {
        self.showAlert(title: "WndrGram", text: text, actions: [TextAlertAction(type: .defaultAction, title: self.presentationData.strings.Common_OK, action: {})])
    }

    private func exportSettings() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(AyuSettings.current), let string = String(data: data, encoding: .utf8) else {
            return
        }
        UIPasteboard.general.string = string
        self.showNotice("Настройки скопированы в буфер обмена.")
    }

    private func importSettings() {
        guard let string = UIPasteboard.general.string, let data = string.data(using: .utf8), let imported = try? JSONDecoder().decode(AyuSettingsData.self, from: data) else {
            self.showNotice("В буфере обмена нет настроек WndrGram.")
            return
        }
        AyuSettings.shared.update { settings in
            settings = imported
        }
        self.showNotice("Настройки импортированы.")
    }

    private func confirmReset() {
        self.showAlert(title: "Сбросить настройки", text: "Все параметры WndrGram вернутся к значениям по умолчанию.", actions: [
            TextAlertAction(type: .genericAction, title: self.presentationData.strings.Common_Cancel, action: {}),
            TextAlertAction(type: .destructiveAction, title: "Сбросить", action: {
                AyuSettings.shared.resetToDefaults()
            })
        ])
    }

    private func confirmClearArchive() {
        self.showAlert(title: "Очистить архив", text: "Все сохранённые удалённые сообщения и история правок будут удалены с устройства. Это нельзя отменить.", actions: [
            TextAlertAction(type: .genericAction, title: self.presentationData.strings.Common_Cancel, action: {}),
            TextAlertAction(type: .destructiveAction, title: self.presentationData.strings.Common_Delete, action: {
                AyuMessageArchive.shared.clearAll()
            })
        ])
    }

    // MARK: - Content

    private var colorWellSetters: [ObjectIdentifier: (Int32) -> Void] = [:]

    @available(iOS 14.0, *)
    @objc private func ayuColorWellChanged(_ well: UIColorWell) {
        guard let color = well.selectedColor, let setter = self.colorWellSetters[ObjectIdentifier(well)] else {
            return
        }
        var r: CGFloat = 0.0
        var g: CGFloat = 0.0
        var b: CGFloat = 0.0
        var a: CGFloat = 0.0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        let value = (Int32(max(0.0, min(1.0, r)) * 255.0) << 16) | (Int32(max(0.0, min(1.0, g)) * 255.0) << 8) | Int32(max(0.0, min(1.0, b)) * 255.0)
        setter(value)
    }

    private func pushController(_ controller: ViewController) {
        (self.navigationController as? NavigationController)?.pushViewController(controller)
    }

    private func makeGroups() -> [AyuMenuGroup] {
        let context = self.context
        let percent: (Float) -> String = { "\(Int($0))%" }
        let points: (Float) -> String = { "\(Int($0))" }

        var groups: [AyuMenuGroup] = [
            AyuMenuGroup(title: "Режим призрака", footer: "Локально чаты и истории всё равно помечаются прочитанными — собеседник этого не видит.", rows: [
                .toggle(title: "Отправлять прочтения", subtitle: nil, get: { $0.sendReadMessages }, set: { $0.sendReadMessages = $1 }),
                .toggle(title: "Просмотры историй", subtitle: nil, get: { $0.sendReadStories }, set: { $0.sendReadStories = $1 }),
                .toggle(title: "Статус «онлайн»", subtitle: nil, get: { $0.sendOnlinePackets }, set: { $0.sendOnlinePackets = $1 }),
                .toggle(title: "Статус «печатает»", subtitle: "Также запись голосовых и выбор стикера", get: { $0.sendTypingStatus }, set: { $0.sendTypingStatus = $1 }),
                .toggle(title: "Прогресс загрузки", subtitle: nil, get: { $0.sendUploadProgress }, set: { $0.sendUploadProgress = $1 }),
                .toggle(title: "Уходить в офлайн сразу", subtitle: "Отправить offline при включении режима", get: { $0.sendOfflinePacketAfterOnline }, set: { $0.sendOfflinePacketAfterOnline = $1 }),
                .toggle(title: "Читать чат после ответа", subtitle: "Когда отвечаете, собеседник видит прочтение", get: { $0.markReadAfterAction }, set: { $0.markReadAfterAction = $1 }),
                .toggle(title: "Отправлять как отложенные", subtitle: "В призраке сообщения уходят через 12 секунд и не выдают онлайн", get: { $0.useScheduledMessages }, set: { $0.useScheduledMessages = $1 }),
                .toggle(title: "Спрашивать перед историей", subtitle: "Предлагать режим призрака перед просмотром", get: { $0.suggestGhostModeBeforeViewingStory }, set: { $0.suggestGhostModeBeforeViewingStory = $1 }),
                .segmented(title: "Отправлять без звука", options: ["Никогда", "Всегда", "В призраке"], get: { Int($0.sendWithoutSound.rawValue) }, set: { settings, index in
                    settings.sendWithoutSound = AyuSendWithoutSoundOption(rawValue: Int32(index)) ?? .never
                })
            ]),
            AyuMenuGroup(title: "Удалённые и изменённые", footer: "Всё хранится только на этом устройстве и никуда не выгружается.", rows: [
                .toggle(title: "Сохранять удалённые", subtitle: nil, get: { $0.saveDeletedMessages }, set: { $0.saveDeletedMessages = $1 }),
                .toggle(title: "Сохранять историю правок", subtitle: nil, get: { $0.saveMessagesHistory }, set: { $0.saveMessagesHistory = $1 }),
                .toggle(title: "Сохранять медиа", subtitle: nil, get: { $0.saveDeletedMedia }, set: { $0.saveDeletedMedia = $1 }),
                .toggle(title: "Одноразовые медиа", subtitle: "Фото, видео, кружки и голосовые с таймером не исчезают и открываются повторно", get: { $0.saveSelfDestructingMedia }, set: { $0.saveSelfDestructingMedia = $1 }),
                .toggle(title: "Включая ботов", subtitle: nil, get: { $0.saveForBots }, set: { $0.saveForBots = $1 }),
                .segmented(title: "Хранить", options: ["Всегда", "7 дн", "30 дн", "90 дн", "Год"], get: { settings in
                    return [0, 7, 30, 90, 365].firstIndex(of: settings.historyRetentionDays) ?? 0
                }, set: { settings, index in
                    let options: [Int32] = [0, 7, 30, 90, 365]
                    settings.historyRetentionDays = options[max(0, min(options.count - 1, index))]
                })
            ]),
            AyuMenuGroup(title: "Вид удалённых", footer: nil, rows: [
                .toggle(title: "Показывать в чате", subtitle: nil, get: { $0.showDeletedMessages }, set: { $0.showDeletedMessages = $1 }),
                .toggle(title: "Полупрозрачные", subtitle: nil, get: { $0.semiTransparentDeletedMessages }, set: { $0.semiTransparentDeletedMessages = $1 }),
                .slider(title: "Непрозрачность", range: 10 ... 100, step: 5, format: percent, get: { Float($0.deletedMessageOpacity) }, set: { $0.deletedMessageOpacity = Int32($1) }),
                .toggle(title: "Значок корзины у удалённых", subtitle: nil, get: { $0.showDeletedIcon }, set: { $0.showDeletedIcon = $1 }),
                .toggle(title: "Значок карандаша у изменённых", subtitle: nil, get: { $0.showEditedIcon }, set: { $0.showEditedIcon = $1 }),
                .text(title: "Метка удалённого", placeholder: "нет", get: { $0.deletedMark }, set: { $0.deletedMark = $1 }),
                .text(title: "Метка изменённого", placeholder: "нет", get: { $0.editedMark }, set: { $0.editedMark = $1 })
            ]),
            AyuMenuGroup(title: "Дизайн", footer: "Подсветка применяется ко всем стеклянным элементам Liquid Glass. Классические панели и хвостики применяются после перезапуска.", rows: [
                .slider(title: "Скорость анимаций", range: 25 ... 300, step: 25, format: { value in
                    return String(format: "%.2g×", Double(value) / 100.0)
                }, get: { Float($0.animationSpeed) }, set: { $0.animationSpeed = Int32($1) }),
                .toggle(title: "Своя подсветка стекла", subtitle: nil, get: { $0.glassTintEnabled }, set: { $0.glassTintEnabled = $1 }),
                .color(title: "Цвет стекла", get: { $0.glassTintColor }, set: { $0.glassTintColor = $1 }),
                .toggle(title: "Плоские панели (без стекла)", subtitle: "Шапка, поле ввода, вкладки и кнопки — сплошной фон", get: { $0.flatPanels }, set: { $0.flatPanels = $1 }),
                .slider(title: "Непрозрачность панелей", range: 0 ... 100, step: 5, format: { "\(Int($0))%" }, get: { Float($0.flatPanelsAlpha) }, set: { $0.flatPanelsAlpha = Int32($1) }),
                .slider(title: "Скругление панелей", range: 0 ... 100, step: 5, format: { "\(Int($0))%" }, get: { Float($0.panelRoundness) }, set: { $0.panelRoundness = Int32($1) }),
                .slider(title: "Насыщенность стекла", range: 0 ... 100, step: 5, format: { "\(Int($0))%" }, get: { Float($0.glassTintAlpha) }, set: { $0.glassTintAlpha = Int32($1) })
            ]),
            AyuMenuGroup(title: "Внешний вид", footer: nil, rows: [
                .button(title: "Палитра — все цвета приложения", destructive: false, action: { [weak self] in
                    self?.pushController(AyuPaletteController(context: context))
                }),
                .button(title: "Оформление и темы", destructive: false, action: { [weak self] in
                    self?.pushController(themeSettingsController(context: context))
                }),
                .button(title: "Создать свою тему (все цвета)", destructive: false, action: { [weak self] in
                    guard let self else {
                        return
                    }
                    self.pushController(editThemeController(context: context, mode: .create(self.presentationData.theme, nil)))
                }),
                .toggle(title: "Время у каждого сообщения", subtitle: "Иначе время только у последнего в серии", get: { $0.showTimeOnEveryMessage }, set: { $0.showTimeOnEveryMessage = $1 }),
                .toggle(title: "Секунды во времени", subtitle: nil, get: { $0.showMessageSeconds }, set: { $0.showMessageSeconds = $1 }),
                .slider(title: "Скругление пузырей", range: 0 ... 20, step: 1, format: points, get: { Float($0.messageBubbleRadius) }, set: { $0.messageBubbleRadius = Int32($1) }),
                .button(title: "Форма аватарок", destructive: false, action: { [weak self] in
                    self?.pushController(AyuAvatarShapeController(context: context))
                }),
                .toggle(title: "Пастельные цвета аватарок", subtitle: "Градиенты для аватарок с буквами", get: { $0.avatarPastelColors }, set: { $0.avatarPastelColors = $1 }),
                .slider(title: "Скругление аватарок", range: 0 ... 50, step: 5, format: { value in
                    return value >= 50 ? "Круг" : "\(Int(value))%"
                }, get: { Float($0.avatarRoundness) }, set: { $0.avatarRoundness = Int32($1) }),
                .segmented(title: "ID в профиле", options: ["Скрыт", "Bot API", "Telegram"], get: { Int($0.showPeerId.rawValue) }, set: { settings, index in
                    settings.showPeerId = AyuPeerIdDisplay(rawValue: Int32(index)) ?? .botApi
                }),
                .toggle(title: "Без хвостиков у пузырей", subtitle: "Нужен перезапуск", get: { $0.removeMessageTail }, set: { $0.removeMessageTail = $1 }),
                .toggle(title: "Раскрывать спойлеры", subtitle: "Текст и медиа под спойлером видны сразу", get: { $0.revealSpoilers }, set: { $0.revealSpoilers = $1 }),
                .toggle(title: "Фильтр «залго»-текста", subtitle: "Убирает нагромождения символов в сообщениях", get: { $0.filterZalgo }, set: { $0.filterZalgo = $1 }),
                .toggle(title: "Скрыть Premium-звёздочки", subtitle: "Значок Premium у других рядом с именем", get: { $0.hidePremiumBadges }, set: { $0.hidePremiumBadges = $1 }),
                .toggle(title: "Подтверждать звонки", subtitle: "Спрашивать перед звонком, чтобы не позвонить случайно", get: { $0.callConfirmation }, set: { $0.callConfirmation = $1 }),
                .toggle(title: "Реакция двойным тапом", subtitle: "Выключи, чтобы не ставить реакции случайно", get: { $0.doubleTapReaction }, set: { $0.doubleTapReaction = $1 }),
                .toggle(title: "Пересылать без автора", subtitle: "По умолчанию скрывать имя отправителя", get: { $0.forwardHideNamesByDefault }, set: { $0.forwardHideNamesByDefault = $1 }),
                .toggle(title: "Скрыть превью ссылок", subtitle: "Карточки сайтов под сообщениями", get: { $0.hideLinkPreviews }, set: { $0.hideLinkPreviews = $1 }),
                .toggle(title: "Скрыть премиум-статусы", subtitle: "Эмодзи-статусы у других рядом с именем", get: { $0.hidePremiumStatuses }, set: { $0.hidePremiumStatuses = $1 }),
                .toggle(title: "Без чужих обоев в чатах", subtitle: "Обои, которые поставил собеседник", get: { $0.disableCustomBackgrounds }, set: { $0.disableCustomBackgrounds = $1 }),
                .toggle(title: "Реакции в каналах", subtitle: nil, get: { $0.showChannelReactions }, set: { $0.showChannelReactions = $1 }),
                .toggle(title: "Реакции в группах", subtitle: nil, get: { $0.showGroupReactions }, set: { $0.showGroupReactions = $1 }),
                .toggle(title: "Реакции в личных чатах", subtitle: nil, get: { $0.showPrivateReactions }, set: { $0.showPrivateReactions = $1 }),
                .toggle(title: "Скрыть папку «Все чаты»", subtitle: nil, get: { $0.hideAllChatsFolder }, set: { $0.hideAllChatsFolder = $1 }),
                .toggle(title: "Скрыть истории", subtitle: nil, get: { $0.disableStories }, set: { $0.disableStories = $1 }),
                .toggle(title: "Скрыть рекламу", subtitle: "Спонсорские сообщения в каналах", get: { $0.disableAds }, set: { $0.disableAds = $1 }),
                .toggle(title: "Скрыть похожие каналы", subtitle: "Блок рекомендаций в каналах", get: { $0.collapseSimilarChannels }, set: { $0.collapseSimilarChannels = $1 }),
                .toggle(title: "Скрыть счётчики", subtitle: "Значок на иконке и на вкладке «Чаты»", get: { $0.hideNotificationCounters }, set: { $0.hideNotificationCounters = $1 })
            ]),
            AyuMenuGroup(title: "Поведение", footer: nil, rows: [
                .toggle(title: "«Повторить» в меню сообщения", subtitle: "Отправить сообщение ещё раз от себя", get: { $0.showRepeatInContextMenu }, set: { $0.showRepeatInContextMenu = $1 }),
                .toggle(title: "«Детали» в меню сообщения", subtitle: "ID, даты, размер файла", get: { $0.showDetailsInContextMenu }, set: { $0.showDetailsInContextMenu = $1 }),
                .toggle(title: "Расшифровка голосовых без Premium", subtitle: "Распознавание речи прямо на iPhone, бесплатно и без лимитов", get: { $0.localVoiceTranscription }, set: { $0.localVoiceTranscription = $1 }),
                .toggle(title: "Перевод чатов на устройстве", subtitle: "Переводчик Apple, бесплатно, iOS 18+", get: { $0.localTranslation }, set: { $0.localTranslation = $1 }),
                .toggle(title: "Скорость 2.5× и 3×", subtitle: "Для голосовых, кружков и музыки", get: { $0.extendedPlaybackSpeeds }, set: { $0.extendedPlaybackSpeeds = $1 }),
                .toggle(title: "Без предупреждения о ссылках", subtitle: "Открывать скрытые ссылки сразу", get: { $0.disableOpenLinkWarning }, set: { $0.disableOpenLinkWarning = $1 }),
                .toggle(title: "Подтверждать стикеры", subtitle: nil, get: { $0.stickerConfirmation }, set: { $0.stickerConfirmation = $1 }),
                .toggle(title: "Подтверждать GIF", subtitle: nil, get: { $0.gifConfirmation }, set: { $0.gifConfirmation = $1 }),
                .toggle(title: "Подтверждать голосовые", subtitle: nil, get: { $0.voiceConfirmation }, set: { $0.voiceConfirmation = $1 }),
                .toggle(title: "Подтверждать кружки", subtitle: nil, get: { $0.roundConfirmation }, set: { $0.roundConfirmation = $1 }),
                .toggle(title: "Без приветственного стикера", subtitle: nil, get: { $0.disableGreetingSticker }, set: { $0.disableGreetingSticker = $1 }),
                .toggle(title: "Безлимит недавних стикеров", subtitle: nil, get: { $0.unlimitedRecentStickers }, set: { $0.unlimitedRecentStickers = $1 }),
                .toggle(title: "Локальный Premium", subtitle: "Открывает Premium-интерфейс только на этом устройстве. Нужен перезапуск.", get: { $0.localPremium }, set: { $0.localPremium = $1 })
            ]),
            AyuMenuGroup(title: "Приватность", footer: "Режим стримера скрывает интерфейс на скриншотах и записи экрана.", rows: [
                .toggle(title: "Размытие в переключателе приложений", subtitle: nil, get: { $0.privacyScreenInAppSwitcher }, set: { $0.privacyScreenInAppSwitcher = $1 }),
                .toggle(title: "Режим стримера", subtitle: nil, get: { $0.streamerMode }, set: { $0.streamerMode = $1 }),
                .toggle(title: "Не читать чат из уведомления", subtitle: nil, get: { $0.keepUnreadOnNotificationOpen }, set: { $0.keepUnreadOnNotificationOpen = $1 })
            ]),
            AyuMenuGroup(title: "Скинченджер подарков", footer: "Выбери любой подарок и «подари» его себе — он появится в твоём профиле бесплатно. Видно только на этом устройстве.", rows: [
                .toggle(title: "Локальные подарки в профиле", subtitle: nil, get: { $0.localGifts }, set: { $0.localGifts = $1 }),
                .button(title: "Добавить подарки", destructive: false, action: { [weak self] in
                    guard let self else {
                        return
                    }
                    if !AyuSettings.current.localGifts {
                        AyuSettings.shared.update { settings in
                            settings.localGifts = true
                        }
                    }
                    self.pushController(context.sharedContext.makeGiftOptionsController(context: context, peerId: context.account.peerId, premiumOptions: [], hasBirthday: false, completion: nil))
                }),
                .info(title: "Добавлено подарков", value: {
                    return "\(AyuLocalGifts.count)"
                }),
                .button(title: "Удалить локальные подарки", destructive: true, action: {
                    AyuLocalGifts.removeAll()
                })
            ]),
            AyuMenuGroup(title: "Хранилище", footer: nil, rows: [
                .button(title: "Открыть архив сообщений", destructive: false, action: { [weak self] in
                    guard let self else {
                        return
                    }
                    presentAyuArchive(context: self.context, push: { [weak self] controller in
                        let _ = (self?.navigationController as? NavigationController)?.pushViewController(controller)
                    })
                }),
                .toggle(title: "Face ID для архива", subtitle: nil, get: { $0.lockMessageArchive }, set: { $0.lockMessageArchive = $1 }),
                .info(title: "Размер архива", value: {
                    let bytes = AyuMessageArchive.shared.diskUsage()
                    if bytes <= 0 {
                        return "Пусто"
                    }
                    return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
                }),
                .button(title: "Очистить архив", destructive: true, action: { [weak self] in
                    self?.confirmClearArchive()
                })
            ])
        ]

        groups.append(AyuMenuGroup(title: "Список чатов и вкладки", footer: "Скрытый архив можно вернуть только здесь. Вместо скрытой панели вкладок в шапке появится кнопка настроек.", rows: [
            .segmented(title: "Заголовок списка чатов", options: ["Чаты", "WndrGram", "@имя", "Имя"], get: { Int($0.chatListTitleMode) }, set: { $0.chatListTitleMode = Int32($1) }),
            .toggle(title: "Без «Соединение…» в шапке", subtitle: nil, get: { $0.hideHeaderConnectionStatus }, set: { $0.hideHeaderConnectionStatus = $1 }),
            .toggle(title: "Без эмодзи-статуса в шапке", subtitle: nil, get: { $0.hideHeaderEmojiStatus }, set: { $0.hideHeaderEmojiStatus = $1 }),
            .toggle(title: "Скрыть архив", subtitle: "Строка архива в списке чатов", get: { $0.hideArchiveRow }, set: { $0.hideArchiveRow = $1 }),
            .toggle(title: "Скрыть черновики-ответы", subtitle: "Черновик без текста не показывается в списке", get: { $0.hideEmptyDrafts }, set: { $0.hideEmptyDrafts = $1 }),
            .toggle(title: "Скрыть спонсора прокси", subtitle: nil, get: { $0.hideProxySponsor }, set: { $0.hideProxySponsor = $1 }),
            .toggle(title: "Скрыть напоминания о днях рождения", subtitle: nil, get: { $0.hideBirthdayNotices }, set: { $0.hideBirthdayNotices = $1 }),
            .toggle(title: "Нейтральная кнопка нового чата", subtitle: nil, get: { $0.neutralComposeButton }, set: { $0.neutralComposeButton = $1 }),
            .toggle(title: "Серый индикатор офлайна", subtitle: "Точка на аватарке и у тех, кто не в сети", get: { $0.showOfflineIndicator }, set: { $0.showOfflineIndicator = $1 }),
            .toggle(title: "Свечение аватарок", subtitle: nil, get: { $0.avatarGlow }, set: { $0.avatarGlow = $1 }),
            .toggle(title: "Снег", subtitle: "В списке чатов и на обоях чатов", get: { $0.snowfall }, set: { $0.snowfall = $1 }),
            .toggle(title: "Без камеры историй по свайпу", subtitle: nil, get: { $0.disableStoryCameraSwipe }, set: { $0.disableStoryCameraSwipe = $1 }),
            .toggle(title: "Скрыть панель вкладок", subtitle: "Только в списке чатов", get: { $0.hideTabBar }, set: { $0.hideTabBar = $1 }),
            .toggle(title: "Скрыть вкладку «Контакты»", subtitle: nil, get: { $0.hideContactsTab }, set: { $0.hideContactsTab = $1 }),
            .toggle(title: "Скрыть вкладку «Звонки»", subtitle: nil, get: { $0.hideCallsTab }, set: { $0.hideCallsTab = $1 })
        ]))
        groups.append(AyuMenuGroup(title: "Профили", footer: nil, rows: [
            .toggle(title: "Дата-центр", subtitle: nil, get: { $0.showProfileDC }, set: { $0.showProfileDC = $1 }),
            .toggle(title: "Дата регистрации", subtitle: "Точная, если известна, иначе примерная по ID", get: { $0.showRegistrationDate }, set: { $0.showRegistrationDate = $1 }),
            .toggle(title: "Дата создания чата", subtitle: nil, get: { $0.showChatCreationDate }, set: { $0.showChatCreationDate = $1 }),
            .toggle(title: "Взаимный контакт", subtitle: nil, get: { $0.showMutualContact }, set: { $0.showMutualContact = $1 }),
            .toggle(title: "Относительное время захода", subtitle: "«Был(а) 2 часа назад» вместо точного времени", get: { $0.relativeLastSeen }, set: { $0.relativeLastSeen = $1 }),
            .toggle(title: "Скрыть сторонние верификации", subtitle: nil, get: { $0.hideThirdPartyVerification }, set: { $0.hideThirdPartyVerification = $1 }),
            .toggle(title: "Скрыть номера в шапке чата", subtitle: nil, get: { $0.hidePhoneInChatTitle }, set: { $0.hidePhoneInChatTitle = $1 }),
            .toggle(title: "Скрыть свой номер", subtitle: nil, get: { $0.hideOwnPhoneNumber }, set: { $0.hideOwnPhoneNumber = $1 })
        ]))
        groups.append(AyuMenuGroup(title: "Локальный вид профиля", footer: "Видно только на этом устройстве. На сервер ничего не отправляется, реальный баланс и номер не меняются.", rows: [
            .toggle(title: "Включить локальный вид", subtitle: nil, get: { $0.localProfileEnabled }, set: { $0.localProfileEnabled = $1 }),
            .text(title: "Показываемый номер", placeholder: "как есть", get: { $0.localProfilePhone }, set: { $0.localProfilePhone = $1 }),
            .text(title: "Показываемый ID", placeholder: "как есть", get: { $0.localProfileId }, set: { $0.localProfileId = $1 }),
            .text(title: "Уровень рейтинга", placeholder: "как есть", get: { $0.localProfileRating }, set: { $0.localProfileRating = $1 }),
            .text(title: "Доп. юзернеймы", placeholder: "через запятую", get: { $0.localProfileUsernames }, set: { $0.localProfileUsernames = $1 }),
            .text(title: "Метка в профиле", placeholder: "нет", get: { $0.localProfileLabel }, set: { $0.localProfileLabel = $1 }),
            .text(title: "Баланс GRAM", placeholder: "как есть", get: { $0.localProfileBalance }, set: { $0.localProfileBalance = $1 }),
            .toggle(title: "Галочка верификации", subtitle: nil, get: { $0.localProfileVerified }, set: { $0.localProfileVerified = $1 })
        ]))
        groups.append(AyuMenuGroup(title: "Аккаунты", footer: nil, rows: [
            .toggle(title: "До 500 аккаунтов", subtitle: nil, get: { $0.raiseAccountLimit }, set: { $0.raiseAccountLimit = $1 }),
            .toggle(title: "Кнопка «Добавить аккаунт»", subtitle: "Вверху настроек, даже если аккаунт один", get: { $0.addAccountOnTop }, set: { $0.addAccountOnTop = $1 })
        ]))
        groups.append(AyuMenuGroup(title: "Лишнее в чатах", footer: nil, rows: [
            .toggle(title: "Скрыть кнопку подарка", subtitle: "В поле ввода", get: { $0.hideGiftButton }, set: { $0.hideGiftButton = $1 }),
            .toggle(title: "Скрыть ИИ-кнопки", subtitle: "Редактор текста и сводки", get: { $0.hideAIControls }, set: { $0.hideAIControls = $1 }),
            .toggle(title: "Скрыть плашку автоматизации", subtitle: "«Этим чатом управляет бот»", get: { $0.hideAutomationBanners }, set: { $0.hideAutomationBanners = $1 }),
            .toggle(title: "Скрыть служебные сообщения", subtitle: "Вступления, закрепы, смена названия. Крайние в загруженном отрезке остаются.", get: { $0.hideServiceMessages }, set: { $0.hideServiceMessages = $1 })
        ]))

        // Built separately: one literal with everything is slow to type-check.
        let chatExtraRows: [AyuMenuRow] = [
                .toggle(title: "Скрыть «через @бота»", subtitle: "Пометка inline-бота у сообщений", get: { $0.hideViaBot }, set: { $0.hideViaBot = $1 }),
                .toggle(title: "Дата оригинала у пересланных", subtitle: nil, get: { $0.showForwardDate }, set: { $0.showForwardDate = $1 }),
                .toggle(title: "Результаты опроса до голосования", subtitle: nil, get: { $0.showPollResultsBeforeVoting }, set: { $0.showPollResultsBeforeVoting = $1 }),
                .toggle(title: "Счётчик пересылок в каналах", subtitle: nil, get: { $0.showChannelForwardCount }, set: { $0.showChannelForwardCount = $1 }),
                .toggle(title: "Широкие посты в каналах", subtitle: "Без кнопки «Поделиться» сбоку", get: { $0.wideChannelPosts }, set: { $0.wideChannelPosts = $1 }),
                .toggle(title: "Скрыть нижнюю кнопку канала", subtitle: "Кнопка «Убрать звук» в своих каналах", get: { $0.hideChannelBottomButton }, set: { $0.hideChannelBottomButton = $1 }),
                .toggle(title: "Без цветных ответов", subtitle: nil, get: { $0.disableColoredReplies }, set: { $0.disableColoredReplies = $1 }),
                .toggle(title: "Скрыть платные реакции", subtitle: nil, get: { $0.hidePaidReactions }, set: { $0.hidePaidReactions = $1 }),
                .toggle(title: "Подтверждать реакции без вступления", subtitle: "В каналах и группах, где вы не состоите", get: { $0.confirmReactionsInUnjoinedChats }, set: { $0.confirmReactionsInUnjoinedChats = $1 }),
                .toggle(title: "Подтверждать ссылки Telegram", subtitle: nil, get: { $0.confirmTelegramLinks }, set: { $0.confirmTelegramLinks = $1 }),
                .toggle(title: "«В начало чата»", subtitle: "В меню по долгому нажатию на аватар чата", get: { $0.jumpToStartInChatMenu }, set: { $0.jumpToStartInChatMenu = $1 }),
                .toggle(title: "«Выбрать все от автора»", subtitle: "В меню сообщения, до 1000 последних", get: { $0.selectAuthorMessages }, set: { $0.selectAuthorMessages = $1 }),
                .toggle(title: "Копировать кнопки ботов", subtitle: "Долгое нажатие: название и callback-данные", get: { $0.copyBotButtons }, set: { $0.copyBotButtons = $1 }),
                .toggle(title: "«Скрыть этого человека»", subtitle: "В меню сообщения групп; видно только вам", get: { $0.hideUsersInContextMenu }, set: { $0.hideUsersInContextMenu = $1 }),
                .toggle(title: "Скрывать сообщения заблокированных", subtitle: "В группах и каналах", get: { $0.hideBlockedMessages }, set: { $0.hideBlockedMessages = $1 }),
                .toggle(title: "Сохранение из защищённых чатов", subtitle: "Копирование, сохранение и скриншоты; текст пересылается копией", get: { $0.allowProtectedContent }, set: { $0.allowProtectedContent = $1 })
        ]
        let mediaExtraRows: [AyuMenuRow] = [
                .slider(title: "Размер стикеров", range: 25 ... 200, step: 5, format: percent, get: { Float($0.stickerScale) }, set: { $0.stickerScale = Int32($1) }),
                .slider(title: "Скругление стикеров", range: 0 ... 60, step: 2, format: points, get: { Float($0.stickerCornerRadius) }, set: { $0.stickerCornerRadius = Int32($1) }),
                .slider(title: "Перемотка двойным тапом", range: 0 ... 60, step: 5, format: { value in
                    return value < 1.0 ? "Выкл" : "\(Int(value)) с"
                }, get: { Float($0.doubleTapSeekSeconds) }, set: { $0.doubleTapSeekSeconds = Int32($1) }),
                .segmented(title: "Камера кружков", options: ["Передняя", "Задняя", "Последняя"], get: { Int($0.roundVideoCamera) }, set: { $0.roundVideoCamera = Int32(max(0, $1)) }),
                .segmented(title: "Ускорение загрузки", options: ["Выкл", "Среднее", "Сильное"], get: { Int($0.downloadBoost) }, set: { $0.downloadBoost = Int32(max(0, $1)) }),
                .toggle(title: "Скрыть время у стикеров", subtitle: nil, get: { $0.hideStickerTime }, set: { $0.hideStickerTime = $1 }),
                .toggle(title: "Только добавленные стикеры", subtitle: "Без наборов группы и рекомендаций", get: { $0.onlyAddedStickers }, set: { $0.onlyAddedStickers = $1 }),
                .toggle(title: "Скрыть популярные наборы", subtitle: "Стикеры и эмодзи в тренде", get: { $0.hideTrendingPacks }, set: { $0.hideTrendingPacks = $1 }),
                .toggle(title: "Перемотка GIF", subtitle: nil, get: { $0.gifScrubber }, set: { $0.gifScrubber = $1 }),
                .toggle(title: "Копировать фото и кадр видео", subtitle: "В меню просмотра медиа", get: { $0.copyMediaInGallery }, set: { $0.copyMediaInGallery = $1 }),
                .toggle(title: "Встроенный микрофон", subtitle: "Для голосовых, даже с наушниками", get: { $0.forceBuiltInMicrophone }, set: { $0.forceBuiltInMicrophone = $1 }),
                .toggle(title: "Не включать следующее голосовое", subtitle: "И следующий кружок", get: { $0.disableVoiceAutoplay }, set: { $0.disableVoiceAutoplay = $1 }),
                .toggle(title: "Пауза голосовых в фоне", subtitle: nil, get: { $0.pauseVoiceInBackground }, set: { $0.pauseVoiceInBackground = $1 }),
                .toggle(title: "«Отправить как голосовое»", subtitle: "В меню музыкального файла", get: { $0.audioToVoiceInContextMenu }, set: { $0.audioToVoiceInContextMenu = $1 }),
                .toggle(title: "Скорость загрузки файлов", subtitle: nil, get: { $0.showTransferSpeed }, set: { $0.showTransferSpeed = $1 }),
                .toggle(title: "Ускорить отправку файлов", subtitle: nil, get: { $0.uploadBoost }, set: { $0.uploadBoost = $1 }),
                .toggle(title: "Звонки через TCP-серверы", subtitle: "Без P2P; помогает при блокировке UDP", get: { $0.callsUseTCP }, set: { $0.callsUseTCP = $1 })
        ]
        let messageFilterRows: [AyuMenuRow] = [
                .text(title: "Фильтр (regex)", placeholder: "нет", get: { $0.messageFilterPattern }, set: { $0.messageFilterPattern = $1 }),
                .toggle(title: "Фильтр в личных чатах", subtitle: nil, get: { $0.messageFilterInPrivateChats }, set: { $0.messageFilterInPrivateChats = $1 }),
                .info(title: "Скрыто людей", value: {
                    return "\(AyuSettings.current.hiddenPeerIds.count)"
                }),
                .button(title: "Показать всех скрытых", destructive: false, action: {
                    AyuSettings.shared.update { settings in
                        settings.hiddenPeerIds = []
                    }
                })
        ]
        groups.append(AyuMenuGroup(title: "Чаты и сообщения", footer: "Вид сообщений обновится при следующем открытии чата.", rows: chatExtraRows))
        groups.append(AyuMenuGroup(title: "Скрытие сообщений", footer: "Сообщения, подходящие под выражение, и сообщения скрытых людей не показываются в группах и каналах. Варианты разделяются знаком |. Видно только вам.", rows: messageFilterRows))
        groups.append(AyuMenuGroup(title: "Стикеры, медиа и сеть", footer: nil, rows: mediaExtraRows))

        var configRows: [AyuMenuRow] = [
            .button(title: "Экспорт настроек в буфер", destructive: false, action: { [weak self] in
                self?.exportSettings()
            }),
            .button(title: "Импорт настроек из буфера", destructive: false, action: { [weak self] in
                self?.importSettings()
            }),
            .button(title: "Сбросить всё", destructive: true, action: { [weak self] in
                self?.confirmReset()
            })
        ]
        if let openDebugMenu = self.openDebugMenu {
            configRows.append(.button(title: "Отладочное меню Telegram", destructive: false, action: {
                openDebugMenu()
            }))
        }
        groups.append(AyuMenuGroup(title: "Конфигурация", footer: "Настройки — обычный JSON: им можно поделиться или сохранить в заметки.", rows: configRows))

        return groups
    }
}

/// Closure-based control events that work on iOS 13 (`UIControl.addAction`
/// is iOS 14+). Handlers live as long as the control.
private final class AyuControlHandler: NSObject {
    private let action: () -> Void

    init(_ action: @escaping () -> Void) {
        self.action = action
    }

    @objc func fire() {
        self.action()
    }
}

private var ayuControlHandlersKey: UInt8 = 0

private extension UIControl {
    func ayuOn(_ events: UIControl.Event, _ action: @escaping () -> Void) {
        let handler = AyuControlHandler(action)
        self.addTarget(handler, action: #selector(AyuControlHandler.fire), for: events)
        var handlers = (objc_getAssociatedObject(self, &ayuControlHandlersKey) as? [AyuControlHandler]) ?? []
        handlers.append(handler)
        objc_setAssociatedObject(self, &ayuControlHandlersKey, handlers, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
}

private let ayuMenuIcons: [String: (String, UInt32)] = [
    "Свой цвет": ("eyedropper", 0xAF52DE),
    "Заголовок списка чатов": ("textformat.size", 0x007AFF),
    "Без «Соединение…» в шапке": ("wifi.slash", 0x8E8E93),
    "Без эмодзи-статуса в шапке": ("face.smiling", 0xAF52DE),
    "Скрыть архив": ("archivebox.fill", 0x8E8E93),
    "Скрыть черновики-ответы": ("arrowshape.turn.up.left.fill", 0xFF9500),
    "Скрыть спонсора прокси": ("shield.slash.fill", 0xFF3B30),
    "Скрыть напоминания о днях рождения": ("gift.fill", 0xFF2D55),
    "Нейтральная кнопка нового чата": ("square.and.pencil", 0x8E8E93),
    "Серый индикатор офлайна": ("circle.fill", 0x8E8E93),
    "Свечение аватарок": ("sun.max.fill", 0xFFD60A),
    "Снег": ("snowflake", 0x5AC8FA),
    "Без камеры историй по свайпу": ("camera.fill", 0x5856D6),
    "Скрыть панель вкладок": ("dock.rectangle", 0x8E8E93),
    "Скрыть вкладку «Контакты»": ("person.2.fill", 0x007AFF),
    "Скрыть вкладку «Звонки»": ("phone.fill", 0x34C759),
    "Дата-центр": ("server.rack", 0x5856D6),
    "Дата регистрации": ("calendar.badge.clock", 0x007AFF),
    "Дата создания чата": ("calendar.badge.plus", 0x34C759),
    "Взаимный контакт": ("person.2.circle.fill", 0x30B0C7),
    "Относительное время захода": ("clock.arrow.circlepath", 0xFF9500),
    "Скрыть сторонние верификации": ("checkmark.seal.fill", 0xFF3B30),
    "Скрыть номера в шапке чата": ("phone.down.fill", 0x8E8E93),
    "Включить локальный вид": ("theatermasks.fill", 0xAF52DE),
    "Показываемый номер": ("phone.circle.fill", 0x34C759),
    "Показываемый ID": ("number", 0x5856D6),
    "Уровень рейтинга": ("star.circle.fill", 0xFF9500),
    "Доп. юзернеймы": ("at", 0x007AFF),
    "Метка в профиле": ("tag.circle.fill", 0xFF3B30),
    "Баланс GRAM": ("creditcard.fill", 0x30B0C7),
    "Галочка верификации": ("checkmark.seal", 0x007AFF),
    "До 500 аккаунтов": ("person.3.fill", 0x007AFF),
    "Кнопка «Добавить аккаунт»": ("person.crop.circle.badge.plus", 0x34C759),
    "Скрыть кнопку подарка": ("gift.circle.fill", 0xFF2D55),
    "Скрыть ИИ-кнопки": ("wand.and.stars", 0xAF52DE),
    "Скрыть плашку автоматизации": ("gearshape.2.fill", 0x8E8E93),
    "Скрыть служебные сообщения": ("text.badge.minus", 0x8E8E93),
    "Скрыть «через @бота»": ("cpu", 0x8E8E93),
    "Дата оригинала у пересланных": ("calendar.badge.clock", 0x007AFF),
    "Результаты опроса до голосования": ("chart.bar.fill", 0x34C759),
    "Счётчик пересылок в каналах": ("arrowshape.turn.up.right.fill", 0x30B0C7),
    "Широкие посты в каналах": ("arrow.left.and.right", 0x5856D6),
    "Скрыть нижнюю кнопку канала": ("rectangle.bottomthird.inset.filled", 0x8E8E93),
    "Без цветных ответов": ("paintbrush.fill", 0xFF9500),
    "Скрыть платные реакции": ("star.slash.fill", 0xFF9500),
    "Подтверждать реакции без вступления": ("heart.slash.fill", 0xFF2D55),
    "Подтверждать ссылки Telegram": ("link.circle.fill", 0x007AFF),
    "«В начало чата»": ("arrow.up.to.line", 0x34C759),
    "«Выбрать все от автора»": ("checkmark.circle.fill", 0x007AFF),
    "Копировать кнопки ботов": ("doc.on.doc.fill", 0x5856D6),
    "«Скрыть этого человека»": ("eye.slash.fill", 0xFF3B30),
    "Скрывать сообщения заблокированных": ("hand.raised.fill", 0xFF3B30),
    "Сохранение из защищённых чатов": ("lock.open.fill", 0xFF9500),
    "Скрыть время у стикеров": ("clock.badge.xmark", 0x8E8E93),
    "Только добавленные стикеры": ("square.grid.2x2.fill", 0x34C759),
    "Скрыть популярные наборы": ("flame", 0xFF9500),
    "Перемотка GIF": ("slider.horizontal.below.rectangle", 0x30B0C7),
    "Копировать фото и кадр видео": ("photo.on.rectangle", 0x007AFF),
    "Встроенный микрофон": ("mic.circle.fill", 0xFF3B30),
    "Не включать следующее голосовое": ("forward.end.fill", 0x5856D6),
    "Пауза голосовых в фоне": ("pause.circle.fill", 0xFF9500),
    "«Отправить как голосовое»": ("waveform.circle.fill", 0x34C759),
    "Скорость загрузки файлов": ("speedometer", 0x30B0C7),
    "Ускорить отправку файлов": ("arrow.up.circle.fill", 0x34C759),
    "Звонки через TCP-серверы": ("phone.connection.fill", 0x007AFF),
    "Размер стикеров": ("arrow.up.left.and.arrow.down.right", 0xFF9500),
    "Скругление стикеров": ("app.fill", 0xAF52DE),
    "Перемотка двойным тапом": ("goforward", 0x007AFF),
    "Камера кружков": ("camera.fill", 0x5856D6),
    "Ускорение загрузки": ("arrow.down.circle.fill", 0x34C759),
    "Фильтр (regex)": ("line.3.horizontal.decrease.circle.fill", 0xFF9500),
    "Фильтр в личных чатах": ("person.fill", 0x8E8E93),
    "Скрыто людей": ("person.2.slash.fill", 0x8E8E93),
    "Показать всех скрытых": ("eye.fill", 0x34C759),
    "Отправлять прочтения": ("checkmark.message.fill", 0x34C759),
    "Просмотры историй": ("eye.circle.fill", 0xFF9500),
    "Статус «онлайн»": ("dot.radiowaves.left.and.right", 0x30B0C7),
    "Статус «печатает»": ("ellipsis.bubble.fill", 0x007AFF),
    "Прогресс загрузки": ("arrow.up.circle.fill", 0x5856D6),
    "Уходить в офлайн сразу": ("moon.fill", 0x8E8E93),
    "Читать чат после ответа": ("arrowshape.turn.up.left.fill", 0x34C759),
    "Отправлять как отложенные": ("clock.fill", 0xFF9500),
    "Спрашивать перед историей": ("questionmark.circle.fill", 0xAF52DE),
    "Отправлять без звука": ("bell.slash.fill", 0xFF3B30),
    "Сохранять удалённые": ("trash.slash.fill", 0xFF3B30),
    "Сохранять историю правок": ("pencil.and.list.clipboard", 0xFF9500),
    "Сохранять медиа": ("photo.on.rectangle.angled", 0x007AFF),
    "Одноразовые медиа": ("flame.fill", 0xFF2D55),
    "Включая ботов": ("cpu.fill", 0x8E8E93),
    "Хранить": ("calendar", 0x5856D6),
    "Показывать в чате": ("text.bubble.fill", 0x007AFF),
    "Полупрозрачные": ("circle.lefthalf.filled", 0x8E8E93),
    "Непрозрачность": ("slider.horizontal.3", 0x8E8E93),
    "Значок корзины у удалённых": ("trash.fill", 0xFF3B30),
    "Значок карандаша у изменённых": ("pencil", 0xFF9500),
    "Метка удалённого": ("tag.fill", 0xFF3B30),
    "Метка изменённого": ("tag.fill", 0xFF9500),
    "Секунды во времени": ("stopwatch.fill", 0x30B0C7),
    "Время у каждого сообщения": ("clock.fill", 0x007AFF),
    "Классические панели (без стекла)": ("rectangle.topthird.inset.filled", 0x8E8E93),
    "Своя подсветка стекла": ("drop.fill", 0x5AC8FA),
    "Скорость анимаций": ("speedometer", 0xFF9500),
    "Скрыть Premium-звёздочки": ("star.circle", 0xAF52DE),
    "Скрыть превью ссылок": ("link.badge.plus", 0x30B0C7),
    "Пересылать без автора": ("arrowshape.turn.up.right.fill", 0x34C759),
    "Реакция двойным тапом": ("hand.tap.fill", 0xFF2D55),
    "Подтверждать звонки": ("phone.fill", 0x34C759),
    "Плоские панели (без стекла)": ("rectangle.fill", 0x8E8E93),
    "Непрозрачность панелей": ("circle.lefthalf.fill", 0x8E8E93),
    "Скругление панелей": ("app", 0x5856D6),
    "Палитра — все цвета приложения": ("paintpalette.fill", 0xFF2D55),
    "Цвет стекла": ("paintpalette.fill", 0xAF52DE),
    "Насыщенность стекла": ("circle.lefthalf.filled", 0x5856D6),
    "Расшифровка голосовых без Premium": ("waveform", 0xFF9500),
    "Перевод чатов на устройстве": ("character.bubble.fill", 0x007AFF),
    "Скорость 2.5× и 3×": ("hare.fill", 0xFF9500),
    "Скругление пузырей": ("bubble.left.fill", 0x007AFF),
    "Скругление аватарок": ("person.crop.circle.fill", 0xAF52DE),
    "ID в профиле": ("number.circle.fill", 0x5856D6),
    "Скрыть папку «Все чаты»": ("folder.fill", 0x007AFF),
    "Скрыть истории": ("circle.dashed", 0xFF9500),
    "Скрыть рекламу": ("megaphone.fill", 0xFF3B30),
    "Скрыть похожие каналы": ("rectangle.stack.fill", 0x8E8E93),
    "Скрыть счётчики": ("app.badge.fill", 0xFF3B30),
    "Оформление и темы": ("paintbrush.fill", 0x007AFF),
    "Создать свою тему (все цвета)": ("paintpalette.fill", 0xFF2D55),
    "Без предупреждения о ссылках": ("link", 0x007AFF),
    "Подтверждать стикеры": ("face.smiling.inverse", 0xFF9500),
    "Подтверждать GIF": ("sparkles.rectangle.stack.fill", 0x34C759),
    "Подтверждать голосовые": ("mic.fill", 0xFF3B30),
    "Подтверждать кружки": ("video.circle.fill", 0x5856D6),
    "Без приветственного стикера": ("hand.wave.fill", 0xFF9500),
    "Безлимит недавних стикеров": ("infinity", 0x30B0C7),
    "Локальный Premium": ("star.fill", 0xAF52DE),
    "Размытие в переключателе приложений": ("rectangle.on.rectangle", 0x8E8E93),
    "Режим стримера": ("video.slash.fill", 0xFF3B30),
    "Скрыть свой номер": ("phone.down.fill", 0x34C759),
    "Не читать чат из уведомления": ("bell.badge.fill", 0xFF9500),
    "Открыть архив сообщений": ("archivebox.fill", 0x5856D6),
    "Face ID для архива": ("faceid", 0x34C759),
    "Размер архива": ("internaldrive.fill", 0x8E8E93),
    "Очистить архив": ("trash.fill", 0xFF3B30),
    "Экспорт настроек в буфер": ("square.and.arrow.up.fill", 0x007AFF),
    "Импорт настроек из буфера": ("square.and.arrow.down.fill", 0x34C759),
    "Сбросить всё": ("arrow.counterclockwise", 0xFF3B30),
    "Отладочное меню Telegram": ("ladybug.fill", 0x8E8E93),
    "Без хвостиков у пузырей": ("bubble.left", 0x007AFF),
    "Скрыть премиум-статусы": ("star.slash.fill", 0xAF52DE),
    "Реакции в каналах": ("heart.fill", 0xFF2D55),
    "Реакции в группах": ("heart.fill", 0xFF9500),
    "Реакции в личных чатах": ("heart.fill", 0x34C759),
    "Без чужих обоев в чатах": ("photo.fill", 0x34C759),
    "Раскрывать спойлеры": ("eye.fill", 0x5856D6),
    "Фильтр «залго»-текста": ("textformat", 0x8E8E93),
    "«Повторить» в меню сообщения": ("arrow.2.squarepath", 0x34C759),
    "«Детали» в меню сообщения": ("info.circle.fill", 0x007AFF),
    "Локальные подарки в профиле": ("gift.fill", 0xFF2D55),
    "Добавить подарки": ("plus.circle.fill", 0x34C759),
    "Добавлено подарков": ("shippingbox.fill", 0xFF9500),
    "Удалить локальные подарки": ("trash.fill", 0xFF3B30)
]
