/// SnapAreaViewController.swift

import Cocoa

class SnapAreaViewController: NSViewController {
    
    @IBOutlet weak var windowSnappingCheckbox: NSButton!
    @IBOutlet weak var unsnapRestoreButton: NSButton!
    @IBOutlet weak var animateFootprintCheckbox: NSButton!
    @IBOutlet weak var hapticFeedbackCheckbox: NSButton!
    @IBOutlet weak var missionControlDraggingCheckbox: NSButton!

    @IBOutlet weak var topLeftLandscapeSelect: NSPopUpButton!
    @IBOutlet weak var topLandscapeSelect: NSPopUpButton!
    @IBOutlet weak var topRightLandscapeSelect: NSPopUpButton!
    @IBOutlet weak var leftLandscapeSelect: NSPopUpButton!
    @IBOutlet weak var rightLandscapeSelect: NSPopUpButton!
    @IBOutlet weak var bottomLeftLandscapeSelect: NSPopUpButton!
    @IBOutlet weak var bottomLandscapeSelect: NSPopUpButton!
    @IBOutlet weak var bottomRightLandscapeSelect: NSPopUpButton!
    
    @IBOutlet weak var portraitStackView: NSStackView!
    
    @IBOutlet weak var topLeftPortraitSelect: NSPopUpButton!
    @IBOutlet weak var topPortraitSelect: NSPopUpButton!
    @IBOutlet weak var topRightPortraitSelect: NSPopUpButton!
    @IBOutlet weak var leftPortraitSelect: NSPopUpButton!
    @IBOutlet weak var rightPortraitSelect: NSPopUpButton!
    @IBOutlet weak var bottomLeftPortraitSelect: NSPopUpButton!
    @IBOutlet weak var bottomPortraitSelect: NSPopUpButton!
    @IBOutlet weak var bottomRightPortraitSelect: NSPopUpButton!
    
    @IBAction func toggleWindowSnapping(_ sender: NSButton) {
        let newSetting: Bool = sender.state == .on
        Defaults.windowSnapping.enabled = newSetting
        Notification.Name.windowSnapping.post(object: newSetting)
        if newSetting {
            MacTilingDefaults.checkForBuiltInTiling(skipIfAlreadyNotified: false)
        }
    }
    
    @IBAction func toggleUnsnapRestore(_ sender: NSButton) {
        let newSetting: Bool = sender.state == .on
        Defaults.unsnapRestore.enabled = newSetting
    }
    
    @IBAction func toggleAnimateFootprint(_ sender: NSButton) {
        let newSetting: Float = sender.state == .on ? 0.75 : 0
        Defaults.footprintAnimationDurationMultiplier.value = newSetting
    }
    
    @IBAction func toggleHapticFeedback(_ sender: NSButton) {
        let newSetting: Bool = sender.state == .on
        Defaults.hapticFeedbackOnSnap.enabled = newSetting
    }
    
    @IBAction func toggleMissionControlDragging(_ sender: NSButton) {
        let newSetting: Bool = sender.state == .off
        Defaults.missionControlDragging.enabled = newSetting
        Notification.Name.missionControlDragging.post(object: newSetting)
    }
    
    @IBAction func setLandscapeSnapArea(_ sender: NSPopUpButton) {
        setSnapArea(sender: sender, type: .landscape)
    }

    @IBAction func setPortraitSnapArea(_ sender: NSPopUpButton) {
        setSnapArea(sender: sender, type: .portrait)
    }
    
    private func setSnapArea(sender: NSPopUpButton, type: DisplayOrientation) {
        guard let directional = Directional(rawValue: sender.tag) else { return }
        let selectedTag = sender.selectedTag()
        var snapAreaConfig: SnapAreaConfig?
        if selectedTag < -1, let compound = CompoundSnapArea(rawValue: selectedTag) {
           snapAreaConfig = SnapAreaConfig(compound: compound)
        } else if selectedTag > -1, let action = WindowAction(rawValue: selectedTag) {
            snapAreaConfig = SnapAreaConfig(action: action)
        }
        SnapAreaModel.instance.setConfig(type: type, directional: directional, snapAreaConfig: snapAreaConfig)
    }
    
    override func viewDidLoad() {
        windowSnappingCheckbox.state = Defaults.windowSnapping.userDisabled ? .off : .on
        unsnapRestoreButton.state = Defaults.unsnapRestore.userDisabled ? .off : .on
        animateFootprintCheckbox.state = Defaults.footprintAnimationDurationMultiplier.value > 0 ? .on : .off
        hapticFeedbackCheckbox.state = Defaults.hapticFeedbackOnSnap.userEnabled ? .on : .off
        missionControlDraggingCheckbox.state = Defaults.missionControlDragging.userDisabled ? .on : .off
        missionControlDraggingCheckbox.isHidden = !Defaults.missionControlDragging.userDisabled
        showHidePortrait()
        
        Notification.Name.configImported.onPost(using: { [weak self] _ in
            self?.loadSnapAreas()
        })
        Notification.Name.defaultSnapAreas.onPost(using: { [weak self] _ in
            self?.loadSnapAreas()
        })
        Notification.Name.appWillBecomeActive.onPost() { [weak self] _ in
            self?.showHidePortrait()
        }
        Notification.Name.windowSnapping.onPost { [weak self] _ in
            self?.windowSnappingCheckbox.state = Defaults.windowSnapping.userDisabled ? .off : .on
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: nil) { [weak self] _ in
            self?.showHidePortrait()
        }
    }
    
    func showHidePortrait() {
        portraitStackView.isHidden = !NSScreen.portraitDisplayConnected
    }
    
    // Only load the selects when the view appears, to fix a performance issue where switching to this tab was taking a long time to load
    var selectsLoaded = false
    override func viewWillAppear() {
        if !selectsLoaded {
            loadSnapAreas()
            selectsLoaded = true
        }
    }
    
    func loadSnapAreas() {

        let landscapeSelects: [NSPopUpButton] = [
            topLeftLandscapeSelect,
            topLandscapeSelect,
            topRightLandscapeSelect,
            leftLandscapeSelect,
            rightLandscapeSelect,
            bottomLeftLandscapeSelect,
            bottomLandscapeSelect,
            bottomRightLandscapeSelect
        ]

        let portraitSelects: [NSPopUpButton] = [
            topLeftPortraitSelect,
            topPortraitSelect,
            topRightPortraitSelect,
            leftPortraitSelect,
            rightPortraitSelect,
            bottomLeftPortraitSelect,
            bottomPortraitSelect,
            bottomRightPortraitSelect
        ]
        
        landscapeSelects.forEach { initialize(select: $0, orientation: .landscape)}
        portraitSelects.forEach { initialize(select: $0, orientation: .portrait)}
    }
    
    /// Fix a performance bug by loading only selected menu items first, then dispatching async to fill out all menu items
    private func initialize(select: NSPopUpButton, orientation: DisplayOrientation) {
        
        defer {
            DispatchQueue.main.async {
                self.configure(select: select, orientation: orientation)
            }
        }
        
        guard let directional = Directional(rawValue: select.tag) else { return }
        
        reset(select: select)
        let selectedTag = getSelectedTag(for: directional, orientation: orientation)
        
        for compoundSnapArea in CompoundSnapArea.all {
            guard compoundSnapArea.compatibleOrientation.contains(orientation), compoundSnapArea.compatibleDirectionals.contains(directional) else { continue }
            if selectedTag == compoundSnapArea.rawValue {
                addCompoundSnapAreaMenuItem(for: compoundSnapArea, to: select, isSelected: true)
                return
            }
        }
        
        for windowAction in WindowAction.active {
            if windowAction.isDragSnappable, selectedTag == windowAction.rawValue {
                addWindowActionMenuItem(for: windowAction, to: select, isSelected: true)
                return
            }
        }
    }
    
    private func configure(select: NSPopUpButton, orientation: DisplayOrientation) {
        guard let directional = Directional(rawValue: select.tag) else { return }

        reset(select: select)
        let selectedTag = getSelectedTag(for: directional, orientation: orientation)

        if let compound = CompoundSnapArea(rawValue: selectedTag) {
            select.removeItem(at: 0)
            addCompoundSnapAreaMenuItem(for: compound, to: select, isSelected: true)
        } else if let action = WindowAction(rawValue: selectedTag), action.isDragSnappable {
            select.removeItem(at: 0)
            addWindowActionMenuItem(for: action, to: select, isSelected: true)
        }

        select.menu?.addItem(NSMenuItem.separator())

        let pickerItem = NSMenuItem()
        let currentConfig = orientation == .landscape
            ? SnapAreaModel.instance.landscape[directional]
            : SnapAreaModel.instance.portrait[directional]
        let picker = SnapAreaPickerView(
            frame: NSRect(x: 0, y: 0, width: 520, height: 456),
            orientation: orientation,
            directional: directional,
            currentConfig: currentConfig
        )
        picker.onSelect = { [weak self, weak select] config in
            SnapAreaModel.instance.setConfig(type: orientation, directional: directional, snapAreaConfig: config)
            select?.menu?.cancelTracking()
            DispatchQueue.main.async {
                guard let self = self, let select = select else { return }
                self.configure(select: select, orientation: orientation)
            }
        }
        pickerItem.view = picker
        select.menu?.addItem(pickerItem)
    }
    
    // MARK: - Menu Item & Setup Helpers
    
    private func reset(select: NSPopUpButton) {
        select.removeAllItems()
        select.addItem(withTitle: "-")
        select.menu?.items.first?.tag = -1
    }
    
    private func getSelectedTag(for directional: Directional, orientation: DisplayOrientation) -> Int {
        let snapAreaConfig = orientation == .landscape
            ? SnapAreaModel.instance.landscape[directional]
            : SnapAreaModel.instance.portrait[directional]
        
        return snapAreaConfig?.action?.rawValue ?? snapAreaConfig?.compound?.rawValue ?? -1
    }
    
    private func addCompoundSnapAreaMenuItem(for compoundSnapArea: CompoundSnapArea, to select: NSPopUpButton, isSelected: Bool) {
        let item = NSMenuItem(title: compoundSnapArea.displayName, action: nil, keyEquivalent: "")
        item.tag = compoundSnapArea.rawValue
        select.menu?.addItem(item)
        
        if isSelected {
            select.select(item)
        }
    }
    
    private func addWindowActionMenuItem(for windowAction: WindowAction, to select: NSPopUpButton, isSelected: Bool) {
        guard let name = windowAction.displayName else { return }
        
        let item = NSMenuItem(title: name, action: nil, keyEquivalent: "")
        item.tag = windowAction.rawValue
        item.image = windowAction.image.copy() as? NSImage
        item.image?.size.height = 12
        item.image?.size.width = 18
        select.menu?.addItem(item)
        
        if isSelected {
            select.select(item)
        }
    }
}

// MARK: - Visual snap area picker

struct SnapGridLayout: Equatable {
    let columns: Int
    let rows: Int

    var displayName: String { "\(columns)×\(rows)" }
}

struct SnapGridSelection: Equatable {
    let firstColumn: Int
    let lastColumn: Int
    let firstRow: Int
    let lastRow: Int

    init(startColumn: Int, startRow: Int, endColumn: Int, endRow: Int) {
        firstColumn = min(startColumn, endColumn)
        lastColumn = max(startColumn, endColumn)
        firstRow = min(startRow, endRow)
        lastRow = max(startRow, endRow)
    }

    var columnCount: Int { lastColumn - firstColumn + 1 }
    var rowCount: Int { lastRow - firstRow + 1 }
}

struct SnapGridPreset {
    let division: Int
    let layout: SnapGridLayout
    let selection: SnapGridSelection
}

/// Replaces the flat list of dozens of spatially named actions with a small grammar:
/// division, grid, and location. The existing `SnapAreaConfig` remains the source of truth.
final class SnapAreaPickerView: NSView {
    var onSelect: ((SnapAreaConfig?) -> Void)?

    private let orientation: DisplayOrientation
    private let directional: Directional
    private let currentConfig: SnapAreaConfig?
    private let divisions = [2, 3, 4, 6, 8, 12, 16]

    private lazy var divisionControl = NSSegmentedControl(
        labels: divisions.map { "1/\($0)" },
        trackingMode: .selectOne,
        target: self,
        action: #selector(divisionChanged(_:))
    )
    private lazy var layoutControl = NSSegmentedControl(
        labels: ["2×1"],
        trackingMode: .selectOne,
        target: self,
        action: #selector(layoutChanged(_:))
    )
    private let gridView = SnapLocationGridView()
    private let resultLabel = NSTextField(labelWithString: "")
    private lazy var applyButton = NSButton(
        title: NSLocalizedString("Use placement", tableName: "Main", value: "Use placement", comment: ""),
        target: self,
        action: #selector(applySelection(_:))
    )
    private lazy var otherActionsPopUp = NSPopUpButton(frame: .zero, pullsDown: false)
    private lazy var smartEdgePopUp = NSPopUpButton(frame: .zero, pullsDown: false)

    private var availableLayouts: [SnapGridLayout] = []
    private var selectedAction: WindowAction?

    init(frame frameRect: NSRect,
         orientation: DisplayOrientation,
         directional: Directional,
         currentConfig: SnapAreaConfig?) {
        self.orientation = orientation
        self.directional = directional
        self.currentConfig = currentConfig
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: frameRect.width).isActive = true
        heightAnchor.constraint(equalToConstant: frameRect.height).isActive = true
        buildInterface()
        loadCurrentSelection()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildInterface() {
        let title = NSTextField(labelWithString: NSLocalizedString(
            "Choose a placement",
            tableName: "Main",
            value: "Choose a placement",
            comment: ""
        ))
        title.font = NSFont.systemFont(ofSize: 15, weight: .semibold)

        let subtitle = NSTextField(wrappingLabelWithString: String(format: NSLocalizedString(
            "%@ trigger · Pick a division, then click or drag across its location.",
            tableName: "Main",
            value: "%@ trigger · Pick a division, then click or drag across its location.",
            comment: ""
        ), directional.displayName))
        subtitle.font = NSFont.systemFont(ofSize: 11)
        subtitle.textColor = .secondaryLabelColor

        divisionControl.segmentStyle = .rounded
        divisionControl.setAccessibilityLabel(NSLocalizedString("Division", tableName: "Main", value: "Division", comment: ""))

        layoutControl.segmentStyle = .rounded
        layoutControl.setAccessibilityLabel(NSLocalizedString("Grid", tableName: "Main", value: "Grid", comment: ""))

        gridView.selectionDidChange = { [weak self] _ in
            self?.updateResult()
        }
        gridView.setAccessibilityLabel(NSLocalizedString(
            "Window location grid",
            tableName: "Main",
            value: "Window location grid",
            comment: ""
        ))

        resultLabel.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        resultLabel.lineBreakMode = .byTruncatingTail

        applyButton.bezelStyle = .rounded
        applyButton.keyEquivalent = "\r"

        let resultRow = NSStackView(views: [resultLabel, NSView(), applyButton])
        resultRow.orientation = .horizontal
        resultRow.alignment = .centerY
        resultRow.spacing = 8

        let quickRow = NSStackView(views: [
            makeQuickButton(title: NSLocalizedString("No action", tableName: "Main", value: "No action", comment: ""), tag: -1),
            makeQuickButton(title: NSLocalizedString("Maximize", tableName: "Main", value: "Maximize", comment: ""), tag: WindowAction.maximize.rawValue),
            otherActionsPopUp,
            smartEdgePopUp
        ])
        quickRow.orientation = .horizontal
        quickRow.alignment = .centerY
        quickRow.spacing = 8

        configureOtherActionsPopUp()
        configureSmartEdgePopUp()

        let divisionRow = labeledRow(
            title: NSLocalizedString("Division", tableName: "Main", value: "Division", comment: ""),
            control: divisionControl
        )
        let layoutRow = labeledRow(
            title: NSLocalizedString("Grid", tableName: "Main", value: "Grid", comment: ""),
            control: layoutControl
        )

        let stack = NSStackView(views: [title, subtitle, divisionRow, layoutRow, gridView, resultRow, quickRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        gridView.translatesAutoresizingMaskIntoConstraints = false
        resultRow.translatesAutoresizingMaskIntoConstraints = false
        quickRow.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            divisionRow.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32),
            layoutRow.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32),
            gridView.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32),
            gridView.heightAnchor.constraint(equalToConstant: 226),
            resultRow.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32),
            quickRow.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32)
        ])
    }

    private func labeledRow(title: String, control: NSView) -> NSStackView {
        let label = NSTextField(labelWithString: title)
        label.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        label.textColor = .secondaryLabelColor
        label.alignment = .right
        label.widthAnchor.constraint(equalToConstant: 56).isActive = true

        let row = NSStackView(views: [label, control])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 10
        return row
    }

    private func makeQuickButton(title: String, tag: Int) -> NSButton {
        let button = NSButton(title: title, target: self, action: #selector(quickAction(_:)))
        button.bezelStyle = .rounded
        button.tag = tag
        return button
    }

    private func configureOtherActionsPopUp() {
        otherActionsPopUp.target = self
        otherActionsPopUp.action = #selector(otherActionSelected(_:))
        otherActionsPopUp.addItem(withTitle: NSLocalizedString(
            "Other placements…",
            tableName: "Main",
            value: "Other placements…",
            comment: ""
        ))
        otherActionsPopUp.lastItem?.tag = -1
        otherActionsPopUp.menu?.addItem(.separator())

        for action in WindowAction.active where action.isDragSnappable && !Self.gridActions.contains(action) && action != .maximize {
            guard let name = action.displayName else { continue }
            let item = NSMenuItem(title: name, action: nil, keyEquivalent: "")
            item.tag = action.rawValue
            item.image = action.image.copy() as? NSImage
            item.image?.size = NSSize(width: 18, height: 12)
            otherActionsPopUp.menu?.addItem(item)
        }
    }

    private func configureSmartEdgePopUp() {
        smartEdgePopUp.target = self
        smartEdgePopUp.action = #selector(smartEdgeSelected(_:))
        smartEdgePopUp.addItem(withTitle: NSLocalizedString(
            "Smart edge…",
            tableName: "Main",
            value: "Smart edge…",
            comment: ""
        ))
        smartEdgePopUp.lastItem?.tag = -1
        smartEdgePopUp.menu?.addItem(.separator())

        let compatible = CompoundSnapArea.all.filter {
            $0.compatibleOrientation.contains(orientation) && $0.compatibleDirectionals.contains(directional)
        }
        for compound in compatible {
            let item = NSMenuItem(title: compound.displayName, action: nil, keyEquivalent: "")
            item.tag = compound.rawValue
            smartEdgePopUp.menu?.addItem(item)
        }
        smartEdgePopUp.isHidden = compatible.isEmpty
    }

    private func loadCurrentSelection() {
        if let action = currentConfig?.action, let preset = Self.preset(for: action, orientation: orientation) {
            select(preset: preset)
            return
        }

        let defaultDivision = 2
        divisionControl.selectedSegment = divisions.firstIndex(of: defaultDivision) ?? 0
        refreshLayouts(preferred: nil)
        gridView.selection = defaultSelection(for: gridView.layout)
        updateResult()

        if let compound = currentConfig?.compound {
            resultLabel.stringValue = compound.displayName
        } else if let action = currentConfig?.action, let name = action.displayName {
            resultLabel.stringValue = name
        }
    }

    private func select(preset: SnapGridPreset) {
        divisionControl.selectedSegment = divisions.firstIndex(of: preset.division) ?? 0
        refreshLayouts(preferred: preset.layout)
        gridView.selection = preset.selection
        updateResult()
    }

    @objc private func divisionChanged(_ sender: NSSegmentedControl) {
        refreshLayouts(preferred: nil)
        gridView.selection = defaultSelection(for: gridView.layout)
        updateResult()
    }

    @objc private func layoutChanged(_ sender: NSSegmentedControl) {
        guard availableLayouts.indices.contains(sender.selectedSegment) else { return }
        gridView.layout = availableLayouts[sender.selectedSegment]
        gridView.selection = defaultSelection(for: gridView.layout)
        updateResult()
    }

    private func refreshLayouts(preferred: SnapGridLayout?) {
        let division = divisions[max(0, divisionControl.selectedSegment)]
        availableLayouts = layouts(for: division)
        layoutControl.segmentCount = availableLayouts.count
        for (index, layout) in availableLayouts.enumerated() {
            layoutControl.setLabel(layout.displayName, forSegment: index)
            layoutControl.setWidth(62, forSegment: index)
        }

        let selectedIndex = preferred.flatMap { availableLayouts.firstIndex(of: $0) } ?? 0
        layoutControl.selectedSegment = selectedIndex
        gridView.layout = availableLayouts[selectedIndex]
    }

    private func layouts(for division: Int) -> [SnapGridLayout] {
        switch division {
        case 2:
            return [SnapGridLayout(columns: 2, rows: 1), SnapGridLayout(columns: 1, rows: 2)]
        case 3:
            return [SnapGridLayout(columns: 3, rows: 1), SnapGridLayout(columns: 1, rows: 3)]
        case 4:
            return [SnapGridLayout(columns: 4, rows: 1), SnapGridLayout(columns: 2, rows: 2)]
        case 6:
            return [orientation == .landscape ? SnapGridLayout(columns: 3, rows: 2) : SnapGridLayout(columns: 2, rows: 3)]
        case 8:
            return [orientation == .landscape ? SnapGridLayout(columns: 4, rows: 2) : SnapGridLayout(columns: 2, rows: 4)]
        case 12:
            return [orientation == .landscape ? SnapGridLayout(columns: 4, rows: 3) : SnapGridLayout(columns: 3, rows: 4)]
        case 16:
            return [SnapGridLayout(columns: 4, rows: 4)]
        default:
            return [SnapGridLayout(columns: 2, rows: 1)]
        }
    }

    private func defaultSelection(for layout: SnapGridLayout) -> SnapGridSelection {
        let column: Int
        let row: Int
        switch directional {
        case .tl:
            column = 0; row = 0
        case .t:
            column = (layout.columns - 1) / 2; row = 0
        case .tr:
            column = layout.columns - 1; row = 0
        case .l:
            column = 0; row = (layout.rows - 1) / 2
        case .r:
            column = layout.columns - 1; row = (layout.rows - 1) / 2
        case .bl:
            column = 0; row = layout.rows - 1
        case .b:
            column = (layout.columns - 1) / 2; row = layout.rows - 1
        case .br:
            column = layout.columns - 1; row = layout.rows - 1
        case .c:
            column = (layout.columns - 1) / 2; row = (layout.rows - 1) / 2
        }
        return SnapGridSelection(startColumn: column, startRow: row, endColumn: column, endRow: row)
    }

    private func updateResult() {
        selectedAction = Self.action(for: gridView.layout, selection: gridView.selection, orientation: orientation)
        if let selectedAction = selectedAction, let name = selectedAction.displayName {
            resultLabel.stringValue = name
            resultLabel.textColor = .labelColor
            applyButton.isEnabled = true
            gridView.isSelectionValid = true
        } else {
            resultLabel.stringValue = NSLocalizedString(
                "That selection is not a Rectangle placement",
                tableName: "Main",
                value: "That selection is not a Rectangle placement",
                comment: ""
            )
            resultLabel.textColor = .secondaryLabelColor
            applyButton.isEnabled = false
            gridView.isSelectionValid = false
        }
    }

    @objc private func applySelection(_ sender: Any?) {
        guard let selectedAction = selectedAction else { return }
        onSelect?(SnapAreaConfig(action: selectedAction))
    }

    @objc private func quickAction(_ sender: NSButton) {
        if sender.tag == -1 {
            onSelect?(nil)
        } else if let action = WindowAction(rawValue: sender.tag) {
            onSelect?(SnapAreaConfig(action: action))
        }
    }

    @objc private func otherActionSelected(_ sender: NSPopUpButton) {
        guard sender.selectedTag() >= 0, let action = WindowAction(rawValue: sender.selectedTag()) else { return }
        onSelect?(SnapAreaConfig(action: action))
    }

    @objc private func smartEdgeSelected(_ sender: NSPopUpButton) {
        guard sender.selectedTag() < -1, let compound = CompoundSnapArea(rawValue: sender.selectedTag()) else { return }
        onSelect?(SnapAreaConfig(compound: compound))
    }

    private static let gridActions: [WindowAction] = [
        .leftHalf, .rightHalf, .topHalf, .bottomHalf, .centerHalf,
        .topLeft, .topRight, .bottomLeft, .bottomRight,
        .firstThird, .centerThird, .lastThird, .firstTwoThirds, .lastTwoThirds,
        .topVerticalThird, .middleVerticalThird, .bottomVerticalThird,
        .topVerticalTwoThirds, .bottomVerticalTwoThirds,
        .firstFourth, .secondFourth, .thirdFourth, .lastFourth,
        .firstThreeFourths, .lastThreeFourths,
        .topLeftSixth, .topCenterSixth, .topRightSixth,
        .bottomLeftSixth, .bottomCenterSixth, .bottomRightSixth,
        .topLeftEighth, .topCenterLeftEighth, .topCenterRightEighth, .topRightEighth,
        .bottomLeftEighth, .bottomCenterLeftEighth, .bottomCenterRightEighth, .bottomRightEighth,
        .topLeftTwelfth, .topCenterLeftTwelfth, .topCenterRightTwelfth, .topRightTwelfth,
        .middleLeftTwelfth, .middleCenterLeftTwelfth, .middleCenterRightTwelfth, .middleRightTwelfth,
        .bottomLeftTwelfth, .bottomCenterLeftTwelfth, .bottomCenterRightTwelfth, .bottomRightTwelfth,
        .topLeftSixteenth, .topCenterLeftSixteenth, .topCenterRightSixteenth, .topRightSixteenth,
        .upperMiddleLeftSixteenth, .upperMiddleCenterLeftSixteenth, .upperMiddleCenterRightSixteenth, .upperMiddleRightSixteenth,
        .lowerMiddleLeftSixteenth, .lowerMiddleCenterLeftSixteenth, .lowerMiddleCenterRightSixteenth, .lowerMiddleRightSixteenth,
        .bottomLeftSixteenth, .bottomCenterLeftSixteenth, .bottomCenterRightSixteenth, .bottomRightSixteenth
    ]

    static func action(for layout: SnapGridLayout,
                       selection: SnapGridSelection,
                       orientation: DisplayOrientation) -> WindowAction? {
        if selection.columnCount == layout.columns && selection.rowCount == layout.rows {
            return .maximize
        }

        if layout == SnapGridLayout(columns: 2, rows: 1), selection.rowCount == 1, selection.columnCount == 1 {
            return selection.firstColumn == 0 ? .leftHalf : .rightHalf
        }
        if layout == SnapGridLayout(columns: 1, rows: 2), selection.columnCount == 1, selection.rowCount == 1 {
            return selection.firstRow == 0 ? .topHalf : .bottomHalf
        }

        if layout == SnapGridLayout(columns: 3, rows: 1), selection.rowCount == 1 {
            if selection.columnCount == 1 {
                return [.firstThird, .centerThird, .lastThird][selection.firstColumn]
            }
            if selection.columnCount == 2 {
                return selection.firstColumn == 0 ? .firstTwoThirds : .lastTwoThirds
            }
        }
        if layout == SnapGridLayout(columns: 1, rows: 3), selection.columnCount == 1 {
            if selection.rowCount == 1 {
                return [.topVerticalThird, .middleVerticalThird, .bottomVerticalThird][selection.firstRow]
            }
            if selection.rowCount == 2 {
                return selection.firstRow == 0 ? .topVerticalTwoThirds : .bottomVerticalTwoThirds
            }
        }

        if layout == SnapGridLayout(columns: 4, rows: 1), selection.rowCount == 1 {
            if selection.columnCount == 1 {
                return [.firstFourth, .secondFourth, .thirdFourth, .lastFourth][selection.firstColumn]
            }
            if selection.columnCount == 2 {
                return [.leftHalf, .centerHalf, .rightHalf][selection.firstColumn]
            }
            if selection.columnCount == 3 {
                return selection.firstColumn == 0 ? .firstThreeFourths : .lastThreeFourths
            }
        }

        if layout == SnapGridLayout(columns: 2, rows: 2) {
            if selection.columnCount == 1 && selection.rowCount == 1 {
                let actions = [[WindowAction.topLeft, .topRight], [.bottomLeft, .bottomRight]]
                return actions[selection.firstRow][selection.firstColumn]
            }
            if selection.columnCount == 2 && selection.rowCount == 1 {
                return selection.firstRow == 0 ? .topHalf : .bottomHalf
            }
            if selection.columnCount == 1 && selection.rowCount == 2 {
                return selection.firstColumn == 0 ? .leftHalf : .rightHalf
            }
        }

        guard selection.columnCount == 1 && selection.rowCount == 1 else { return nil }
        let row = selection.firstRow
        let column = selection.firstColumn

        let landscapeLayout = orientation == .landscape
        if layout == (landscapeLayout ? SnapGridLayout(columns: 3, rows: 2) : SnapGridLayout(columns: 2, rows: 3)) {
            let actions = orientation == .landscape
                ? [[WindowAction.topLeftSixth, .topCenterSixth, .topRightSixth],
                   [.bottomLeftSixth, .bottomCenterSixth, .bottomRightSixth]]
                : [[WindowAction.topLeftSixth, .topRightSixth],
                   [.topCenterSixth, .bottomCenterSixth],
                   [.bottomLeftSixth, .bottomRightSixth]]
            return actions[row][column]
        }

        if layout == (landscapeLayout ? SnapGridLayout(columns: 4, rows: 2) : SnapGridLayout(columns: 2, rows: 4)) {
            let actions = orientation == .landscape
                ? [[WindowAction.topLeftEighth, .topCenterLeftEighth, .topCenterRightEighth, .topRightEighth],
                   [.bottomLeftEighth, .bottomCenterLeftEighth, .bottomCenterRightEighth, .bottomRightEighth]]
                : [[WindowAction.topLeftEighth, .topCenterLeftEighth],
                   [.topCenterRightEighth, .topRightEighth],
                   [.bottomLeftEighth, .bottomCenterLeftEighth],
                   [.bottomCenterRightEighth, .bottomRightEighth]]
            return actions[row][column]
        }

        if layout == (landscapeLayout ? SnapGridLayout(columns: 4, rows: 3) : SnapGridLayout(columns: 3, rows: 4)) {
            let actions = orientation == .landscape
                ? [[WindowAction.topLeftTwelfth, .topCenterLeftTwelfth, .topCenterRightTwelfth, .topRightTwelfth],
                   [.middleLeftTwelfth, .middleCenterLeftTwelfth, .middleCenterRightTwelfth, .middleRightTwelfth],
                   [.bottomLeftTwelfth, .bottomCenterLeftTwelfth, .bottomCenterRightTwelfth, .bottomRightTwelfth]]
                : [[WindowAction.topLeftTwelfth, .topCenterLeftTwelfth, .topCenterRightTwelfth],
                   [.topRightTwelfth, .middleLeftTwelfth, .middleCenterLeftTwelfth],
                   [.middleCenterRightTwelfth, .middleRightTwelfth, .bottomLeftTwelfth],
                   [.bottomCenterLeftTwelfth, .bottomCenterRightTwelfth, .bottomRightTwelfth]]
            return actions[row][column]
        }

        if layout == SnapGridLayout(columns: 4, rows: 4) {
            let actions: [[WindowAction]] = [
                [.topLeftSixteenth, .topCenterLeftSixteenth, .topCenterRightSixteenth, .topRightSixteenth],
                [.upperMiddleLeftSixteenth, .upperMiddleCenterLeftSixteenth, .upperMiddleCenterRightSixteenth, .upperMiddleRightSixteenth],
                [.lowerMiddleLeftSixteenth, .lowerMiddleCenterLeftSixteenth, .lowerMiddleCenterRightSixteenth, .lowerMiddleRightSixteenth],
                [.bottomLeftSixteenth, .bottomCenterLeftSixteenth, .bottomCenterRightSixteenth, .bottomRightSixteenth]
            ]
            return actions[row][column]
        }

        return nil
    }

    static func preset(for action: WindowAction, orientation: DisplayOrientation) -> SnapGridPreset? {
        let candidateLayouts: [(Int, SnapGridLayout)] = [
            (2, SnapGridLayout(columns: 2, rows: 1)),
            (2, SnapGridLayout(columns: 1, rows: 2)),
            (3, SnapGridLayout(columns: 3, rows: 1)),
            (3, SnapGridLayout(columns: 1, rows: 3)),
            (4, SnapGridLayout(columns: 4, rows: 1)),
            (4, SnapGridLayout(columns: 2, rows: 2)),
            (6, orientation == .landscape ? SnapGridLayout(columns: 3, rows: 2) : SnapGridLayout(columns: 2, rows: 3)),
            (8, orientation == .landscape ? SnapGridLayout(columns: 4, rows: 2) : SnapGridLayout(columns: 2, rows: 4)),
            (12, orientation == .landscape ? SnapGridLayout(columns: 4, rows: 3) : SnapGridLayout(columns: 3, rows: 4)),
            (16, SnapGridLayout(columns: 4, rows: 4))
        ]

        for (division, layout) in candidateLayouts {
            for firstRow in 0..<layout.rows {
                for firstColumn in 0..<layout.columns {
                    for lastRow in firstRow..<layout.rows {
                        for lastColumn in firstColumn..<layout.columns {
                            let selection = SnapGridSelection(
                                startColumn: firstColumn,
                                startRow: firstRow,
                                endColumn: lastColumn,
                                endRow: lastRow
                            )
                            if Self.action(for: layout, selection: selection, orientation: orientation) == action {
                                return SnapGridPreset(division: division, layout: layout, selection: selection)
                            }
                        }
                    }
                }
            }
        }
        return nil
    }
}

private final class SnapLocationGridView: NSView {
    var selectionDidChange: ((SnapGridSelection) -> Void)?

    var layout = SnapGridLayout(columns: 2, rows: 1) {
        didSet { needsDisplay = true }
    }
    var selection = SnapGridSelection(startColumn: 0, startRow: 0, endColumn: 0, endRow: 0) {
        didSet { needsDisplay = true }
    }
    var isSelectionValid = true {
        didSet { needsDisplay = true }
    }

    private var dragStart: (column: Int, row: Int)?
    private let screenInset: CGFloat = 14

    override var isFlipped: Bool { false }
    override var acceptsFirstResponder: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        let screenRect = bounds.insetBy(dx: screenInset, dy: screenInset)
        let screenPath = NSBezierPath(roundedRect: screenRect, xRadius: 9, yRadius: 9)
        NSColor.windowBackgroundColor.setFill()
        screenPath.fill()
        NSColor.separatorColor.setStroke()
        screenPath.lineWidth = 1.5
        screenPath.stroke()

        let cellWidth = screenRect.width / CGFloat(layout.columns)
        let cellHeight = screenRect.height / CGFloat(layout.rows)
        let selectedRect = NSRect(
            x: screenRect.minX + CGFloat(selection.firstColumn) * cellWidth,
            y: screenRect.maxY - CGFloat(selection.lastRow + 1) * cellHeight,
            width: CGFloat(selection.columnCount) * cellWidth,
            height: CGFloat(selection.rowCount) * cellHeight
        ).insetBy(dx: 3, dy: 3)
        let selectionPath = NSBezierPath(roundedRect: selectedRect, xRadius: 6, yRadius: 6)
        let selectionColor = isSelectionValid ? NSColor.controlAccentColor : NSColor.systemGray
        selectionColor.withAlphaComponent(0.24).setFill()
        selectionPath.fill()
        selectionColor.setStroke()
        selectionPath.lineWidth = 2
        selectionPath.stroke()

        NSColor.separatorColor.withAlphaComponent(0.75).setStroke()
        for column in 1..<layout.columns {
            let x = screenRect.minX + CGFloat(column) * cellWidth
            let line = NSBezierPath()
            line.move(to: NSPoint(x: x, y: screenRect.minY))
            line.line(to: NSPoint(x: x, y: screenRect.maxY))
            line.stroke()
        }
        for row in 1..<layout.rows {
            let y = screenRect.maxY - CGFloat(row) * cellHeight
            let line = NSBezierPath()
            line.move(to: NSPoint(x: screenRect.minX, y: y))
            line.line(to: NSPoint(x: screenRect.maxX, y: y))
            line.stroke()
        }
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        guard let cell = cell(at: convert(event.locationInWindow, from: nil)) else { return }
        dragStart = cell
        selection = SnapGridSelection(
            startColumn: cell.column,
            startRow: cell.row,
            endColumn: cell.column,
            endRow: cell.row
        )
        selectionDidChange?(selection)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = dragStart,
              let end = cell(at: convert(event.locationInWindow, from: nil)) else { return }
        selection = SnapGridSelection(
            startColumn: start.column,
            startRow: start.row,
            endColumn: end.column,
            endRow: end.row
        )
        selectionDidChange?(selection)
    }

    override func mouseUp(with event: NSEvent) {
        dragStart = nil
        selectionDidChange?(selection)
    }

    override func keyDown(with event: NSEvent) {
        var column = selection.firstColumn
        var row = selection.firstRow
        switch event.keyCode {
        case 123:
            column = max(0, column - 1)
        case 124:
            column = min(layout.columns - 1, column + 1)
        case 126:
            row = max(0, row - 1)
        case 125:
            row = min(layout.rows - 1, row + 1)
        default:
            super.keyDown(with: event)
            return
        }
        selection = SnapGridSelection(startColumn: column, startRow: row, endColumn: column, endRow: row)
        selectionDidChange?(selection)
    }

    override func becomeFirstResponder() -> Bool {
        needsDisplay = true
        return true
    }

    override func resignFirstResponder() -> Bool {
        needsDisplay = true
        return true
    }

    override func accessibilityValue() -> Any? {
        return "Rows \(selection.firstRow + 1)–\(selection.lastRow + 1), columns \(selection.firstColumn + 1)–\(selection.lastColumn + 1)"
    }

    private func cell(at point: NSPoint) -> (column: Int, row: Int)? {
        let screenRect = bounds.insetBy(dx: screenInset, dy: screenInset)
        guard screenRect.contains(point) else { return nil }
        let cellWidth = screenRect.width / CGFloat(layout.columns)
        let cellHeight = screenRect.height / CGFloat(layout.rows)
        let column = min(layout.columns - 1, max(0, Int((point.x - screenRect.minX) / cellWidth)))
        let row = min(layout.rows - 1, max(0, Int((screenRect.maxY - point.y) / cellHeight)))
        return (column, row)
    }
}

private extension Directional {
    var displayName: String {
        switch self {
        case .tl: return NSLocalizedString("Top left", tableName: "Main", value: "Top left", comment: "")
        case .t: return NSLocalizedString("Top", tableName: "Main", value: "Top", comment: "")
        case .tr: return NSLocalizedString("Top right", tableName: "Main", value: "Top right", comment: "")
        case .l: return NSLocalizedString("Left", tableName: "Main", value: "Left", comment: "")
        case .r: return NSLocalizedString("Right", tableName: "Main", value: "Right", comment: "")
        case .bl: return NSLocalizedString("Bottom left", tableName: "Main", value: "Bottom left", comment: "")
        case .b: return NSLocalizedString("Bottom", tableName: "Main", value: "Bottom", comment: "")
        case .br: return NSLocalizedString("Bottom right", tableName: "Main", value: "Bottom right", comment: "")
        case .c: return NSLocalizedString("Center", tableName: "Main", value: "Center", comment: "")
        }
    }
}
