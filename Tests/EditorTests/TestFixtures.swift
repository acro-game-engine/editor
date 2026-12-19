import Foundation

/// glTF models for import tests (Tests/Fixtures/glTF): Khronos's glTF-Sample-Models, as the
/// engine's tests have them (LICENSE.md there).
let glTFFixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Fixtures/glTF")
