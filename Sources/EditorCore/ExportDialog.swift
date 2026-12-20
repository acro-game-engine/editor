import Engine
import Foundation

/// The Export Game window: a modal card that picks what Build Game (`game.build`) builds and
/// where, then starts it.
///
/// - **Platform**: macOS, Linux, Windows or Web. Natively only this machine's platform can be built
///   (there is no cross-compiling); Linux can also be built in Docker from any machine. The
///   others say why, and Export stays disabled. Web (a static folder for WebGPU or WebGL 2 browsers,
///   GameExporterWeb.swift) builds on any machine with the Swift SDK for WebAssembly; without
///   it the note says how to install it.
/// - **Architecture**: x86_64 or arm64. macOS builds either (`swift build --arch`); Linux in
///   Docker builds either (the one that isn't the machine's under emulation); otherwise only the
///   machine's own. Not used for Web (WebAssembly), where it is disabled.
/// - **Configuration**: Release (optimized, what to ship) or Debug (unoptimized, with assertions
///   and debug info).
/// - **Renderer** (Web only): what the page starts with: Auto (WebGPU, else WebGL 2), WebGPU or
///   WebGL 2 (`WebRenderer`). Players can still switch.
/// - **Web** (the engine's docs/Web.md "Exporting"), rows shown only for Web:
///   - **Texture packs**: BC and ASTC (each player downloads the one its GPU samples), BC only or
///     ASTC only (`build.web.textureFamilies`).
///   - **Run after export**: serve the folder from the editor and open it, **Open in**: this
///     computer's browser, an Android device (listed like the Android rows; opened through adb
///     reverse, so WebGPU works) or other devices on the network (the addresses go to the console;
///     those pages use WebGL 2): `build.web.open` / `device`.
///   They and the renderer are saved to Project.json (`build.web`) when the export starts.
/// - **Build in Docker**: Linux only (GameExporterDocker.swift); turned on when Linux is picked
///   on another platform.
/// - **iOS** (a Mac with Xcode; GameExporterIOS.swift, the engine's docs/iOS.md "Exporting"): an
///   app for iPhone and iPad, arm64. Without Xcode's iOS SDK the note says how to install it.
///   Its rows, shown only for iOS:
///   - **Run on**: Simulator (signed ad hoc) or Device (signed with an identity and a
///     provisioning profile, plus an .ipa).
///   - **Simulator**: the device to run in (default: an iPhone of the newest iOS runtime), and
///     **Run after export**: install and launch it there (or on the connected device), its output in the console.
///   - **Bundle ID**, **Version** and build number, **Orientation**: Project.json's `build.mobile`.
///   - **Team ID**, **Signing identity** (Automatic: the first Apple Development identity in the
///     keychain), **Profile** (empty: the newest of Xcode's profiles for the bundle ID), and **Sign**
///     (off: an unsigned device app, to sign elsewhere): `build.ios`.
///   The project fields are saved to Project.json (`settings.setProject`) when the export starts.
/// - **Android** (macOS or Linux with the Android SDK, NDK, a JDK and the Swift SDK for Android;
///   GameExporterAndroid.swift, the engine's docs/Android.md "Exporting"): an APK and/or App Bundle,
///   arm64-v8a. Without the tools the note says what to install. It shares **Bundle ID**, **Version**,
///   **Orientation** and **Run after export** with iOS, and adds, shown only for Android:
///   - **Format**: APK (installable), App Bundle (AAB, for Google Play; needs bundletool) or both.
///   - **Run on**: Automatic (the only connected device, else an emulator), a connected device or an
///     installed emulator (started with a window when it isn't running): `build.android.device` / `avd`.
///   - **Keystore** and **Key alias**: the release key (`build.android.keystore` / `keyAlias`);
///     empty signs with the debug keystore. Debug builds always use the debug keystore. The
///     passwords are never saved: they come from ACRO_ANDROID_KEYSTORE_PASSWORD /
///     ACRO_ANDROID_KEY_PASSWORD or the macOS keychain (the Keystore tooltip says how).
///   They are saved to Project.json (`build.mobile`, `build.android`) when the export starts.
/// - **Output folder**: where the app or game folder goes; empty is the default
///   (`Build/<platform>-<arch>[-debug]` in the project). Choose… opens a folder picker.
///
/// The choice is remembered for the session (`EditorGameExport.lastChoice`). The toolbar's
/// Build Game button opens it; Enter or Export starts the build and closes it, Esc or Cancel
/// closes it.
@MainActor
public final class ExportDialog: Widget {
    /// What the dialog picks.
    public struct Choice: Equatable, Sendable {
        public var platform: CookPlatform
        public var architecture: BuildArchitecture
        public var configuration: BuildConfiguration
        public var useDocker: Bool
        /// The output folder (absolute, or relative to the project folder); nil: the default.
        public var output: String?
        /// Web: the renderer the page starts with.
        public var webRenderer: WebRenderer
        /// iOS: Simulator or device.
        public var iosTarget: IOSExportTarget
        /// iOS: install and launch the app after exporting.
        public var runAfterExport: Bool
        /// iOS devices: sign the app (false: unsigned).
        public var signs: Bool
        /// Android: APK, AAB or both.
        public var androidFormat: AndroidPackageFormat
        /// Web: serve the export and open it after exporting (Run after export).
        public var runWeb: Bool

        public init(platform: CookPlatform = .current, architecture: BuildArchitecture = .current,
                    configuration: BuildConfiguration = .release, useDocker: Bool = false, output: String? = nil,
                    webRenderer: WebRenderer = .auto, iosTarget: IOSExportTarget = .simulator, runAfterExport: Bool = false,
                    signs: Bool = true, androidFormat: AndroidPackageFormat = .apk, runWeb: Bool = false) {
            self.runWeb = runWeb
            self.androidFormat = androidFormat
            self.iosTarget = iosTarget
            self.runAfterExport = runAfterExport
            self.signs = signs
            self.webRenderer = webRenderer
            self.platform = platform
            self.architecture = architecture
            self.configuration = configuration
            self.useDocker = useDocker
            self.output = output
        }

        /// `game.build`'s arguments for it.
        public var arguments: GameBuildCommand.Arguments {
            let ios = platform == .ios, android = platform == .android
            return .init(output: output, platform: platform, configuration: configuration, architecture: architecture,
                         docker: useDocker ? true : nil, renderer: platform == .web && webRenderer != .auto ? webRenderer : nil,
                         iosTarget: ios ? iosTarget : nil,
                         run: (platform.isMobile && runAfterExport) || (platform == .web && runWeb) ? true : nil,
                         sign: ios && iosTarget == .device && !signs ? false : nil, format: android ? androidFormat : nil)
        }
    }

    private unowned let session: EditorSession
    public private(set) var choice: Choice
    private let card: VStack
    private let platformMenu: Dropdown
    private let architectureMenu: Dropdown
    private let configurationMenu: Dropdown
    private let rendererMenu: Dropdown
    private let dockerBox = Checkbox("Build in Docker", name: "exportDocker")
    private let outputField = TextField(placeholder: "", name: "exportOutput")
    private let chooseButton = Button("Choose…", name: "exportChooseOutput")
    private let note = Label("", role: .caption, name: "exportNote")
    // iOS (rows hidden for other platforms).
    private let iosTargetMenu = Dropdown(options: IOSExportTarget.allCases.map(\.title), name: "exportIOSTarget")
    private let simulatorMenu = Dropdown(options: ["Default (newest iPhone)"], name: "exportIOSSimulator")
    private let runBox = Checkbox("Run after export", name: "exportIOSRun")
    private let signBox = Checkbox("Sign (off: an unsigned app to sign elsewhere)", isOn: true, name: "exportIOSSign")
    private let bundleIDField = TextField(placeholder: "", name: "exportIOSBundleID")
    private let versionField = TextField(placeholder: "1.0", name: "exportIOSVersion")
    private let buildNumberField = TextField(placeholder: "1", name: "exportIOSBuildNumber")
    private let orientationMenu = Dropdown(options: MobileOrientation.allCases.map(\.title), name: "exportIOSOrientation")
    private let teamField = TextField(placeholder: "From the profile", name: "exportIOSTeam")
    private let identityMenu = Dropdown(options: ["Automatic (Apple Development)"], name: "exportIOSIdentity")
    private let profileField = TextField(placeholder: "Automatic: Xcode's profile for the bundle ID", name: "exportIOSProfile")
    // Android (rows hidden for other platforms).
    private let androidFormatMenu = Dropdown(options: AndroidPackageFormat.allCases.map(\.title), name: "exportAndroidFormat")
    private let androidDeviceMenu = Dropdown(options: [ExportDialog.androidAutomatic], name: "exportAndroidDevice")
    private let keystoreField = TextField(placeholder: "None: the debug keystore", name: "exportAndroidKeystore")
    private let keyAliasField = TextField(placeholder: "The keystore's first key", name: "exportAndroidKeyAlias")
    // Web (rows hidden for other platforms).
    private let webTexturesMenu = Dropdown(options: ExportDialog.webTextureChoices.map(\.title), name: "exportWebTextures")
    private let webRunBox = Checkbox("Run after export (serve it and open it)", name: "exportWebRun")
    private let webOpenMenu = Dropdown(options: [WebOpenTarget.browser.title], name: "exportWebOpen")
    private var webRows: [Widget] = []
    /// The Texture packs menu's items: nil ships every family.
    static let webTextureChoices: [(families: [TextureFamily]?, title: String)] = [
        (nil, "BC and ASTC (each player downloads the one its GPU samples)"),
        ([.bc], "BC only (desktop GPUs)"),
        ([.astc], "ASTC only (phones, Apple silicon)"),
    ]
    static let webAndroidAutomatic = "Android: the connected device (USB)"
    /// `build.web` as the rows edit it; saved to Project.json on Export.
    public private(set) var webSettings = WebBuildSettings()
    /// Rows iOS and Android share (bundle ID, version, orientation, run after export).
    private var mobileRows: [Widget] = []
    private var iosRows: [Widget] = []
    private var deviceRows: [Widget] = []
    private var androidRows: [Widget] = []
    /// The connected Android devices and installed emulators, listed the first time Android is picked.
    private var androidDevices: [AndroidDevice]?
    private var androidAVDs: [String] = []
    static let androidAutomatic = "Automatic (the connected device, else an emulator)"
    /// The Simulator devices and signing identities, listed the first time iOS is picked.
    private var simulators: [IOSSimulatorDevice]?
    private var identities: [IOSSigning.Identity] = []
    /// `build.mobile` and `build.ios` as the fields edit them; saved to Project.json on Export.
    public private(set) var mobile = MobileAppSettings()
    public private(set) var iosSettings = IOSBuildSettings()
    /// `build.android` as the fields edit it; saved to Project.json on Export.
    public private(set) var androidSettings = AndroidBuildSettings()
    private let exportButton = Button("Export", role: .primary, name: "exportStart")
    private var isClosed = false

    /// Called after the dialog closed.
    public var onClose: (() -> Void)?

    static let platforms = CookPlatform.allCases
    static let architectures = BuildArchitecture.allCases
    static let configurations = BuildConfiguration.allCases
    static let renderers = WebRenderer.allCases

    public init(session: EditorSession, initial: Choice? = nil) {
        self.session = session
        self.choice = initial ?? session.gameExport.lastChoice ?? Choice()
        platformMenu = Dropdown(options: [], name: "exportPlatform")
        architectureMenu = Dropdown(options: [], name: "exportArchitecture")
        configurationMenu = Dropdown(options: Self.configurations.map(\.title), name: "exportConfiguration")
        rendererMenu = Dropdown(options: Self.renderers.map(\.title), name: "exportRenderer")
        let heading = Label("Export Game", role: .heading, name: "exportTitle")
        let cancel = Button("Cancel", name: "exportCancel")
        let footer = HStack(spacing: 8, name: "exportFooter", [Spacer(), cancel, exportButton])
        note.wraps = true
        card = VStack(spacing: 10, padding: EdgeInsets(18), name: "exportCard", [heading, Separator()])
        super.init(name: "exportDialog")
        card.background = .clear  // drawn by `draw`, with its shadow
        addChild(card)
        row("Platform", platformMenu, tooltip: "The operating system the game runs on")
        row("Architecture", architectureMenu, tooltip: "The CPU the game runs on: x86_64 (Intel, AMD) or arm64 (Apple silicon, ARM)")
        row("Configuration", configurationMenu,
            tooltip: "Release: optimized, what to ship. Debug: unoptimized, with assertions and debug info, for tracking down problems")
        row("Renderer", rendererMenu,
            tooltip: "Web: what the page starts with. Auto uses WebGPU where the browser has it, else WebGL 2 (particles simulate "
                + "on the CPU there). Players can switch with ?renderer= or the game's settings")
        webRows.append(row("Texture packs", webTexturesMenu,
                           tooltip: "The texture packs the export ships (build.web.textureFamilies). Both: the page downloads the one "
                           + "the browser's GPU samples (BC on most desktops, ASTC on phones and Apple silicon); one family makes the "
                           + "export smaller, and GPUs without it decode its textures when they load"))
        webRows.append(row("", webRunBox, tooltip: "After exporting, serve the folder from the editor (http://localhost:\(WebExportServer.defaultPort), "
                           + "else the next free port; build.web.port) and open it. The server runs until the next run, Stop Web "
                           + "Server or quitting the editor"))
        webRows.append(row("Open in", webOpenMenu, tooltip: "Where Run after export opens the game (build.web.open): this computer's "
                           + "browser; Chrome on an Android device connected over USB with USB debugging on (adb reverse makes it "
                           + "localhost there, so WebGPU works); or other devices on the same network, whose addresses go to the "
                           + "console (plain HTTP from another address isn't a secure context, so they use WebGL 2)"))
        row("", dockerBox, tooltip: "Build a Linux game in a Docker container with the Linux Swift toolchain: from any machine, "
            + "for either architecture (the other one emulated, slower). Needs Docker installed and running")
        iosRows.append(row("Run on", iosTargetMenu, tooltip: "Simulator: the iOS Simulator on this Mac, signed ad hoc. Device: iPhones "
                           + "and iPads, signed with your identity and a provisioning profile, plus an .ipa"))
        iosRows.append(row("Simulator", simulatorMenu, tooltip: "The Simulator device Run after export uses (build.ios.simulator)"))
        androidRows.append(row("Format", androidFormatMenu, tooltip: "APK: installs with adb or from a file. App Bundle (AAB): what "
                               + "Google Play takes (needs bundletool). Both writes the two"))
        androidRows.append(row("Run on", androidDeviceMenu, tooltip: "Where Run after export installs the app: a connected device "
                               + "(USB debugging on) or an emulator, started with a window if it isn't running. Automatic: the only "
                               + "connected device, else the first emulator (build.android.device / build.android.avd)"))
        mobileRows.append(row("", runBox, tooltip: "Install and launch the app after exporting: in the Simulator (booted and shown if needed), "
                              + "on the connected device or in an Android emulator. Its output goes to the console"))
        mobileRows.append(row("Bundle ID", bundleIDField, tooltip: "The app's identifier, reverse-DNS (com.example.mygame): "
                              + "build.mobile.identifier, the Android package name. An iOS device build needs a provisioning profile for it"))
        let buildLabel = Label("Build", role: .secondary, name: "exportIOSBuildLabel")
        buildLabel.style.shrink = 0
        for field in [versionField, buildNumberField] {
            field.style.grow = 1
            field.style.shrink = 1
            field.style.minWidth = 0
        }
        mobileRows.append(row("Version", HStack(spacing: 6, name: "exportIOSVersionRow", [versionField, buildLabel, buildNumberField]),
                              tooltip: "The version players see (build.mobile.version) and the build number, raised for every "
                              + "upload (build.mobile.buildNumber; Android's versionCode)"))
        mobileRows.append(row("Orientation", orientationMenu, tooltip: "Which way the game is held: build.mobile.orientation"))
        androidRows.append(row("Keystore", keystoreField, tooltip: "The release keystore (.jks), relative to the project or absolute: "
                               + "build.android.keystore. Empty: signed with the debug keystore (fine for testing; Google Play needs your "
                               + "own key). Its passwords are never saved: set ACRO_ANDROID_KEYSTORE_PASSWORD (and ACRO_ANDROID_KEY_PASSWORD "
                               + "if the key's differs) before starting the editor, or add them to the keychain: security "
                               + "add-generic-password -s \(AndroidSigning.storeKeychainService) -a <alias> -w"))
        androidRows.append(row("Key alias", keyAliasField, tooltip: "The key in the keystore (build.android.keyAlias). Empty: its first key"))
        deviceRows.append(row("Team ID", teamField, tooltip: "Your Apple Developer team (ten characters, developer.apple.com › "
                              + "Membership): picks the provisioning profile. build.ios.teamID"))
        deviceRows.append(row("Signing identity", identityMenu, tooltip: "The certificate to sign with, from the keychain. Automatic: "
                              + "the first Apple Development one. build.ios.signingIdentity"))
        deviceRows.append(row("Profile", profileField, tooltip: "The provisioning profile (.mobileprovision). Empty: the newest of "
                              + "Xcode's profiles for the bundle ID and team. build.ios.provisioningProfile"))
        deviceRows.append(row("", signBox, tooltip: "Off: leave the device app unsigned, to sign it elsewhere (it can't be installed as is)"))
        outputField.style.grow = 1
        outputField.style.shrink = 1
        outputField.style.minWidth = 0
        chooseButton.style.shrink = 0
        row("Output folder", HStack(spacing: 6, name: "exportOutputRow", [outputField, chooseButton]),
            tooltip: "Where the app or game folder goes (its previous build there is replaced). Empty: the project's Build folder")
        card.addChild(note)
        card.addChild(Spacer(grow: 0, minLength: 4))
        card.addChild(footer)

        let build = GameBuildCommand.id.rawValue
        for widget in [platformMenu, architectureMenu, configurationMenu, rendererMenu, dockerBox, outputField, chooseButton, exportButton,
                       iosTargetMenu, simulatorMenu, runBox, signBox, bundleIDField, versionField, buildNumberField, orientationMenu,
                       teamField, identityMenu, profileField, androidFormatMenu, androidDeviceMenu, keystoreField, keyAliasField,
                       webTexturesMenu, webRunBox, webOpenMenu] as [Widget] {
            widget.command = build
        }
        mobile = session.project?.settings.build?.mobile ?? MobileAppSettings()
        iosSettings = session.project?.settings.build?.ios ?? IOSBuildSettings()
        androidSettings = session.project?.settings.build?.android ?? AndroidBuildSettings()
        keystoreField.text = androidSettings.keystore ?? ""
        keyAliasField.text = androidSettings.keyAlias ?? ""
        if initial == nil, session.gameExport.lastChoice == nil, let format = androidSettings.format { choice.androidFormat = format }
        webSettings = session.project?.settings.build?.web ?? WebBuildSettings()
        if initial == nil, session.gameExport.lastChoice == nil, let renderer = webSettings.renderer { choice.webRenderer = renderer }
        webTexturesMenu.onChange = { [unowned self] index in
            guard Self.webTextureChoices.indices.contains(index) else { return }
            webSettings.textureFamilies = Self.webTextureChoices[index].families
            refresh()
        }
        webRunBox.onChange = { [unowned self] on in
            choice.runWeb = on
            refresh()
        }
        webOpenMenu.onChange = { [unowned self] index in
            (webSettings.open, webSettings.device) = webOpenTarget(at: index)
            refresh()
        }
        androidFormatMenu.onChange = { [unowned self] index in
            guard AndroidPackageFormat.allCases.indices.contains(index) else { return }
            choice.androidFormat = AndroidPackageFormat.allCases[index]
            refresh()
        }
        androidDeviceMenu.onChange = { [unowned self] index in
            let (device, avd) = androidTarget(at: index)
            androidSettings.device = device
            androidSettings.avd = avd
            refresh()
        }
        bundleIDField.text = mobile.identifier ?? ""
        versionField.text = mobile.version ?? ""
        buildNumberField.text = mobile.buildNumber ?? ""
        teamField.text = iosSettings.teamID ?? ""
        profileField.text = iosSettings.provisioningProfile ?? ""
        iosTargetMenu.onChange = { [unowned self] index in
            guard IOSExportTarget.allCases.indices.contains(index) else { return }
            choice.iosTarget = IOSExportTarget.allCases[index]
            refresh()
        }
        simulatorMenu.onChange = { [unowned self] index in
            let devices = simulators ?? []
            iosSettings.simulator = index > 0 && devices.indices.contains(index - 1) ? devices[index - 1].name : nil
            refresh()
        }
        identityMenu.onChange = { [unowned self] index in
            iosSettings.signingIdentity = index > 0 && identities.indices.contains(index - 1) ? identities[index - 1].name : nil
            refresh()
        }
        orientationMenu.onChange = { [unowned self] index in
            guard MobileOrientation.allCases.indices.contains(index) else { return }
            mobile.orientation = MobileOrientation.allCases[index] == .landscape ? nil : MobileOrientation.allCases[index]
            refresh()
        }
        runBox.onChange = { [unowned self] on in
            choice.runAfterExport = on
            refresh()
        }
        signBox.onChange = { [unowned self] on in
            choice.signs = on
            refresh()
        }
        let text = { (field: TextField) -> String? in
            let trimmed = field.text.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? nil : trimmed
        }
        let commitIOS: (String) -> Void = { [unowned self] _ in
            mobile.identifier = text(bundleIDField)
            mobile.version = text(versionField)
            mobile.buildNumber = text(buildNumberField)
            iosSettings.teamID = text(teamField)
            iosSettings.provisioningProfile = text(profileField)
            androidSettings.keystore = text(keystoreField)
            androidSettings.keyAlias = text(keyAliasField)
            refresh()
        }
        for field in [bundleIDField, versionField, buildNumberField, teamField, profileField, keystoreField, keyAliasField] {
            field.onChange = commitIOS
            field.onSubmit = commitIOS
            field.onEndEditing = commitIOS
        }
        outputField.text = choice.output ?? ""
        cancel.action = { [unowned self] in close() }
        exportButton.action = { [unowned self] in export() }
        platformMenu.onChange = { [unowned self] index in
            guard Self.platforms.indices.contains(index) else { return }
            setPlatform(Self.platforms[index])
        }
        architectureMenu.onChange = { [unowned self] index in
            guard Self.architectures.indices.contains(index) else { return }
            choice.architecture = Self.architectures[index]
            refresh()
        }
        configurationMenu.onChange = { [unowned self] index in
            guard Self.configurations.indices.contains(index) else { return }
            choice.configuration = Self.configurations[index]
            refresh()
        }
        rendererMenu.onChange = { [unowned self] index in
            guard Self.renderers.indices.contains(index) else { return }
            choice.webRenderer = Self.renderers[index]
            refresh()
        }
        dockerBox.onChange = { [unowned self] on in
            choice.useDocker = on && choice.platform == .linux
            refresh()
        }
        let commitOutput: (String) -> Void = { [unowned self] text in setOutput(text) }
        outputField.onSubmit = commitOutput
        outputField.onEndEditing = commitOutput
        outputField.onChange = commitOutput
        chooseButton.action = { [unowned self] in chooseOutput() }
        refresh()
    }

    public override var accessibilityRole: UIAccessibilityRole { .dialog }
    public override var accessibilityText: String? { "Export Game" }

    /// Shows the dialog over everything in `context`.
    public func present(in context: UIContext) {
        context.presentOverlay(self)
    }

    /// Closes the dialog without exporting (like Cancel or Esc).
    public func close() {
        guard !isClosed else { return }
        context?.dismissOverlay(self)
        finishClosing()
    }

    public override func overlayDismissed() { finishClosing() }

    private func finishClosing() {
        guard !isClosed else { return }
        isClosed = true
        onClose?()
    }

    /// Why the iOS or Android fields can't be used, or nil.
    public var iosProblem: String? {
        if choice.platform == .android {
            if let identifier = mobile.identifier, let problem = AndroidManifest.packageNameProblem(identifier) { return problem }
            if choice.androidFormat.writesAAB, unavailableReason == nil, let problem = AndroidToolchain.find().bundleProblem { return problem }
            return nil
        }
        guard choice.platform == .ios else { return nil }
        if let identifier = mobile.identifier, let problem = MobileAppMetadata.identifierProblem(identifier) { return problem }
        if choice.iosTarget == .device, choice.runAfterExport, !choice.signs { return "An unsigned app can't run on a device: turn Sign on" }
        return nil
    }

    /// Why Export is disabled, or nil when it can run.
    public var unavailableReason: String? {
        session.commands.unavailableReason(GameBuildCommand.id)
            ?? EditorGameExport.unbuildableReason(platform: choice.platform, architecture: choice.architecture, docker: choice.useDocker)
    }

    /// Picks `choice` (as the controls would).
    public func select(_ choice: Choice) {
        self.choice = choice
        if !outputField.isFocused { outputField.text = choice.output ?? "" }
        refresh()
    }

    /// Picks `platform`: Linux on another platform turns on Docker (the only way to build it
    /// there), any other platform turns it off. iOS and Android are arm64.
    public func setPlatform(_ platform: CookPlatform) {
        choice.platform = platform
        if platform.isMobile { choice.architecture = .arm64 }
        // A Mac cross-compiles Windows games for x86_64 only (docs/WindowsCross.md in the engine).
        if platform == .windows && CookPlatform.current == .macos { choice.architecture = .x86_64 }
        if platform != .linux {
            choice.useDocker = false
        } else if CookPlatform.current != .linux {
            choice.useDocker = true
        }
        refresh()
    }

    /// The output folder from the field (trimmed; empty is the default).
    public func setOutput(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        choice.output = trimmed.isEmpty ? nil : trimmed
        refresh()
    }

    /// The folder picker (macOS); elsewhere the field is the way to type one.
    private func chooseOutput() {
        guard FilePicker.isAvailable,
              let url = FilePicker.chooseFolder(title: "Export the game into", prompt: "Choose") else { return }
        let path = displayPath(url)
        outputField.text = path
        setOutput(path)
    }

    /// The folder the build goes into for the current choice.
    public var outputFolder: URL? {
        guard let project = session.project else { return nil }
        if let output = choice.output {
            let expanded = output.hasPrefix("~") ? NSString(string: output).expandingTildeInPath : output
            return URL(fileURLWithPath: expanded, relativeTo: project.root).standardizedFileURL
        }
        return GameExporter.defaultOutput(for: project, platform: choice.platform, configuration: choice.configuration,
                                          architecture: choice.architecture, iosTarget: choice.iosTarget)
    }

    /// `url` relative to the project folder when it is inside it.
    private func displayPath(_ url: URL) -> String {
        guard let root = session.project?.root.standardizedFileURL.path else { return url.path }
        let path = url.standardizedFileURL.path
        return path.hasPrefix(root + "/") ? String(path.dropFirst(root.count + 1)) : path
    }

    /// Starts the build with the current choice and closes the dialog; the build's progress goes to the console.
    public func export() {
        if outputField.isFocused { setOutput(outputField.text) }
        guard unavailableReason == nil, iosProblem == nil else { return }
        session.gameExport.lastChoice = choice
        if choice.platform == .ios { saveIOSSettings() }
        if choice.platform == .android { saveAndroidSettings() }
        if choice.platform == .web { saveWebSettings() }
        var arguments = choice.arguments
        arguments.output = outputFolder?.path ?? choice.output
        do {
            _ = try session.commands.start(GameBuildCommand.self, arguments)
            close()
        } catch {
            note.text = "\(error)"
        }
    }

    /// Writes the iOS fields to Project.json (`build.mobile`, `build.ios`) when they changed.
    public func saveIOSSettings() {
        guard let project = session.project else { return }
        var build = project.settings.build ?? GameBuildSettings()
        let newMobile = mobile == MobileAppSettings() ? nil : mobile
        let newIOS = iosSettings == IOSBuildSettings() ? nil : iosSettings
        guard build.mobile != newMobile || build.ios != newIOS else { return }
        build.mobile = newMobile
        build.ios = newIOS
        session.run(SettingsSetProjectCommand.self, .init(build: build))
    }

    /// Writes the Android fields to Project.json (`build.mobile`, `build.android`) when they changed.
    public func saveAndroidSettings() {
        guard let project = session.project else { return }
        var build = project.settings.build ?? GameBuildSettings()
        let newMobile = mobile == MobileAppSettings() ? nil : mobile
        let newAndroid = androidSettings == AndroidBuildSettings() ? nil : androidSettings
        guard build.mobile != newMobile || build.android != newAndroid else { return }
        build.mobile = newMobile
        build.android = newAndroid
        session.run(SettingsSetProjectCommand.self, .init(build: build))
    }

    /// Writes the Web rows and the renderer to Project.json (`build.web`) when they changed.
    public func saveWebSettings() {
        guard let project = session.project else { return }
        var build = project.settings.build ?? GameBuildSettings()
        var web = webSettings
        web.renderer = choice.webRenderer == .auto ? nil : choice.webRenderer
        if web.open == .browser { web.open = nil }
        let newWeb = web == WebBuildSettings() ? nil : web
        guard build.web != newWeb else { return }
        build.web = newWeb
        session.run(SettingsSetProjectCommand.self, .init(build: build))
    }

    /// The Open in menu's items after "this computer's browser" and the automatic Android one: the
    /// connected devices (emulators included), then the network.
    private var webOpenDevices: [AndroidDevice] { androidDevices ?? [] }

    /// What the Open in menu's item `index` picks: browser (0), Android automatic (1), a device, the network (last).
    private func webOpenTarget(at index: Int) -> (WebOpenTarget?, String?) {
        let devices = webOpenDevices
        if index == 1 { return (.android, nil) }
        if index >= 2, devices.indices.contains(index - 2) { return (.android, devices[index - 2].serial) }
        if index == devices.count + 2 { return (.network, nil) }
        return (nil, nil)
    }

    /// The Open in menu's index of the saved target.
    private var webOpenIndex: Int {
        let devices = webOpenDevices
        switch webSettings.open ?? .browser {
        case .browser: return 0
        case .network: return devices.count + 2
        case .android:
            if let serial = webSettings.device, let index = devices.firstIndex(where: { $0.serial == serial }) { return index + 2 }
            return 1
        }
    }

    /// The Open in menu's items (the Android devices listed once, when Web is first picked).
    private func loadWebChoices() {
        if androidDevices == nil { loadAndroidChoices() }
        let options = [WebOpenTarget.browser.title, Self.webAndroidAutomatic] + webOpenDevices.map { "Android: \($0.title)" }
            + [WebOpenTarget.network.title]
        if webOpenMenu.options != options { webOpenMenu.options = options }
    }

    /// The device serial or emulator the Android Run on menu's item `index` picks (0: automatic).
    private func androidTarget(at index: Int) -> (device: String?, avd: String?) {
        let devices = androidDevices ?? []
        if index > 0, devices.indices.contains(index - 1) {
            let device = devices[index - 1]
            return device.isEmulator && device.avd != nil ? (nil, device.avd) : (device.serial, nil)
        }
        let avds = androidMenuAVDs
        if index > devices.count, avds.indices.contains(index - 1 - devices.count) { return (nil, avds[index - 1 - devices.count]) }
        return (nil, nil)
    }

    /// The emulators the menu lists after the devices: those not running already.
    private var androidMenuAVDs: [String] {
        let running = Set((androidDevices ?? []).compactMap(\.avd))
        return androidAVDs.filter { !running.contains($0) }
    }

    /// The menu index of the saved device or emulator (0: automatic).
    private var androidTargetIndex: Int {
        let devices = androidDevices ?? []
        if let serial = androidSettings.device, let index = devices.firstIndex(where: { $0.serial == serial }) { return index + 1 }
        if let avd = androidSettings.avd {
            if let index = devices.firstIndex(where: { $0.avd == avd }) { return index + 1 }
            if let index = androidMenuAVDs.firstIndex(of: avd) { return devices.count + 1 + index }
        }
        return 0
    }

    /// The connected devices and installed emulators for the menu (listed once, when Android is first picked).
    private func loadAndroidChoices() {
        guard androidDevices == nil else { return }
        let toolchain = AndroidToolchain.find()
        let hasADB = toolchain.adb.map { FileManager.default.isExecutableFile(atPath: $0.path) } ?? false
        androidDevices = hasADB ? ((try? AndroidDevices.devices(toolchain: toolchain)) ?? []).filter(\.isReady) : []
        androidAVDs = AndroidDevices.avds(toolchain: toolchain)
        androidDeviceMenu.options = [Self.androidAutomatic] + (androidDevices ?? []).map { "Device: \($0.title)" }
            + androidMenuAVDs.map { "Emulator: \($0)" }
    }

    /// The Simulator devices and signing identities for the menus (listed once, when iOS is first picked).
    private func loadIOSChoices() {
        guard simulators == nil else { return }
        simulators = IOSToolchain.find().problem == nil ? ((try? IOSSimulator.devices()) ?? []) : []
        let found = GameModuleBuilder.run(["security", "find-identity", "-v", "-p", "codesigning"], in: URL(fileURLWithPath: "/"))
        identities = IOSSigning.identities(inFindIdentityOutput: found.output)
        simulatorMenu.options = ["Default (newest iPhone)"] + (simulators ?? []).map(\.title)
        identityMenu.options = ["Automatic (Apple Development)"] + identities.map(\.name)
    }

    /// Pushes the choice into the controls, the note and the Export button.
    public func refresh() {
        let host = CookPlatform.current
        let platforms = Self.platforms.map { platform -> String in
            if platform == host { return "\(platform.title) (this machine)" }
            if platform == .web { return "Web (WebAssembly: WebGPU or WebGL 2 browsers)" }
            if platform == .ios { return "iOS (iPhone, iPad: Simulator or device)" }
            if platform == .android { return "Android (APK or App Bundle: devices and the emulator)" }
            if platform == .windows && host == .macos { return "Windows (cross-compiled: .exe and DLLs)" }
            return platform == .linux ? "\(platform.title) (in Docker)" : "\(platform.title) (build on \(platform.title))"
        }
        if platformMenu.options != platforms { platformMenu.options = platforms }
        let architectures = Self.architectures.map { arch -> String in
            let title = arch.title(on: choice.platform)
            if choice.useDocker { return arch == .current ? title : "\(title) (emulated, slower)" }
            let crossWindows = choice.platform == .windows && host == .macos
            return (choice.platform == host || crossWindows) && !arch.canBuild(for: choice.platform) ? "\(title) (not on this machine)" : title
        }
        if architectureMenu.options != architectures { architectureMenu.options = architectures }
        sync(platformMenu, Self.platforms.firstIndex(of: choice.platform))
        sync(architectureMenu, Self.architectures.firstIndex(of: choice.architecture))
        sync(configurationMenu, Self.configurations.firstIndex(of: choice.configuration))
        sync(rendererMenu, Self.renderers.firstIndex(of: choice.webRenderer))
        rendererMenu.isEnabled = choice.platform == .web
        if dockerBox.isOn != choice.useDocker { dockerBox.isOn = choice.useDocker }
        dockerBox.isEnabled = choice.platform == .linux
        architectureMenu.isEnabled = choice.platform != .web && !choice.platform.isMobile
        let ios = choice.platform == .ios, android = choice.platform == .android, isMobile = choice.platform.isMobile
        if ios { loadIOSChoices() }
        if android { loadAndroidChoices() }
        let web = choice.platform == .web
        if web { loadWebChoices() }
        for row in webRows where row.isHidden == web { row.isHidden = !web }
        if web {
            sync(webTexturesMenu, Self.webTextureChoices.firstIndex { $0.families == webSettings.textureFamilies } ?? 0)
            if webRunBox.isOn != choice.runWeb { webRunBox.isOn = choice.runWeb }
            sync(webOpenMenu, webOpenIndex)
            webOpenMenu.isEnabled = choice.runWeb
        }
        for row in mobileRows where row.isHidden == isMobile { row.isHidden = !isMobile }
        for row in iosRows where row.isHidden == ios { row.isHidden = !ios }
        for row in androidRows where row.isHidden == android { row.isHidden = !android }
        let device = ios && choice.iosTarget == .device
        for row in deviceRows where row.isHidden == device { row.isHidden = !device }
        if ios {
            sync(iosTargetMenu, IOSExportTarget.allCases.firstIndex(of: choice.iosTarget))
            sync(simulatorMenu, iosSettings.simulator.flatMap { name in (simulators ?? []).firstIndex { $0.name == name }.map { $0 + 1 } } ?? 0)
            sync(identityMenu, iosSettings.signingIdentity.flatMap { name in identities.firstIndex { $0.name == name }.map { $0 + 1 } } ?? 0)
            simulatorMenu.isEnabled = choice.iosTarget == .simulator
            runBox.title = choice.iosTarget == .simulator ? "Run after export (in the Simulator)" : "Run after export (on the connected device)"
            if signBox.isOn != choice.signs { signBox.isOn = choice.signs }
        }
        if android {
            sync(androidFormatMenu, AndroidPackageFormat.allCases.firstIndex(of: choice.androidFormat))
            sync(androidDeviceMenu, androidTargetIndex)
            runBox.title = "Run after export (on the device or emulator)"
        }
        if isMobile {
            sync(orientationMenu, MobileOrientation.allCases.firstIndex(of: mobile.orientation ?? .landscape))
            if runBox.isOn != choice.runAfterExport { runBox.isOn = choice.runAfterExport }
            if let project = session.project {
                let identifier = MobileAppMetadata.defaultIdentifier(for: project.settings.build?.name ?? project.name)
                if bundleIDField.placeholder != identifier { bundleIDField.placeholder = identifier }
            }
        }
        chooseButton.isEnabled = FilePicker.isAvailable && session.project != nil
        chooseButton.tooltip = FilePicker.isAvailable ? "Pick the output folder" : "Type the folder in the field (no folder picker here)"
        if let project = session.project {
            let placeholder = displayPath(GameExporter.defaultOutput(for: project, platform: choice.platform, configuration: choice.configuration,
                                                                     architecture: choice.architecture))
            if outputField.placeholder != placeholder { outputField.placeholder = placeholder }
        }

        let reason = unavailableReason ?? iosProblem
        exportButton.isEnabled = reason == nil
        exportButton.tooltip = reason ?? "Cook the scenes and build the game; progress goes to the console"
        let text: String
        if let reason {
            text = reason
        } else if let folder = outputFolder {
            let what = choice.platform == .macos ? "an app"
                : choice.platform == .ios ? (choice.iosTarget == .simulator ? "an iOS app for the Simulator"
                                             : choice.signs ? "a signed iOS app and .ipa" : "an unsigned iOS app and .ipa")
                : choice.platform == .android ? (choice.androidFormat == .apk ? "an Android APK" : choice.androidFormat == .aab
                                                 ? "an Android App Bundle" : "an Android APK and App Bundle")
                    + (choice.configuration == .debug || androidSettings.keystore == nil ? " (signed with the debug keystore)" : " (signed with your keystore)")
                : choice.platform == .web ? "a static web folder (host it on any web server)" : "a game folder"
            let first = choice.useDocker
                ? "The first Docker build downloads the Swift toolchain and compiles the engine: many minutes."
                : choice.platform == .web
                ? "The first \(choice.configuration.rawValue) build compiles the engine for WebAssembly: many minutes."
                : choice.platform == .ios
                ? "The first \(choice.configuration.rawValue) build compiles the engine for iOS: minutes."
                    + (choice.iosTarget == .device && choice.signs ? " Signing needs a provisioning profile for the bundle ID (Xcode makes one: see the Profile tooltip)." : "")
                : choice.platform == .android
                ? "The first \(choice.configuration.rawValue) build compiles the engine for Android: minutes."
                : "The first \(choice.configuration.rawValue) build for an architecture compiles the engine: minutes."
            text = "Builds \(what) into \(displayPath(folder))/ (the previous one there is replaced). \(first)" + webRunNote
        } else {
            text = ""
        }
        if note.text != text { note.text = text }
    }

    /// What Run after export does with a Web export, for the note ("" when it's off).
    private var webRunNote: String {
        guard choice.platform == .web, choice.runWeb else { return "" }
        let port = webSettings.port ?? WebExportServer.defaultPort
        switch webSettings.open ?? .browser {
        case .browser:
            return " Then serves it at http://localhost:\(port) and opens it in this computer's browser."
        case .android:
            let device = webSettings.device.map { serial in webOpenDevices.first { $0.serial == serial }?.title ?? serial } ?? "the connected Android device"
            return " Then serves it at http://localhost:\(port) and opens it on \(device) (adb reverse: WebGPU works there)."
        case .network:
            return " Then serves it on the local network (port \(port)); the addresses go to the console. Other devices use WebGL 2 "
                + "(WebGPU needs localhost or HTTPS)."
        }
    }

    private func sync(_ menu: Dropdown, _ index: Int?) {
        if let index, menu.selectedIndex != index { menu.select(index) }
    }

    @discardableResult
    private func row(_ label: String, _ editor: Widget, tooltip: String) -> Widget {
        let title = Label(label, role: .secondary, name: "exportLabel")
        title.style.width = 120
        title.style.shrink = 1
        title.style.minWidth = 60
        title.tooltip = tooltip
        editor.style.grow = 1
        editor.style.shrink = 1
        editor.style.minWidth = 0
        editor.tooltip = tooltip
        let row = HStack(spacing: 8, name: "exportRow", [title, editor])
        card.addChild(row)
        return row
    }

    // MARK: Widget

    public override func overlayFrame(in viewport: UIRect) -> UIRect { viewport }

    public override func layoutChildren() {
        card.padding = EdgeInsets(theme.dialogPadding)
        let width = min(520, max(frame.width - 32, 200))
        let height = min(card.measure(width: width).y, max(frame.height - 32, 160))
        card.layout(in: UIRect(x: (frame.x + (frame.width - width) / 2).rounded(), y: (frame.y + (frame.height - height) / 2).rounded(),
                               width: width, height: height))
    }

    public override func handleEvent(_ event: UIEvent) -> Bool {
        switch event {
        case .pointerDown, .pointerUp, .pointerMove, .scroll:
            return true  // modal: nothing behind it reacts
        case .key(let e) where e.key == .escape:
            close()
            return true
        case .key(let e) where e.key == .enter:
            export()
            return true
        default:
            return false
        }
    }

    public override func draw(_ list: UIDrawList, theme: UITheme) {
        list.fillRect(frame, color: theme.modalDim)
        let radii = UICornerRadii(theme.dialogCornerRadius)
        list.fillRect(card.frame.inset(by: -6), color: theme.shadow.withAlpha(theme.shadow.a / 2), radii: UICornerRadii(theme.dialogCornerRadius + 6))
        list.fillRect(card.frame, color: theme.popupBackground, radii: radii)
        list.strokeRect(card.frame, color: theme.popupBorder, width: theme.borderWidth, radii: radii)
    }
}
