import Engine
import Foundation
import Testing
@testable import EditorCore

// The iOS export in the editor (engine docs/iOS.md "Exporting"): the Export Game dialog's iOS rows
// become `game.build`'s arguments and Project.json's build.mobile / build.ios. Nothing here builds the engine for iOS (that is
// `Editor --build-game --platform ios --run`).

@MainActor private func iosDialogSession() throws -> EditorSession {
    let log = EditorLog()
    log.echoesToStandardOutput = false
    let session = EditorSession(document: EditorDocument(), log: log)
    session.newDocument()
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("IOSExportDialogTests-\(UUID().uuidString)/Game")
    try session.commands.run(ProjectNewCommand.self, .init(path: folder.path))
    return session
}

@MainActor @Suite struct IOSExportDialogTests {
    @Test func iosRowsDriveTheArgumentsAndProjectSettings() throws {
        let session = try iosDialogSession()
        let dialog = ExportDialog(session: session)
        let target = try #require(dialog.descendant(named: "exportIOSTarget") as? Dropdown)
        let team = try #require(dialog.descendant(named: "exportIOSTeam") as? TextField)
        let bundleID = try #require(dialog.descendant(named: "exportIOSBundleID") as? TextField)
        // Hidden until iOS is picked.
        #expect(target.isHiddenInDialog && team.isHiddenInDialog)
        dialog.setPlatform(.ios)
        #expect(dialog.choice.platform == .ios && dialog.choice.architecture == .arm64)
        #expect(!target.isHiddenInDialog && team.isHiddenInDialog)  // device rows only for devices
        let architecture = try #require(dialog.descendant(named: "exportArchitecture"))
        #expect(!architecture.isEnabled)
        #expect(dialog.unavailableReason == GameExporter.unbuildableReason(platform: .ios, architecture: .arm64, useDocker: false))
        #expect(dialog.outputFolder?.lastPathComponent == "ios-simulator")
        var arguments = dialog.choice.arguments
        #expect(arguments.platform == .ios && arguments.iosTarget == .simulator && arguments.run == nil && arguments.sign == nil)
        #expect(bundleID.placeholder == MobileAppMetadata.defaultIdentifier(for: session.project!.name))

        target.onChange?(IOSExportTarget.allCases.firstIndex(of: .device)!)  // as when picked
        #expect(dialog.choice.iosTarget == .device && !team.isHiddenInDialog)
        #expect(dialog.outputFolder?.lastPathComponent == "ios-device")
        let run = try #require(dialog.descendant(named: "exportIOSRun") as? Checkbox)
        let sign = try #require(dialog.descendant(named: "exportIOSSign") as? Checkbox)
        run.onChange?(true)
        sign.onChange?(false)
        #expect(dialog.iosProblem?.contains("unsigned") == true)
        sign.onChange?(true)
        #expect(dialog.iosProblem == nil)
        arguments = dialog.choice.arguments
        #expect(arguments.iosTarget == .device && arguments.run == true && arguments.sign == nil)

        // The project fields go to Project.json's build.mobile / build.ios.
        bundleID.text = "not valid"
        bundleID.onChange?(bundleID.text)
        #expect(dialog.iosProblem?.contains("identifier") == true)
        bundleID.text = "com.example.game"
        bundleID.onChange?(bundleID.text)
        team.text = " AB12CD34EF "
        team.onChange?(team.text)
        let orientation = try #require(dialog.descendant(named: "exportIOSOrientation") as? Dropdown)
        orientation.onChange?(MobileOrientation.allCases.firstIndex(of: .portrait)!)
        dialog.saveIOSSettings()
        let build = try #require(session.project?.settings.build)
        #expect(build.mobile == MobileAppSettings(identifier: "com.example.game", orientation: .portrait))
        #expect(build.ios == IOSBuildSettings(teamID: "AB12CD34EF"))
        // Reopened, it shows them.
        let again = ExportDialog(session: session, initial: dialog.choice)
        #expect((again.descendant(named: "exportIOSBundleID") as? TextField)?.text == "com.example.game")
        #expect(again.mobile.orientation == .portrait && again.iosSettings.teamID == "AB12CD34EF")

        dialog.setPlatform(.current)
        #expect(target.isHiddenInDialog && dialog.choice.arguments.iosTarget == nil && dialog.choice.arguments.run == nil)
    }
}

private extension Widget {
    /// Whether this widget or a container of it is hidden.
    var isHiddenInDialog: Bool { !isEffectivelyVisible }
}
