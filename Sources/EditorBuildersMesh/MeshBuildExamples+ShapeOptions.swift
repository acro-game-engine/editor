import EditorCore
import Engine
import Foundation

// Examples of the shape options (MeshBuildCurveOptions.swift, MeshBuildProfileOptions.swift): a
// fruit bowl (a lathe shell, bananas lofted along curved spines) and a gear train (extruded gears
// with holes and chamfers, a partial-lathe guard, a twisted crank).

extension MeshBuildExamples {
    static var shapeOptionExamples: [MeshBuildExample] { [fruitBowl, gearTrain] }

    /// A glazed bowl with three bananas and an apple.
    public static var fruitBowl: MeshBuildExample {
        MeshBuildExample(name: "Fruit Bowl", about: "0.38 m across, 0.1 m tall. The bowl is a lathe with `wall` 0.008: its profile is the outside, and the importer adds the inside 8 mm in, a rim at the open top and an 8 mm floor (a profile starting on the axis). Each banana is a loft with a `path`: a curved spine its sections follow (`at` is then 0-1 along it, size [across, up] of the direction of travel), so it bends like the fruit instead of being a straight stack; roundness 1.4 gives the faceted section and `rotate` turns the sections a little along it. Repeat lays three side by side (each copy a little higher, resting on the one before), and the stem and tip are its children, so they are copied too. The apple is a lathe whose profile dips into the top; its stalk is a sweep.", build: decoded(fruitBowlJSON))
    }

    static let fruitBowlJSON = #"""
        {"parts": [
          {"name":"Bowl","shape":"lathe","segments":48,"look":"ceramic","color":[0.2,0.42,0.55],"wall":0.008,"profile":[[0,0],[0.07,0],[0.075,0.004],[0.1,0.012],[0.14,0.035],[0.17,0.065],[0.185,0.09],[0.19,0.1]]},
          {"name":"Banana","shape":"loft","parent":"Bowl","position":[0,0.008,-0.036],"rotation":[0,8,0],"color":[0.93,0.78,0.27],"roughness":0.55,"segments":20,"path":[[-0.105,0.06,0],[-0.06,0.027,0],[0,0.017,0],[0.06,0.027,0],[0.105,0.062,0]],"sections":[{"at":0,"size":[0.012,0.012]},{"at":0.1,"size":[0.026,0.026],"roundness":1.4},{"at":0.4,"size":[0.036,0.034],"roundness":1.4,"rotate":8},{"at":0.75,"size":[0.034,0.032],"roundness":1.4,"rotate":15},{"at":0.95,"size":[0.016,0.016],"roundness":1.2},{"at":1,"size":[0.008,0.008]}],"repeat":{"count":3,"offset":[0,0.006,0.035]}},
          {"name":"Banana Stem","shape":"sweep","parent":"Banana","color":[0.42,0.45,0.2],"roughness":0.7,"radius":0.0055,"segments":8,"path":[[-0.103,0.059,0],[-0.115,0.071,0],[-0.119,0.082,0]],"radii":[1,0.9,0.8]},
          {"name":"Banana Tip","shape":"sphere","parent":"Banana","position":[0.106,0.063,0],"size":[0.009,0.009,0.009],"color":[0.2,0.15,0.1],"roughness":0.8},
          {"name":"Apple","shape":"lathe","parent":"Bowl","position":[-0.02,0.03,0.105],"rotation":[8,0,-6],"segments":32,"color":[0.72,0.08,0.06],"roughness":0.35,"profile":[[0,0.004],[0.018,0],[0.036,0.01],[0.044,0.03],[0.04,0.052],[0.026,0.066],[0.01,0.066],[0,0.058]]},
          {"name":"Apple Stalk","shape":"sweep","parent":"Apple","color":[0.3,0.2,0.1],"radius":0.0022,"segments":6,"path":[[0,0.056,0],[0.002,0.07,0],[0.007,0.08,0]]}
        ]}
        """#

    /// A gear and a pinion on a stand, a half-round guard and a twisted crank.
    public static var gearTrain: MeshBuildExample {
        let module: Float = 0.01  // tooth size: pitch radius = module × teeth / 2
        func gear(teeth: Int, phase: Float) -> [Vec2] {
            let pitch = module * Float(teeth) / 2, outer = pitch + module, root = pitch - 1.25 * module
            let step = 2 * Float.pi / Float(teeth)
            var points: [Vec2] = []
            for k in 0..<teeth {
                let c = phase + Float(k) * step
                for (r, a) in [(root, -0.3), (outer, -0.13), (outer, 0.13), (root, 0.3), (root, 0.5)] as [(Float, Float)] {
                    let angle = c + a * step
                    points.append(round(Vec2(cosf(angle), sinf(angle)) * r))
                }
            }
            return points
        }
        func circle(_ center: Vec2, _ r: Float, _ count: Int = 16) -> [Vec2] {
            (0..<count).map { k in round(center + Vec2(cosf(Float(k) / Float(count) * 2 * .pi), sinf(Float(k) / Float(count) * 2 * .pi)) * r) }
        }
        let steel = Vec3(0.62, 0.63, 0.65)
        var big = MeshBuildPart(name: "Gear", shape: .extrude, parent: "Axle", rotation: Vec3(90, 0, 0), size: Vec3(1, 1, 0.02), segments: 24,
                                color: steel, bevel: 0.002, profile: gear(teeth: 18, phase: 0), look: "brushedMetal", wear: 0.3)
        big.holes = [circle(.zero, 0.012)] + (0..<5).map { k in
            let a = Float(k) / 5 * 2 * .pi + .pi / 10
            return circle(Vec2(cosf(a), sinf(a)) * 0.045, 0.016)
        }
        big.chamfer = true
        var pinion = MeshBuildPart(name: "Pinion", shape: .extrude, parent: "Pinion Axle", rotation: Vec3(90, 0, 0), size: Vec3(1, 1, 0.02),
                                   segments: 24, color: Vec3(0.75, 0.55, 0.25), bevel: 0.002, profile: gear(teeth: 10, phase: .pi / 10),
                                   look: "brass", wear: 0.3)
        pinion.holes = [circle(.zero, 0.012)]
        pinion.chamfer = true
        // A ring of [radius, depth] turned 120° about the axle, over the gear's top left.
        var guardPart = MeshBuildPart(name: "Guard", shape: .lathe, parent: "Stand", position: Vec3(-0.06, 0.01, -0.0525), rotation: Vec3(90, 0, 150),
                                      segments: 48, color: Vec3(0.75, 0.12, 0.08), profile: [Vec2(0.108, -0.0375), Vec2(0.117, -0.0375),
                                      Vec2(0.117, 0.0375), Vec2(0.108, 0.0375)], look: "paintedMetal", wear: 0.5)
        guardPart.angle = 120
        var crank = MeshBuildPart(name: "Crank", shape: .sweep, parent: "Axle", position: Vec3(0, 0.032, 0), color: Vec3(0.2, 0.2, 0.22),
                                  profile: [Vec2(-0.009, -0.003), Vec2(0.009, -0.003), Vec2(0.009, 0.003), Vec2(-0.009, 0.003)],
                                  path: [Vec3(0, 0, 0), Vec3(0, 0, -0.035), Vec3(0, 0, -0.07)], look: "rustyMetal")
        crank.twist = .total(180)
        let parts = [
            MeshBuildPart(name: "Stand", shape: .box, position: Vec3(0, 0.15, 0.04), size: Vec3(0.42, 0.3, 0.03), bevel: 0.005,
                          look: "wood", wear: 0.4),
            MeshBuildPart(name: "Axle", shape: .cylinder, parent: "Stand", position: Vec3(-0.06, 0.01, -0.04), rotation: Vec3(-90, 0, 0),
                          size: Vec3(0.022, 0.07, 0.022), color: steel, look: "polishedMetal"),
            big,
            MeshBuildPart(name: "Pinion Axle", shape: .cylinder, parent: "Stand", position: Vec3(0.08, 0.01, -0.04), rotation: Vec3(-90, 0, 0),
                          size: Vec3(0.022, 0.05, 0.022), color: steel, look: "polishedMetal"),
            pinion, guardPart, crank,
            MeshBuildPart(name: "Knob", shape: .cylinder, parent: "Crank", position: Vec3(0, 0.018, -0.066), size: Vec3(0.018, 0.03, 0.018),
                          color: Vec3(0.12, 0.08, 0.05), look: "wood"),
        ]
        return MeshBuildExample(name: "Gear Train", about: "0.42 m wide, 0.3 m tall, front at -Z. The gears are extrudes (their outlines are 5 points a tooth, both with tooth size 0.01 m, so 18 and 10 teeth sit 0.14 m apart and mesh) on axles along Z (the axles turn [-90,0,0]; the gears turn back [90,0,0] in their space, children inherit rotation, so they face front); `holes` cuts the bore and five lightening holes, and `bevel` with `chamfer` cuts their front and back edges at 45°. The guard is a lathe of a small rectangle (radius 0.108-0.117, depth 0.075 m) turned only `angle` 120° (its cut ends are capped), rotated [90,0,150] so its axis runs along Z and it arches over the gear's top left. The crank is a flat-bar sweep straight down from the axle's front end with `twist` 180, so it turns half a turn along its length; the knob hangs from it.", build: MeshBuild(parts: parts))
    }

    /// `v` to 0.1 mm, so the listed build reads cleanly.
    private static func round(_ v: Vec2) -> Vec2 { Vec2((v.x * 10_000).rounded() / 10_000, (v.y * 10_000).rounded() / 10_000) }
}
