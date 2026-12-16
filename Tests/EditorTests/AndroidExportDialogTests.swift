import Engine
import Foundation
import Testing
@testable import EditorCore

// The Android export in the editor (engine docs/Android.md "Exporting"): the Export Game dialog's
// Android rows become `game.build`'s arguments and Project.json's build.mobile / build.android.
// Nothing here builds the engine for Android (that is `Editor --build-game --platform android --run`).

@MainActor private func androidDialogSession() throws -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("AndroidExportDialogTests-\(UUID().uuidString)/Game")
    try session.commands.run(ProjectNewCommand.self, .init(path: folder.path))
    return session
}

@MainActor @Suite struct AndroidExportDialogTests {
    @Test func androidRowsDriveTheArgumentsAndProjectSettings() throws {
        let session = try androidDialogSession()
        let dialog = ExportDialog(session: session)
        let format = try #require(dialog.descendant(named: "exportAndroidFormat") as? Dropdown)
        let device = try #require(dialog.descendant(named: "exportAndroidDevice") as? Dropdown)
        let keystore = try #require(dialog.descendant(named: "exportAndroidKeystore") as? TextField)
        let alias = try #require(dialog.descendant(named: "exportAndroidKeyAlias") as? TextField)
        let bundleID = try #require(dialog.descendant(named: "exportIOSBundleID") as? TextField)
        let iosTarget = try #require(dialog.descendant(named: "exportIOSTarget") as? Dropdown)
        let team = try #require(dialog.descendant(named: "exportIOSTeam") as? TextField)
        // Hidden until Android is picked.
        #expect(format.isHiddenInDialog && keystore.isHiddenInDialog && bundleID.isHiddenInDialog)
        dialog.setPlatform(.android)
        #expect(dialog.choice.platform == .android && dialog.choice.architecture == .arm64)
        // The Android rows and the shared mobile rows show; the iOS ones don't.
        #expect(!format.isHiddenInDialog && !device.isHiddenInDialog && !keystore.isHiddenInDialog && !alias.isHiddenInDialog)
        #expect(!bundleID.isHiddenInDialog && iosTarget.isHiddenInDialog && team.isHiddenInDialog)
        #expect(device.options.first == ExportDialog.androidAutomatic)
        let architecture = try #require(dialog.descendant(named: "exportArchitecture"))
        #expect(!architecture.isEnabled)
        #expect(dialog.unavailableReason == GameExporter.unbuildableReason(platform: .android, architecture: .arm64, useDocker: false))
        #expect(dialog.outputFolder?.lastPathComponent == "android")
        var arguments = dialog.choice.arguments
        #expect(arguments.platform == .android && arguments.format == .apk && arguments.run == nil && arguments.iosTarget == nil)

        format.onChange?(AndroidPackageFormat.allCases.firstIndex(of: .both)!)  // as when picked
        let run = try #require(dialog.descendant(named: "exportIOSRun") as? Checkbox)
        run.onChange?(true)
        arguments = dialog.choice.arguments
        #expect(arguments.format == .both && arguments.run == true && arguments.sign == nil)
        let configuration = try #require(dialog.descendant(named: "exportConfiguration") as? Dropdown)
        configuration.onChange?(BuildConfiguration.allCases.firstIndex(of: .debug)!)
        #expect(dialog.outputFolder?.lastPathComponent == "android-debug")

        // A bundle ID iOS takes but Android doesn't.
        bundleID.text = "com.example.my-game"
        bundleID.onChange?(bundleID.text)
        #expect(dialog.iosProblem?.contains("hyphens") == true)
        bundleID.text = "com.example.game"
        bundleID.onChange?(bundleID.text)
        #expect(dialog.iosProblem == nil || dialog.iosProblem?.contains("bundletool") == true)
        keystore.text = " keys/release.jks "
        keystore.onChange?(keystore.text)
        alias.text = "upload"
        alias.onChange?(alias.text)
        dialog.saveAndroidSettings()
        let build = try #require(session.project?.settings.build)
        #expect(build.mobile == MobileAppSettings(identifier: "com.example.game"))
        #expect(build.android == AndroidBuildSettings(keystore: "keys/release.jks", keyAlias: "upload"))
        #expect(build.ios == nil)
        // Reopened, it shows them.
        let again = ExportDialog(session: session, initial: dialog.choice)
        #expect((again.descendant(named: "exportAndroidKeystore") as? TextField)?.text == "keys/release.jks")
        #expect(again.androidSettings.keyAlias == "upload" && again.choice.androidFormat == .both)

        dialog.setPlatform(.current)
        #expect(format.isHiddenInDialog && bundleID.isHiddenInDialog && dialog.choice.arguments.format == nil
                && dialog.choice.arguments.run == nil)
    }
}

private extension Widget {
    /// Whether this widget or a container of it is hidden.
    var isHiddenInDialog: Bool { !isEffectivelyVisible }
}
