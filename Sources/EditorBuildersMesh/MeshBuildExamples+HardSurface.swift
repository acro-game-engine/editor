import EditorCore
import Engine
import Foundation

// An example of hard-surface detail (EngineMeshBuild/MeshBuildCuts.swift, MeshBuildText.swift,
// MeshBuildDecals.swift): a sci-fi crate with recessed panels, vents, a seam, bolt holes, an
// engraved serial number, stencilled lettering and hazard stripes.

extension MeshBuildExamples {
    static var hardSurfaceExamples: [MeshBuildExample] { [sciFiCrate] }

    /// A bevelled metal crate detailed with exact cuts, engraved text and decals.
    public static var sciFiCrate: MeshBuildExample {
        MeshBuildExample(name: "Sci-Fi Crate", about: "1 x 0.7 x 0.7 m, front at -Z. One bevelled box carries every detail as exact cuts: children with blend \"subtract\" are cut out of it (crisp edges, the box keeps its look and edge wear) and drawn as nothing. Front Panel is a 2 cm recess, mirrored onto the back (mirror z); its own look (a darker paint) paints the recess. Vent Right is one slot repeated 5 times and mirrored to the left side. Seam is a panel line all round: a thin box with a smaller box (Seam Core, blend subtract) cut out of it, so it only cuts the outer centimeter. Bolt holes are cylinders mirrored to the four corners of the lid. Serial is text used as a cutter (engraved, turned [0,-90,0] to face +X). The decals lie on the surface: Stencil lands on the recess floor (from front, it falls on the first surface behind its position), Hazard paints yellow and black stripes below it, and Label is lettering on the lid (from top).", build: decoded(sciFiCrateJSON))
    }

    static let sciFiCrateJSON = #"""
        {"parts": [
          {"name":"Crate","shape":"box","position":[0,0.35,0],"size":[1,0.7,0.7],"bevel":0.03,"segments":16,"look":"paintedMetal","color":[0.3,0.36,0.32],"wear":0.5},
          {"name":"Front Panel","shape":"box","parent":"Crate","position":[0,0.02,-0.35],"size":[0.72,0.4,0.04],"blend":"subtract","mirror":"z","look":"paintedMetal","color":[0.17,0.2,0.18],"wear":0.3},
          {"name":"Vent Right","shape":"box","parent":"Crate","position":[0.5,-0.12,0],"size":[0.04,0.02,0.4],"blend":"subtract","repeat":{"count":5,"offset":[0,0.05,0]},"mirror":"x","color":[0.04,0.04,0.04],"roughness":0.8},
          {"name":"Seam","shape":"box","parent":"Crate","position":[0,0.27,0],"size":[1.1,0.012,0.8],"blend":"subtract"},
          {"name":"Seam Core","shape":"box","parent":"Seam","size":[0.98,0.04,0.68],"blend":"subtract"},
          {"name":"Bolt Front Left","shape":"cylinder","parent":"Crate","position":[-0.42,0.35,-0.27],"size":[0.035,0.04,0.035],"segments":16,"blend":"subtract","mirror":["x","z"],"color":[0.05,0.05,0.05]},
          {"name":"Serial","shape":"text","parent":"Crate","position":[0.5,0.18,0],"rotation":[0,-90,0],"text":"SN-4471","height":0.035,"depth":0.01,"blend":"subtract"},
          {"name":"Stencil","shape":"decal","parent":"Crate","position":[0,0.02,-0.4],"text":"A-17","color":[0.92,0.9,0.84],"roughness":0.6,"decal":{"size":[0.5,0.22]}},
          {"name":"Hazard","shape":"decal","parent":"Crate","position":[0,-0.27,-0.4],"color":[0.95,0.72,0.1],"roughness":0.55,"decal":{"size":[0.9,0.08],"shape":"stripe","stripes":9,"background":[0.06,0.06,0.06]}},
          {"name":"Label","shape":"decal","parent":"Crate","position":[0,0.4,0.05],"text":"CARGO 07","color":[0.92,0.9,0.84],"roughness":0.6,"decal":{"from":"top","size":[0.5,0.12]}}
        ]}
        """#
}
