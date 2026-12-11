import Engine
import Foundation

// The light mesh builds are shown in by `meshBuild.preview` and the Mesh Builder tab. Metals
// only look like metal when they have something to reflect, so the default is a photo studio:
// an HDR environment map made here (no asset) that lights the model through the engine's
// image-based lighting (`SceneEnvironment.sky = .map`: SH9 diffuse irradiance and GGX-prefiltered
// reflections, EnvironmentLighting.swift), next to a directional key light.
//
// The studio is neutral gray, so colors read true: walls brightening softly from the horizon to
// the ceiling, a faint lighter band just above the horizon, a darker floor, and five white
// softboxes making a three-point lookdev setup: a big key front right and high (50 degrees up,
// where the directional key comes from too), a dimmer fill front left, a long strip overhead and
// two narrow rim strips behind and above (high enough to stay out of a close-up's background).
// The preview's orthographic views look straight along the horizon or straight down, so their
// background stays one flat gray close to the old one.
//
// The key used to come from behind the model (rotation (-55, 35, 0) points the light toward -Z,
// so it shone from +Z, the model's back): a face was lit only at grazing angles, where a hard
// light's terminator wanders over every small undulation of a smooth surface (soft light
// blotches, in every environment, with or without shadows) and the ears cast long shadows
// forward onto the jaw. The key now shines from the front, high, and the hard light is dimmer
// than the softbox around it; its shadow map is fitted to the model (`fitShadows`) instead of
// cascades over 60 m of view.

/// What a mesh build is lit by in previews (`meshBuild.preview {environment}`) and the Mesh Builder tab.
public enum MeshBuildPreviewEnvironment: String, Codable, CaseIterable, Sendable {
    /// A neutral photo studio (an HDR map with softboxes) lighting the model and reflected by it (default).
    case studio
    /// The procedural sky (blue above, ground below, the sun's glow), as outdoors.
    case outdoor
    /// The hemisphere ambient alone (no image-based lighting, nothing to reflect): the old look.
    case flat

    /// The key the studio map is registered under with a `SceneRenderer` (`registerStudio(in:)`).
    static let studioTextureKey = "editor:meshBuildStudio"
    static let studioSize = (width: 512, height: 256)

    /// The scene's `SceneEnvironment` for this light.
    package var sceneEnvironment: SceneEnvironment {
        switch self {
        case .studio:
            SceneEnvironment(ambientIntensity: 0.6, fogDensity: 0, sky: .map, environmentMap: TextureHandle(Self.studioTextureKey))
        case .outdoor:
            SceneEnvironment(ambientIntensity: 0.6, fogDensity: 0, sky: .procedural)
        case .flat:
            SceneEnvironment(ambientIntensity: 0.6, fogDensity: 0)
        }
    }

    /// Where the key light comes from: degrees around from the model's front (-Z) toward its
    /// right (+X), and above the horizon. High and in front, as a portrait key: the terminator
    /// (where the hard key's light ends) falls along the sides of a face, not across it.
    static let keyAngles = (azimuth: Float(35), elevation: Float(50))

    /// The unit direction toward the key light (the studio's key softbox is there too).
    package static var towardKey: Vec3 {
        let a = keyAngles.azimuth * .pi / 180, e = keyAngles.elevation * .pi / 180
        return Vec3(sinf(a) * cosf(e), sinf(e), -cosf(a) * cosf(e))
    }

    /// The directional key light's intensity. In the studio most of the key is the big softbox
    /// in the map (soft, wrapping light), so the hard light, whose terminator shows every small
    /// undulation of a smooth surface it grazes, is dimmer than the sun outdoors.
    var keyIntensity: Float {
        switch self {
        case .studio: return 0.9
        case .outdoor: return 2.2
        case .flat: return 1.8
        }
    }

    /// Adds the key light (a shadowed directional light named "Light") to a preview world.
    @MainActor package func spawnLights(in world: World) {
        world.spawn(Name("Light"), DirectionalLight(intensity: keyIntensity, direction: -Self.towardKey, castsShadows: true))
    }

    /// Fits the key's shadow map to the model's box `lo`...`hi` (one map centered on it) instead
    /// of the default cascades over 60 m of view, so a 2 m figure gets millimeter shadow texels.
    @MainActor package static func fitShadows(in world: World, lo: Vec3, hi: Vec3) {
        guard lo.x <= hi.x else { return }
        var lights: [(Entity, DirectionalLight)] = []
        world.query(DirectionalLight.self) { entity, light in lights.append((entity, light)) }
        let radius = max(length(hi - lo) / 2, 0.05)
        for (entity, var light) in lights {
            light.shadowCenter = (lo + hi) / 2
            light.shadowExtent = radius * 1.05
            light.shadowDistance = radius * 4
            light.cascadeCount = 1
            if light != world.get(DirectionalLight.self, for: entity) { world.add(light, to: entity) }
        }
    }

    /// Uploads the studio map to `renderer` (call once per renderer).
    @MainActor package static func registerStudio(in renderer: SceneRenderer) {
        do {
            renderer.registerTexture(try renderer.device.makeTexture(image: studioImage), key: studioTextureKey)
        } catch {
            print("Mesh Builder: the studio light map can't be uploaded: \(error)")
        }
    }

    /// The studio map (made once).
    static let studioImage = studio(width: studioSize.width, height: studioSize.height)

    /// A softbox: centered at `azimuth` (degrees, 0 toward -Z, 90 toward +X) and `elevation`
    /// (degrees above the horizon), `halfWidth` x `halfHeight` degrees, of `radiance`.
    struct Softbox {
        var azimuth: Float
        var elevation: Float
        var halfWidth: Float
        var halfHeight: Float
        var radiance: Float
    }

    static let softboxes = [
        // key, front right and high, around the directional key light (`keyAngles`)
        Softbox(azimuth: keyAngles.azimuth, elevation: keyAngles.elevation, halfWidth: 24, halfHeight: 18, radiance: 2.8),
        Softbox(azimuth: -50, elevation: 20, halfWidth: 20, halfHeight: 20, radiance: 1.0),  // fill, front left
        Softbox(azimuth: 0, elevation: 82, halfWidth: 60, halfHeight: 7, radiance: 1.4),     // strip overhead
        Softbox(azimuth: 150, elevation: 35, halfWidth: 6, halfHeight: 20, radiance: 2.4),   // rims behind, above (out of a close-up's background)
        Softbox(azimuth: -150, elevation: 35, halfWidth: 6, halfHeight: 20, radiance: 2.4),
    ]

    /// Linear radiance of the studio in direction `d` (unit).
    static func studioRadiance(_ d: Vec3) -> Float {
        func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float {
            let t = min(max((x - a) / (b - a), 0), 1)
            return t * t * (3 - 2 * t)
        }
        let elevation = asinf(min(max(d.y, -1), 1)) * 180 / .pi
        let azimuth = atan2f(d.x, -d.z) * 180 / .pi
        var wall = 0.11 + 0.15 * powf(max(d.y, 0), 0.7)
        wall += 0.05 * expf(-powf((elevation - 6) / 5, 2))  // a faint band above the horizon
        let floor: Float = 0.07
        var value = floor + (wall - floor) * smooth(-3, 1, elevation)
        for box in softboxes {
            var da = (azimuth - box.azimuth + 180).truncatingRemainder(dividingBy: 360)
            if da < 0 { da += 360 }
            let across = abs(da - 180) * cosf(box.elevation * .pi / 180)
            let inside = smooth(box.halfWidth + 1.5, box.halfWidth - 1.5, across)
                * smooth(box.halfHeight + 1.5, box.halfHeight - 1.5, abs(elevation - box.elevation))
            value += (box.radiance - value) * inside
        }
        return value
    }

    /// The studio as an equirectangular image (`EnvironmentMath.equirectDirection` layout).
    static func studio(width: Int, height: Int) -> FloatImage {
        var pixels = [Float](repeating: 1, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let d = EnvironmentMath.equirectDirection(Vec2((Float(x) + 0.5) / Float(width), (Float(y) + 0.5) / Float(height)))
                let v = studioRadiance(d)
                let i = (y * width + x) * 4
                pixels[i] = v; pixels[i + 1] = v; pixels[i + 2] = v
            }
        }
        return FloatImage(width: width, height: height, pixels: pixels)
    }
}
