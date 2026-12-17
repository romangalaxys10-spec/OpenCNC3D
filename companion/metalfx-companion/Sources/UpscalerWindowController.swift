import AppKit
import Metal
import CoreGraphics
import ScreenCaptureKit

/// Borderless, click-through panel for `--ingame`: the upscaled picture sits
/// on the game window; mouse and keyboard fall through to the game.
final class ClickThroughPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// The main window: a source picker, scale controls, and the upscaled output.
/// `--ingame` turns it into a borderless click-through layer over OpenCNC3D.
final class UpscalerWindowController: NSWindowController {

    private var renderView: MetalRenderView!
    private var capture: ScreenCaptureManager!

    private var sourcePopup: NSPopUpButton!
    private var scaleControl: NSSegmentedControl!
    private var startButton: NSButton!
    private var stopButton: NSButton!
    private var statusLabel: NSTextField!

    private var sources: [CaptureSource] = []
    private var selectedSource: CaptureSource?

    private let scaleFactors = [2, 3, 4]

    /// `--auto`: pick the OpenCNC3D window and start capture without a click.
    private let autoStart = ProcessInfo.processInfo.arguments.contains("--auto")
    /// `--ingame`: borderless click-through over the game, no picker, no title.
    private let ingame = ProcessInfo.processInfo.arguments.contains("--ingame")
    private var followTimer: Timer?

    convenience init() {
        let ingame = ProcessInfo.processInfo.arguments.contains("--ingame")
        let window: NSWindow = ingame
            ? ClickThroughPanel(
                contentRect: NSRect(x: 0, y: 0, width: 800, height: 480),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false)
            : NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1100, height: 720),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false)
        if ingame {
            window.title = "MetalFX"
            window.level = .statusBar
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.ignoresMouseEvents = true
            window.hasShadow = false
            window.isOpaque = true
            window.backgroundColor = .black
        } else {
            window.title = "MetalFX Screen Upscaler"
            window.center()
            window.minSize = NSSize(width: 720, height: 480)
        }
        self.init(window: window)
        buildUI()
        loadSources()
        if ingame {
            // The Metal view is the whole panel; the control bar stays but is
            // click-through and unused.
            window.contentView = renderView
            // Follow the game window so the layer stays on it.
            followTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                self?.matchGameFrame()
            }
        }
    }

    /// The OpenCNC3D window, in NSWindow screen points, from CGWindowList.
    /// CG bounds are top-left; NSWindow frames are bottom-left.
    private func gameFrame() -> NSRect? {
        let options = CGWindowListOption(arrayLiteral: .optionOnScreenOnly)
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID)
            as NSArray? else { return nil }
        let screenH = NSScreen.screens.map(\.frame).map(\.maxY).max() ?? 0
        var best: NSRect?
        for entry in list {
            guard let info = entry as? NSDictionary else { continue }
            let owner = ((info[kCGWindowOwnerName] as? String) ?? "").lowercased()
            let name = (info[kCGWindowName] as? String) ?? ""
            guard owner.contains("opencnc") || name.contains("OpenCNC3D") else { continue }
            guard let b = info[kCGWindowBounds] as? [String: CGFloat] else { continue }
            let x = b["X"] ?? 0
            let y = b["Y"] ?? 0
            let w = b["Width"] ?? 0
            let h = b["Height"] ?? 0
            if w < 200 || h < 200 { continue }
            let nsY = screenH - y - h
            let r = NSRect(x: x, y: nsY, width: w, height: h)
            if best == nil || r.width > best!.width { best = r }
        }
        return best
    }

    private func matchGameFrame() {
        guard ingame, let f = gameFrame() else { return }
        window?.setFrame(f, display: true)
    }

    // MARK: - UI

    private func buildUI() {
        guard let window = window, let device = MTLCreateSystemDefaultDevice() else { return }

        let root = NSView(frame: window.contentRect(forFrameRect: window.frame))

        // --- Control bar ---
        let controlBar = NSStackView()
        controlBar.orientation = .horizontal
        controlBar.spacing = 10
        controlBar.edgeInsets = NSEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        controlBar.translatesAutoresizingMaskIntoConstraints = false

        let sourceLabel = NSTextField(labelWithString: "Source:")
        sourcePopup = NSPopUpButton(frame: .zero, pullsDown: false)
        sourcePopup.target = self
        sourcePopup.action = #selector(sourceChanged(_:))
        sourcePopup.translatesAutoresizingMaskIntoConstraints = false
        sourcePopup.widthAnchor.constraint(greaterThanOrEqualToConstant: 320).isActive = true

        let scaleLabel = NSTextField(labelWithString: "Scale:")
        scaleControl = NSSegmentedControl(
            labels: scaleFactors.map { "\($0)x" },
            trackingMode: .selectOne,
            target: self,
            action: #selector(scaleChanged(_:)))
        scaleControl.selectedSegment = 0

        startButton = NSButton(title: "Start", target: self, action: #selector(startTapped(_:)))
        startButton.bezelStyle = .rounded
        stopButton = NSButton(title: "Stop", target: self, action: #selector(stopTapped(_:)))
        stopButton.bezelStyle = .rounded
        stopButton.isEnabled = false

        let fullscreenButton = NSButton(title: "Fullscreen", target: self, action: #selector(fullscreenTapped(_:)))
        fullscreenButton.bezelStyle = .rounded

        let refreshButton = NSButton(title: "Refresh", target: self, action: #selector(refreshTapped(_:)))
        refreshButton.bezelStyle = .rounded

        let controlViews: [NSView] = [sourceLabel, sourcePopup, scaleLabel, scaleControl,
                                      startButton, stopButton, fullscreenButton, refreshButton]
        for view in controlViews {
            controlBar.addArrangedSubview(view)
        }

        // --- Render view ---
        guard let renderView = MetalRenderView(frame: .zero, device: device) else {
            let alert = NSTextField(labelWithString: "This Mac has no usable Metal device.")
            alert.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(alert)
            window.contentView = root
            return
        }
        self.renderView = renderView
        renderView.translatesAutoresizingMaskIntoConstraints = false
        renderView.onStats = { [weak self] stats in
            self?.statusLabel.stringValue = stats
        }

        capture = ScreenCaptureManager(device: device)
        capture.consumer = renderView
        capture.onError = { [weak self] message in
            DispatchQueue.main.async { self?.statusLabel.stringValue = "Error: \(message)" }
        }

        // --- Status bar ---
        statusLabel = NSTextField(labelWithString: "Idle. Pick a source and press Start.")
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        statusLabel.textColor = .secondaryLabelColor

        let statusBar = NSView()
        statusBar.translatesAutoresizingMaskIntoConstraints = false
        statusBar.addSubview(statusLabel)

        root.addSubview(controlBar)
        root.addSubview(renderView)
        root.addSubview(statusBar)

        NSLayoutConstraint.activate([
            controlBar.topAnchor.constraint(equalTo: root.topAnchor),
            controlBar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            controlBar.trailingAnchor.constraint(equalTo: root.trailingAnchor),

            renderView.topAnchor.constraint(equalTo: controlBar.bottomAnchor),
            renderView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            renderView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            renderView.bottomAnchor.constraint(equalTo: statusBar.topAnchor),

            statusBar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            statusBar.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            statusBar.heightAnchor.constraint(equalToConstant: 24),

            statusLabel.leadingAnchor.constraint(equalTo: statusBar.leadingAnchor, constant: 12),
            statusLabel.centerYAnchor.constraint(equalTo: statusBar.centerYAnchor),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: statusBar.trailingAnchor, constant: -12),
        ])

        window.contentView = root

        if !renderView.upscalerSupported {
            statusLabel.stringValue = "Warning: this GPU does not support MetalFX spatial scaling; falling back to blit."
        }
    }

    // MARK: - Sources

    private func loadSources() {
        Task { @MainActor in
            do {
                let found = try await ScreenCaptureManager.availableSources()
                self.sources = found
                self.sourcePopup.removeAllItems()
                if found.isEmpty {
                    self.sourcePopup.addItem(withTitle: "No capturable sources")
                    self.startButton.isEnabled = false
                } else {
                    // OpenCNC3D first, then other windows, then displays.
                    let ranked = Self.rankSources(found)
                    for source in ranked {
                        self.sourcePopup.addItem(withTitle: source.title)
                    }
                    self.startButton.isEnabled = true
                    self.selectedSource = ranked.first
                    if let preferred = ranked.first, preferred.title.lowercased().contains("opencnc3d") {
                        self.sourcePopup.selectItem(withTitle: preferred.title)
                        self.statusLabel.stringValue = "Found \(preferred.title). Press Start, or waiting for --auto."
                    }
                    if self.autoStart, self.selectedSource != nil {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            self.startTapped(self.startButton)
                        }
                    }
                }
            } catch {
                self.sourcePopup.removeAllItems()
                self.sourcePopup.addItem(withTitle: "Screen recording permission required")
                self.startButton.isEnabled = false
                self.statusLabel.stringValue = "Could not list sources: \(error.localizedDescription). Grant Screen Recording permission in System Settings → Privacy & Security."
            }
        }
    }

    /// Game window first so PLAY-METALFX can lock onto it without a picker dance.
    private static func rankSources(_ found: [CaptureSource]) -> [CaptureSource] {
        func score(_ s: CaptureSource) -> Int {
            let t = s.title.lowercased()
            if t.contains("opencnc3d") || t.contains("command & conquer") || t.contains("command and conquer") {
                return 0
            }
            if case .window = s.kind {
                return 1
            }
            return 2
        }
        return found.enumerated().sorted { a, b in
            let sa = score(a.element)
            let sb = score(b.element)
            return sa == sb ? a.offset < b.offset : sa < sb
        }.map(\.element)
    }

    // MARK: - Actions

    @objc private func sourceChanged(_ sender: NSPopUpButton) {
        let index = sender.indexOfSelectedItem
        guard index >= 0, index < sources.count else { return }
        selectedSource = sources[index]
    }

    @objc private func scaleChanged(_ sender: NSSegmentedControl) {
        // The scale factor is applied by resizing the window's drawable, which
        // happens naturally as the user resizes. Here we resize the window so
        // the drawable matches the requested multiple of the source size.
        guard let source = selectedSource else { return }
        let factor = scaleFactors[max(0, min(sender.selectedSegment, scaleFactors.count - 1))]
        let size = source.pixelSize
        let targetW = size.width * factor
        let targetH = size.height * factor
        resizeWindowForDrawable(width: targetW, height: targetH)
    }

    @objc private func startTapped(_ sender: NSButton) {
        guard let source = selectedSource else { return }
        startButton.isEnabled = false
        statusLabel.stringValue = "Starting capture of \(source.title)…"

        Task { @MainActor in
            do {
                try await self.capture.start(source: source)
                self.stopButton.isEnabled = true
                self.statusLabel.stringValue = "Capturing \(source.title)"
                // Size the window to the selected scale factor. In-game the
                // panel already sits on the game; lock a 2x drawable instead.
                if self.ingame {
                    let size = source.pixelSize
                    self.renderView.forceDrawable(
                        width: size.width * 2,
                        height: size.height * 2)
                    self.matchGameFrame()
                } else {
                    let factor = self.scaleFactors[max(0, min(self.scaleControl.selectedSegment, self.scaleFactors.count - 1))]
                    let size = source.pixelSize
                    self.resizeWindowForDrawable(width: size.width * factor, height: size.height * factor)
                }
            } catch {
                self.startButton.isEnabled = true
                self.statusLabel.stringValue = "Capture failed: \(error.localizedDescription)"
            }
        }
    }

    @objc private func stopTapped(_ sender: NSButton) {
        Task { @MainActor in
            await self.capture.stop()
            self.startButton.isEnabled = true
            self.stopButton.isEnabled = false
            self.statusLabel.stringValue = "Stopped."
        }
    }

    @objc private func fullscreenTapped(_ sender: NSButton) {
        window?.toggleFullScreen(nil)
    }

    @objc private func refreshTapped(_ sender: NSButton) {
        loadSources()
    }

    /// Resize the window so the Metal drawable is at least `width` x `height` points.
    private func resizeWindowForDrawable(width: Int, height: Int) {
        guard let window = window else { return }
        let screen = window.screen ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let scale = screen?.backingScaleFactor ?? 2.0

        // Drawable pixels = points * backingScaleFactor, so convert back.
        let pointW = CGFloat(width) / scale
        let pointH = CGFloat(height) / scale

        let clampedW = min(pointW, visible.width)
        let clampedH = min(pointH, visible.height)

        var frame = window.frame
        let chromeH = frame.height - (window.contentView?.frame.height ?? frame.height)
        frame.size = NSSize(width: clampedW, height: clampedH + chromeH)
        frame.origin.y = visible.maxY - frame.height
        window.setFrame(frame, display: true)
    }
}