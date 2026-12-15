import AppKit
import Foundation
import IOKit.hid

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem!
    private var window: NSWindow!
    private var modeLabel: NSTextField!
    private var detailLabel: NSTextField!
    private var functionButton: NSButton!
    private var mediaButton: NSButton!
    private var permissionButton: NSButton!
    private var connectionLabel: NSTextField!
    private var firmwareLabel: NSTextField!
    private var batteryLabel: NSTextField!
    private var permissionStatusLabel: NSTextField!
    private var isApplying = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureWindow()
        configureStatusItem()
        updateDeviceInfo()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func configureWindow() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 540, height: 510),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "K380 控制中心"
        window.center()
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.minSize = NSSize(width: 500, height: 480)

        let content = NSView(frame: window.contentView!.bounds)
        content.translatesAutoresizingMaskIntoConstraints = false
        content.wantsLayer = true
        content.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        content.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: content, queue: .main) { [weak content] _ in
            content?.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        }
        window.contentView = content

        let icon = NSImageView(image: Self.makeKeyboardIcon(size: 52, color: .controlAccentColor))
        icon.translatesAutoresizingMaskIntoConstraints = false

        let title = NSTextField(labelWithString: "Logitech K380")
        title.font = .systemFont(ofSize: 25, weight: .bold)
        title.translatesAutoresizingMaskIntoConstraints = false

        let subtitle = NSTextField(labelWithString: "顶排按键模式控制中心")
        subtitle.font = .systemFont(ofSize: 13)
        subtitle.textColor = .secondaryLabelColor
        subtitle.translatesAutoresizingMaskIntoConstraints = false

        modeLabel = NSTextField(labelWithString: "准备就绪")
        modeLabel.font = .systemFont(ofSize: 14, weight: .semibold)
        modeLabel.alignment = .left
        modeLabel.translatesAutoresizingMaskIntoConstraints = false

        detailLabel = NSTextField(wrappingLabelWithString: "选择下方模式即可立即应用到键盘。")
        detailLabel.font = .systemFont(ofSize: 12)
        detailLabel.textColor = .secondaryLabelColor
        detailLabel.alignment = .left
        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        permissionButton = NSButton(title: "打开系统设置", target: self, action: #selector(openInputSettings))
        permissionButton.bezelStyle = .inline
        permissionButton.font = .systemFont(ofSize: 12, weight: .medium)
        permissionButton.controlSize = .small
        permissionButton.translatesAutoresizingMaskIntoConstraints = false
        permissionButton.isHidden = true
        let (connectionCard, connectionValue) = makeInfoCard(title: "蓝牙", value: "检查中…", color: .systemGreen)
        let (firmwareCard, firmwareValue) = makeInfoCard(title: "固件", value: "检查中…", color: .secondaryLabelColor)
        let (batteryCard, batteryValue) = makeInfoCard(title: "电量", value: "检查中…", color: .systemOrange)
        connectionLabel = connectionValue
        firmwareLabel = firmwareValue
        batteryLabel = batteryValue

        functionButton = makeModeButton(title: "设为 F1–F12 模式", action: #selector(enableFunctionKeys))
        mediaButton = makeModeButton(title: "设为媒体键模式", action: #selector(enableMediaKeys))

        let functionCard = makeModeCard(
            symbol: "fn",
            symbolColor: .systemBlue,
            title: "F1–F12 模式",
            detail: "按下顶排按键时直接发送 F1 至 F12",
            hint: "F-n keys: OFF",
            button: functionButton
        )
        let mediaCard = makeModeCard(
            symbol: "speaker.wave.2.fill",
            symbolColor: .systemOrange,
            title: "媒体键模式",
            detail: "顶排按键控制音量、播放和其他媒体功能",
            hint: "F-n keys: ON",
            button: mediaButton
        )

        let statusCard = NSBox()
        statusCard.boxType = .custom
        statusCard.titlePosition = .noTitle
        statusCard.fillColor = NSColor.controlBackgroundColor
        statusCard.borderColor = NSColor.separatorColor.withAlphaComponent(0.55)
        statusCard.borderWidth = 1
        statusCard.cornerRadius = 12
        statusCard.contentView = NSView()
        let deviceStack = NSStackView(views: [connectionCard, firmwareCard, batteryCard])
        deviceStack.orientation = .horizontal
        deviceStack.distribution = .fillEqually
        deviceStack.spacing = 10
        deviceStack.translatesAutoresizingMaskIntoConstraints = false

        let sectionTitle = NSTextField(labelWithString: "选择模式")
        sectionTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        sectionTitle.textColor = .secondaryLabelColor
        sectionTitle.translatesAutoresizingMaskIntoConstraints = false

        let permissionTitle = NSTextField(labelWithString: "输入监控")
        permissionTitle.font = .systemFont(ofSize: 12, weight: .medium)
        permissionTitle.textColor = .secondaryLabelColor
        permissionStatusLabel = NSTextField(labelWithString: "检查中…")
        permissionStatusLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        permissionStatusLabel.alignment = .right
        permissionButton.title = "系统设置"
        let permissionRow = NSStackView(views: [permissionTitle, NSView(), permissionStatusLabel, permissionButton])
        permissionRow.orientation = .horizontal
        permissionRow.alignment = .centerY
        permissionRow.spacing = 12
        permissionRow.translatesAutoresizingMaskIntoConstraints = false

        let footer = NSTextField(labelWithString: "K380 控制中心")
        footer.font = .systemFont(ofSize: 11)
        footer.textColor = .tertiaryLabelColor
        footer.translatesAutoresizingMaskIntoConstraints = false
        let quitButton = NSButton(title: "退出", target: self, action: #selector(quitApplication))
        quitButton.bezelStyle = .inline
        quitButton.font = .systemFont(ofSize: 12)
        quitButton.translatesAutoresizingMaskIntoConstraints = false
        let footerStack = NSStackView(views: [footer, NSView(), quitButton])
        footerStack.orientation = .horizontal
        footerStack.alignment = .centerY
        footerStack.translatesAutoresizingMaskIntoConstraints = false

        let header = NSStackView(views: [icon, NSStackView(views: [title, subtitle])])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 14
        header.translatesAutoresizingMaskIntoConstraints = false
        (header.arrangedSubviews[1] as? NSStackView)?.orientation = .vertical
        (header.arrangedSubviews[1] as? NSStackView)?.alignment = .leading
        (header.arrangedSubviews[1] as? NSStackView)?.spacing = 2

        let statusStack = NSStackView(views: [modeLabel, detailLabel])
        statusStack.orientation = .vertical
        statusStack.alignment = .leading
        statusStack.spacing = 4
        statusStack.translatesAutoresizingMaskIntoConstraints = false
        statusCard.contentView?.addSubview(statusStack)
        NSLayoutConstraint.activate([
            statusStack.leadingAnchor.constraint(equalTo: statusCard.contentView!.leadingAnchor, constant: 14),
            statusStack.trailingAnchor.constraint(equalTo: statusCard.contentView!.trailingAnchor, constant: -14),
            statusStack.centerYAnchor.constraint(equalTo: statusCard.contentView!.centerYAnchor),
            detailLabel.widthAnchor.constraint(equalTo: statusStack.widthAnchor)
        ])

        let stack = NSStackView(views: [header, deviceStack, permissionRow, sectionTitle, functionCard, mediaCard, statusCard, footerStack])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 22),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
            header.widthAnchor.constraint(equalTo: stack.widthAnchor),
            icon.widthAnchor.constraint(equalToConstant: 52),
            icon.heightAnchor.constraint(equalToConstant: 52),
            deviceStack.widthAnchor.constraint(equalTo: stack.widthAnchor),
            permissionRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            permissionRow.heightAnchor.constraint(equalToConstant: 24),
            connectionCard.heightAnchor.constraint(equalToConstant: 76),
            firmwareCard.heightAnchor.constraint(equalTo: connectionCard.heightAnchor),
            batteryCard.heightAnchor.constraint(equalTo: connectionCard.heightAnchor),
            statusCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            statusCard.heightAnchor.constraint(greaterThanOrEqualToConstant: 60),
            functionCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            mediaCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            functionCard.heightAnchor.constraint(equalToConstant: 96),
            mediaCard.heightAnchor.constraint(equalTo: functionCard.heightAnchor),
            footerStack.widthAnchor.constraint(equalTo: stack.widthAnchor),
            functionButton.widthAnchor.constraint(equalToConstant: 126),
            mediaButton.widthAnchor.constraint(equalToConstant: 126)
        ])
    }

    private func makeModeButton(title: String, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.setButtonType(.momentaryPushIn)
        button.bezelStyle = .rounded
        button.translatesAutoresizingMaskIntoConstraints = false
        button.heightAnchor.constraint(equalToConstant: 34).isActive = true
        button.font = .systemFont(ofSize: 12, weight: .semibold)
        return button
    }

    private func makeInfoCard(title: String, value: String, color: NSColor) -> (NSBox, NSTextField) {
        let heading = NSTextField(labelWithString: title)
        heading.font = .systemFont(ofSize: 11, weight: .medium)
        heading.textColor = .secondaryLabelColor
        heading.alignment = .center

        let valueLabel = NSTextField(labelWithString: value)
        valueLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        valueLabel.textColor = color
        valueLabel.alignment = .center

        let labels = NSStackView(views: [heading, valueLabel])
        labels.orientation = .vertical
        labels.alignment = .centerX
        labels.spacing = 7
        labels.translatesAutoresizingMaskIntoConstraints = false

        let card = NSBox()
        card.boxType = .custom
        card.titlePosition = .noTitle
        card.fillColor = NSColor.controlBackgroundColor
        card.borderColor = NSColor.separatorColor.withAlphaComponent(0.5)
        card.borderWidth = 1
        card.cornerRadius = 12
        card.contentView = NSView()
        card.contentView?.addSubview(labels)
        NSLayoutConstraint.activate([
            labels.centerXAnchor.constraint(equalTo: card.contentView!.centerXAnchor),
            labels.centerYAnchor.constraint(equalTo: card.contentView!.centerYAnchor)
        ])
        card.translatesAutoresizingMaskIntoConstraints = false
        return (card, valueLabel)
    }

    private func makeModeCard(symbol: String, symbolColor: NSColor, title: String, detail: String, hint: String, button: NSButton) -> NSBox {
        let box = NSBox()
        box.boxType = .custom
        box.titlePosition = .noTitle
        box.fillColor = NSColor.controlBackgroundColor
        box.borderColor = NSColor.separatorColor.withAlphaComponent(0.55)
        box.borderWidth = 1
        box.cornerRadius = 12
        box.contentView = NSView()

        let imageView: NSImageView
        if #available(macOS 11.0, *) {
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
            imageView = NSImageView(image: image ?? NSImage())
            imageView.contentTintColor = symbolColor
        } else {
            imageView = NSImageView(image: Self.makeKeyboardIcon(size: 24, color: symbolColor))
        }
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = NSTextField(labelWithString: title)
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        let detailLabel = NSTextField(wrappingLabelWithString: detail)
        detailLabel.font = .systemFont(ofSize: 11)
        detailLabel.textColor = .secondaryLabelColor
        let hintLabel = NSTextField(labelWithString: hint)
        hintLabel.font = .systemFont(ofSize: 10, weight: .medium)
        hintLabel.textColor = .tertiaryLabelColor
        let labels = NSStackView(views: [titleLabel, detailLabel, hintLabel])
        labels.orientation = .vertical
        labels.alignment = .leading
        labels.spacing = 3
        labels.translatesAutoresizingMaskIntoConstraints = false

        let row = NSStackView(views: [imageView, labels, NSView(), button])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        box.contentView?.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: box.contentView!.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: box.contentView!.trailingAnchor, constant: -16),
            row.topAnchor.constraint(equalTo: box.contentView!.topAnchor, constant: 14),
            row.bottomAnchor.constraint(equalTo: box.contentView!.bottomAnchor, constant: -14),
            imageView.widthAnchor.constraint(equalToConstant: 28),
            imageView.heightAnchor.constraint(equalToConstant: 28),
            detailLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 220)
        ])
        return box
    }

    private func configureStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = Self.makeKeyboardIcon(size: 18, color: .labelColor)
            button.image?.isTemplate = true
            button.toolTip = "K380 控制中心"
            button.target = self
            button.action = #selector(toggleWindow)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc private func toggleWindow() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showStatusMenu()
            return
        }
        if window.isVisible {
            window.orderOut(nil)
        } else {
            updateDeviceInfo()
            window.center()
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func showStatusMenu() {
        guard let button = statusItem.button else { return }
        let menu = NSMenu()
        let fkeys = NSMenuItem(title: "F1–F12 模式", action: #selector(enableFunctionKeys), keyEquivalent: "")
        fkeys.target = self
        menu.addItem(fkeys)
        let media = NSMenuItem(title: "媒体键模式", action: #selector(enableMediaKeys), keyEquivalent: "")
        media.target = self
        menu.addItem(media)
        menu.addItem(.separator())
        let open = NSMenuItem(title: "打开控制窗口", action: #selector(showWindow), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "退出", action: #selector(quitApplication), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height), in: button)
    }

    @objc private func showWindow() {
        updateDeviceInfo()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quitApplication() {
        NSApp.terminate(nil)
    }

    func windowWillClose(_ notification: Notification) {
        window.orderOut(nil)
    }

    @objc private func enableFunctionKeys() { setMode(media: false) }
    @objc private func enableMediaKeys() { setMode(media: true) }

    @objc private func openInputSettings() {
        let pane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!
        NSWorkspace.shared.open(pane)
    }

    private func showPermissionHelp() {
        modeLabel.stringValue = "需要输入监控权限"
        modeLabel.textColor = .systemOrange
        detailLabel.stringValue = "允许 K380 Menu 后重试。权限用于读取电量和设置按键模式。"
        permissionStatusLabel.stringValue = "未授权"
        permissionStatusLabel.textColor = .systemOrange
        permissionButton.isHidden = false
        showWindow()
    }

    private func updateDeviceInfo() {
        switch IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) {
        case kIOHIDAccessTypeGranted:
            permissionStatusLabel.stringValue = "已授权"
            permissionStatusLabel.textColor = .systemGreen
            permissionButton.isHidden = true
        case kIOHIDAccessTypeDenied:
            permissionStatusLabel.stringValue = "未授权"
            permissionStatusLabel.textColor = .systemOrange
            permissionButton.isHidden = false
        default:
            permissionStatusLabel.stringValue = "尚未决定"
            permissionStatusLabel.textColor = .secondaryLabelColor
            permissionButton.isHidden = false
        }
        DispatchQueue.global(qos: .utility).async {
            let info = k380_get_info(true)
            DispatchQueue.main.async {
                self.connectionLabel.stringValue = info.connected ? "蓝牙  已连接" : "蓝牙  未连接"
                self.connectionLabel.textColor = info.connected ? .systemGreen : .secondaryLabelColor
                if info.version > 0 {
                self.firmwareLabel.stringValue = String(format: "固件  %d.%d.%d", (info.version >> 8) & 0xff, 0, info.version & 0xff)
                } else {
                    self.firmwareLabel.stringValue = "固件  不可用"
                }
                self.batteryLabel.stringValue = info.battery_percent >= 0 ? "电量  \(info.battery_percent)%" : "电量  不可用"
            }
        }
    }

    private func setMode(media: Bool) {
        guard !isApplying else { return }
        let name = media ? "媒体键模式" : "F1–F12 模式"
        isApplying = true
        functionButton.isEnabled = false
        mediaButton.isEnabled = false
        permissionButton.isHidden = true
        modeLabel.stringValue = "正在设置\(name)…"
        modeLabel.textColor = .labelColor
        detailLabel.stringValue = "正在访问 K380…"
        DispatchQueue.global(qos: .userInitiated).async {
            let result = k380_set_media(media)
            DispatchQueue.main.async {
                self.isApplying = false
                self.functionButton.isEnabled = true
                self.mediaButton.isEnabled = true
                self.modeLabel.textColor = .systemOrange
                switch result {
                case kIOReturnSuccess:
                    self.modeLabel.stringValue = "已发送\(name)设置命令"
                    self.modeLabel.textColor = .systemGreen
                    self.detailLabel.stringValue = "可直接按顶排按键检查效果。"
                    self.permissionButton.isHidden = true
                    self.updateDeviceInfo()
                case kIOReturnNotPermitted, kIOReturnNotPrivileged:
                    self.showPermissionHelp()
                    return
                case kIOReturnNoDevice:
                    self.modeLabel.stringValue = "未找到 K380"
                    self.detailLabel.stringValue = "请确认键盘已通过蓝牙连接到这台 Mac。"
                default:
                    self.modeLabel.stringValue = "设置命令发送失败"
                    self.detailLabel.stringValue = String(format: "请重新连接 K380 后重试（0x%08x）。", result)
                }
                self.showWindow()
            }
        }
    }

    private static func makeKeyboardIcon(size: CGFloat, color: NSColor) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        defer { image.unlockFocus() }

        let bounds = NSRect(x: 1, y: 4, width: size - 2, height: size * 0.67)
        let body = NSBezierPath(roundedRect: bounds, xRadius: size * 0.12, yRadius: size * 0.12)
        color.setStroke()
        body.lineWidth = max(1.4, size * 0.075)
        body.stroke()

        let keyWidth = size * 0.105
        let keyHeight = size * 0.09
        let gap = size * 0.055
        let rows: [[Int]] = [[5, 5, 5], [5, 5, 5], [3, 3, 3, 3, 3]]
        for (row, keys) in rows.enumerated() {
            let rowWidth = CGFloat(keys.count) * keyWidth + CGFloat(keys.count - 1) * gap
            let startX = (size - rowWidth) / 2
            let y = size * 0.54 - CGFloat(row) * (keyHeight + gap * 0.55)
            for key in 0..<keys.count {
                let rect = NSRect(x: startX + CGFloat(key) * (keyWidth + gap), y: y, width: keyWidth, height: keyHeight)
                NSBezierPath(roundedRect: rect, xRadius: 1, yRadius: 1).fill()
            }
        }

        let spacebar = NSRect(x: size * 0.34, y: size * 0.14, width: size * 0.32, height: size * 0.055)
        NSBezierPath(roundedRect: spacebar, xRadius: 1, yRadius: 1).fill()
        return image
    }
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.accessory)
extension AppDelegate {
    func preview() throws {
        configureWindow()
        let view = window.contentView!
        for (file, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua), ("permission", .aqua)] {
            window.appearance = NSAppearance(named: appearance)
            if file == "permission" { showPermissionHelp() }
            window.layoutIfNeeded()
            view.layoutSubtreeIfNeeded()
            window.display()
            let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: bitmap)
            let url = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appendingPathComponent(file + ".png")
            try bitmap.representation(using: .png, properties: [:])!.write(to: url)
        }
    }
}
application.run()
