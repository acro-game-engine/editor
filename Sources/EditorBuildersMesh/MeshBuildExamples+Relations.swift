import EditorCore
import Engine
import Foundation

// An example of relative placement (EngineMeshBuild/MeshBuildAttach.swift): a mug set flush on a
// tray, its handle attached to its side, rivets repeated along the tray's rim and a tag on an anchor.

extension MeshBuildExamples {
    static var relationExamples: [MeshBuildExample] { [mugOnTray] }

    /// A mug on a riveted tray, placed by relations instead of numbers.
    public static var mugOnTray: MeshBuildExample {
        MeshBuildExample(name: "Mug on a Riveted Tray", about: "0.3 m tray, 0.1 m mug. No part but the tray has a position worked out by hand: the mug `attach`es to the tray from the top with `flush` (its lathe's bottom on the tray, wherever the tray is or however thick it gets), the handle (a C-shaped sweep, a child of the mug) attaches to the mug's right side at mid height (`at` [0.5, 0.5]: [z, y] fractions seen from the right) with `offset` -0.003 so its ends sink into the wall, and the rivets repeat `along` a closed straight path round the tray's rim every 3 cm, each a child of the tray sunk halfway in. The tray names a `Label` anchor on its right side; the brass tag attaches to it (`at` an anchor's name: the parent's anchor), turned so its +Y follows the anchor's normal (`align`) and set `flush` on the face. Edit the mug's profile or the tray's size and everything follows.", build: decoded(mugOnTrayJSON))
    }

    static let mugOnTrayJSON = #"""
        {"parts": [
          {"name":"Tray","shape":"box","position":[0,0.006,0],"size":[0.3,0.012,0.2],"bevel":0.003,"look":"paintedMetal","color":[0.16,0.3,0.42],"wear":0.4,"anchors":{"Label":{"position":[0.15,0,0],"normal":[1,0,0]}}},
          {"name":"Rivet","shape":"sphere","parent":"Tray","size":[0.008,0.008,0.008],"segments":12,"look":"brass","repeat":{"along":{"path":[[-0.135,0.006,-0.085],[0.135,0.006,-0.085],[0.135,0.006,0.085],[-0.135,0.006,0.085]],"closed":true,"straight":true,"spacing":0.03}}},
          {"name":"Mug","shape":"lathe","parent":"Tray","segments":40,"look":"ceramic","color":[0.85,0.82,0.75],"wall":0.005,"profile":[[0,0],[0.036,0],[0.04,0.006],[0.042,0.05],[0.044,0.1]],"attach":{"from":"top","at":[0.4,0.5],"flush":true}},
          {"name":"Handle","shape":"sweep","parent":"Mug","look":"ceramic","color":[0.85,0.82,0.75],"radius":0.006,"segments":12,"path":[[0,0.028,0],[0.026,0.026,0],[0.034,0,0],[0.026,-0.026,0],[0,-0.028,0]],"attach":{"from":"right","at":[0.5,0.5],"offset":-0.003}},
          {"name":"Tag","shape":"box","parent":"Tray","size":[0.008,0.002,0.04],"color":[0.8,0.7,0.3],"metallic":1,"roughness":0.3,"attach":{"at":"Label","align":"normal","flush":true}}
        ]}
        """#
}
