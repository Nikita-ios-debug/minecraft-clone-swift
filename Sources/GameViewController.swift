import UIKit
import SceneKit
import AVFoundation
import GameController

enum BlockType: Int, Codable, CaseIterable {
    case air = 0, grass, dirt, stone, wood, leaves, sand, water, glass, brick
    var isSolid: Bool { self != .air && self != .water }
    var isTransparent: Bool { self == .air || self == .water || self == .glass || self == .leaves }
    var color: UIColor {
        switch self {
        case .air: return .clear
        case .grass: return UIColor(red: 0.25, green: 0.65, blue: 0.2, alpha: 1)
        case .dirt: return UIColor(red: 0.45, green: 0.3, blue: 0.15, alpha: 1)
        case .stone: return UIColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)
        case .wood: return UIColor(red: 0.4, green: 0.25, blue: 0.1, alpha: 1)
        case .leaves: return UIColor(red: 0.15, green: 0.55, blue: 0.15, alpha: 1)
        case .sand: return UIColor(red: 0.9, green: 0.85, blue: 0.6, alpha: 1)
        case .water: return UIColor(red: 0.2, green: 0.4, blue: 0.9, alpha: 0.7)
        case .glass: return UIColor(red: 0.8, green: 0.95, blue: 1.0, alpha: 0.3)
        case .brick: return UIColor(red: 0.65, green: 0.25, blue: 0.2, alpha: 1)
        }
    }
    func generateTexture() -> UIImage {
        if self == .air { return UIImage() }
        let s = 16
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s)).image { ctx in
            let cg = ctx.cgContext
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            color.getRed(&r, green: &g, blue: &b, alpha: &a)
            for y in 0..<s { for x in 0..<s {
                let n = CGFloat.random(in: -0.08...0.08)
                UIColor(red: max(0,min(1,r+n)), green: max(0,min(1,g+n)), blue: max(0,min(1,b+n)), alpha: a).setFill()
                cg.fill(CGRect(x: x, y: y, width: 1, height: 1))
            }}
        }
    }
    var displayName: String {
        switch self {
        case .air: return "air"
        case .grass: return "grass"
        case .dirt: return "dirt"
        case .stone: return "stone"
        case .wood: return "wood"
        case .leaves: return "leaves"
        case .sand: return "sand"
        case .water: return "water"
        case .glass: return "glass"
        case .brick: return "brick"
        }
    }
}

struct BlockPosition: Hashable, Codable {
    let x: Int, y: Int, z: Int
    func vector(blockSize: CGFloat) -> SCNVector3 { SCNVector3(CGFloat(x)*blockSize, CGFloat(y)*blockSize, CGFloat(z)*blockSize) }
    func adding(_ dx: Int, _ dy: Int, _ dz: Int) -> BlockPosition { BlockPosition(x: x+dx, y: y+dy, z: z+dz) }
}

private extension SCNVector3 {
    func plus(_ o: SCNVector3) -> SCNVector3 { SCNVector3(x+o.x, y+o.y, z+o.z) }
    func minus(_ o: SCNVector3) -> SCNVector3 { SCNVector3(x-o.x, y-o.y, z-o.z) }
    func times(_ s: Float) -> SCNVector3 { SCNVector3(x*s, y*s, z*s) }
}

struct PerlinNoise {
    private let p: [Int]
    init(seed: Int = 0) {
        var arr = Array(0..<256)
        var st = UInt64(bitPattern: Int64(seed)) &+ 0x9E3779B97F4A7C15
        func nxt() -> UInt64 { st = st &* 6364136223846793005 &+ 1442695040888963407; return st }
        for i in stride(from: 255, through: 1, by: -1) { arr.swapAt(i, Int(nxt() % UInt64(i+1))) }
        p = arr + arr
    }
    func noise(x: Double, y: Double) -> Double {
        let xi = Int(floor(x)) & 255, yi = Int(floor(y)) & 255
        let xf = x - floor(x), yf = y - floor(y)
        let u = fade(xf), v = fade(yf)
        let aa = p[p[xi]+yi], ab = p[p[xi]+yi+1], ba = p[p[xi+1]+yi], bb = p[p[xi+1]+yi+1]
        return lerp(lerp(grad(aa,xf,yf), grad(ba,xf-1,yf), u), lerp(grad(ab,xf,yf-1), grad(bb,xf-1,yf-1), u), v)
    }
    func noise3D(x: Double, y: Double, z: Double) -> Double {
        let xi = Int(floor(x)) & 255, yi = Int(floor(y)) & 255, zi = Int(floor(z)) & 255
        let xf = x-floor(x), yf = y-floor(y), zf = z-floor(z)
        let u = fade(xf), v = fade(yf), w = fade(zf)
        let aaa = p[p[p[xi]+yi]+zi], aba = p[p[p[xi]+yi+1]+zi], aab = p[p[p[xi]+yi]+zi+1], abb = p[p[p[xi]+yi+1]+zi+1]
        let baa = p[p[p[xi+1]+yi]+zi], bba = p[p[p[xi+1]+yi+1]+zi], bab = p[p[p[xi+1]+yi]+zi+1], bbb = p[p[p[xi+1]+yi+1]+zi+1]
        let y1 = lerp(lerp(grad3(aaa,xf,yf,zf), grad3(baa,xf-1,yf,zf), u), lerp(grad3(aba,xf,yf-1,zf), grad3(bba,xf-1,yf-1,zf), u), v)
        let y2 = lerp(lerp(grad3(aab,xf,yf,zf-1), grad3(bab,xf-1,yf,zf-1), u), lerp(grad3(abb,xf,yf-1,zf-1), grad3(bbb,xf-1,yf-1,zf-1), u), v)
        return lerp(y1, y2, w)
    }
    func fbm(x: Double, y: Double, oct: Int = 4) -> Double {
        var t=0.0, a=1.0, f=1.0, m=0.0
        for _ in 0..<oct { t += noise(x:x*f, y:y*f)*a; m+=a; a*=0.5; f*=2 }
        return t/m
    }
    private func fade(_ t: Double) -> Double { t*t*t*(t*(t*6-15)+10) }
    private func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + t*(b-a) }
    private func grad(_ h: Int, _ x: Double, _ y: Double) -> Double {
        let hh = h & 3, u = hh < 2 ? x : y, v = hh < 2 ? y : x
        return (hh & 2) == 0 ? u : v
    }
    private func grad3(_ h: Int, _ x: Double, _ y: Double, _ z: Double) -> Double {
        let hh = h & 15, u = hh < 8 ? x : y, v = hh < 4 ? y : (hh == 12 || hh == 14 ? x : z)
        return ((hh & 1) == 0 ? u : -u) + ((hh & 2) == 0 ? v : -v)
    }
}

enum Biome: Int, Codable, CaseIterable {
    case plains, forest, desert, mountains, tundra, ocean
    var name: String {
        switch self { case .plains: return "Равнины"; case .forest: return "Лес"; case .desert: return "Пустыня"; case .mountains: return "Горы"; case .tundra: return "Тундра"; case .ocean: return "Океан" }
    }
    var baseHeight: Int {
        switch self { case .plains: return 4; case .forest: return 5; case .desert: return 4; case .mountains: return 15; case .tundra: return 3; case .ocean: return -2 }
    }
    var surfaceBlock: BlockType {
        switch self { case .plains, .forest: return .grass; case .desert: return .sand; case .mountains: return .stone; case .tundra: return .dirt; case .ocean: return .sand }
    }
    var subSurfaceBlock: BlockType {
        switch self { case .plains, .forest: return .dirt; case .desert: return .sand; case .mountains: return .stone; case .tundra: return .dirt; case .ocean: return .sand }
    }
    var treeDensity: Double {
        switch self { case .plains: return 0.005; case .forest: return 0.03; case .desert: return 0; case .mountains: return 0.002; case .tundra: return 0.001; case .ocean: return 0 }
    }
}

struct BiomeMapper {
    let tN: PerlinNoise, hN: PerlinNoise, htN: PerlinNoise
    init(seed: Int) { tN = PerlinNoise(seed: seed&+1); hN = PerlinNoise(seed: seed&+2); htN = PerlinNoise(seed: seed&+3) }
    func biome(at x: Int, z: Int) -> Biome {
        let s = 0.008
        let t = tN.fbm(x: Double(x)*s, y: Double(z)*s, oct: 3)
        let h = hN.fbm(x: Double(x)*s, y: Double(z)*s, oct: 3)
        let hf = htN.fbm(x: Double(x)*s*1.5, y: Double(z)*s*1.5, oct: 3)
        if hf > 0.45 { return .mountains }
        if hf < -0.35 { return .ocean }
        if t < -0.3 { return .tundra }
        if t > 0.35 && h < -0.1 { return .desert }
        if h > 0.15 { return .forest }
        return .plains
    }
}

final class World {
    let blockSize: CGFloat = 1.0, chunkSize = 16
    private(set) var blocks: [BlockPosition: BlockType] = [:]
    var modifiedBlocks: Set<BlockPosition> = []
    struct ChunkKey: Hashable { let x: Int, z: Int }
    func chunkKey(for p: BlockPosition) -> ChunkKey {
        ChunkKey(x: Int(floor(Double(p.x)/Double(chunkSize))), z: Int(floor(Double(p.z)/Double(chunkSize))))
    }
    func getBlock(at p: BlockPosition) -> BlockType { blocks[p] ?? .air }
    func setBlock(_ t: BlockType, at p: BlockPosition, markModified: Bool = true) {
        if t == .air { blocks.removeValue(forKey: p) } else { blocks[p] = t }
        if markModified { modifiedBlocks.insert(p) }
    }
    func blocksInChunk(_ k: ChunkKey) -> [(BlockPosition, BlockType)] {
        let minX = k.x*chunkSize, minZ = k.z*chunkSize
        return blocks.filter { $0.key.x >= minX && $0.key.x < minX+chunkSize && $0.key.z >= minZ && $0.key.z < minZ+chunkSize }.map { ($0.key, $0.value) }
    }
}

final class WorldGenerator {
    let seed: Int, biomeMapper: BiomeMapper
    private let tN, cN, dN, trN: PerlinNoise
    init(seed: Int) {
        self.seed = seed; biomeMapper = BiomeMapper(seed: seed)
        tN = PerlinNoise(seed: seed&+10); cN = PerlinNoise(seed: seed&+20); dN = PerlinNoise(seed: seed&+30); trN = PerlinNoise(seed: seed&+40)
    }
    func surfaceHeight(x: Int, z: Int) -> Int {
        let b = biomeMapper.biome(at: x, z: z), s = 0.02
        let n = tN.fbm(x: Double(x)*s, y: Double(z)*s, oct: 4)
        let d = dN.noise(x: Double(x)*0.1, y: Double(z)*0.1)*2
        return max(0, Int(Double(b.baseHeight) + n*6.0 + d))
    }
    func generateBlock(at p: BlockPosition) -> BlockType {
        let b = biomeMapper.biome(at: p.x, z: p.z), h = surfaceHeight(x: p.x, z: p.z)
        if p.y > h { return b == .ocean && p.y <= 0 ? .water : .air }
        if p.y == h { return b == .ocean || h <= 1 ? .sand : b.surfaceBlock }
        if p.y > h - 4 { return b.subSurfaceBlock }
        if p.y > 1 && p.y < h - 4 && cN.noise3D(x: Double(p.x)*0.06, y: Double(p.y)*0.12, z: Double(p.z)*0.06) > 0.35 { return .air }
        return .stone
    }
    func shouldGenerateTree(x: Int, z: Int) -> Bool {
        let b = biomeMapper.biome(at: x, z: z)
        if b.treeDensity == 0 { return false }
        return trN.noise(x: Double(x)*0.3, y: Double(z)*0.3) > (1.0 - b.treeDensity*10)
    }
    func buildTree(x: Int, baseY: Int, z: Int, world: World) {
        let h = Int.random(in: 4...7)
        for dy in 0..<h {
            let p = BlockPosition(x: x, y: baseY+dy, z: z)
            if world.getBlock(at: p) == .air { world.setBlock(.wood, at: p, markModified: false) }
        }
        let topY = baseY + h
        for dx in -2...2 { for dz in -2...2 { for dy in -1...2 {
            if abs(dx)+abs(dz)+abs(dy) > 3 || (dx == 0 && dz == 0 && dy < 2) { continue }
            let p = BlockPosition(x: x+dx, y: topY+dy, z: z+dz)
            if world.getBlock(at: p) == .air { world.setBlock(.leaves, at: p, markModified: false) }
        }}}
    }
    func generateChunk(key: World.ChunkKey, into world: World) {
        let minX = key.x*world.chunkSize, minZ = key.z*world.chunkSize
        for x in minX..<minX+world.chunkSize { for z in minZ..<minZ+world.chunkSize {
            let h = surfaceHeight(x: x, z: z), b = biomeMapper.biome(at: x, z: z)
            for y in 0...max(h, 0) {
                let blk = generateBlock(at: BlockPosition(x: x, y: y, z: z))
                if blk != .air { world.setBlock(blk, at: BlockPosition(x: x, y: y, z: z), markModified: false) }
            }
            if b == .ocean { for y in max(h+1, 0)...0 { world.setBlock(.water, at: BlockPosition(x: x, y: y, z: z), markModified: false) } }
        }}
    }
}

final class ChunkRenderer {
    private let world: World
    init(world: World) { self.world = world }
    func buildNode(for key: World.ChunkKey) -> SCNNode {
        let node = SCNNode()
        var byType: [BlockType: [BlockPosition]] = [:]
        for (p, t) in world.blocksInChunk(key) { byType[t, default: []].append(p) }
        for (type, positions) in byType {
            let geo = buildGeo(positions: positions, type: type)
            let mat = SCNMaterial()
            mat.diffuse.contents = type.generateTexture()
            mat.lightingModel = .lambert
            if type.isTransparent { mat.transparency = type == .glass ? 0.4 : (type == .water ? 0.7 : 1.0); mat.isDoubleSided = true }
            mat.diffuse.minificationFilter = .nearest; mat.diffuse.magnificationFilter = .nearest
            geo.materials = [mat]
            let n = SCNNode(geometry: geo)
            if type.isSolid {
                n.physicsBody = SCNPhysicsBody(type: .static, shape: SCNPhysicsShape(geometry: geo, options: nil))
                n.physicsBody?.categoryBitMask = 2
            }
            node.addChildNode(n)
        }
        return node
    }
    private func buildGeo(positions: [BlockPosition], type: BlockType) -> SCNGeometry {
        var v: [SCNVector3] = [], n: [SCNVector3] = [], uv: [CGPoint] = [], idx: [Int32] = []
        let half = Float(world.blockSize)/2, full = half*2
        for p in positions {
            let cx = Float(p.x), cy = Float(p.y), cz = Float(p.z)
            func add(_ pos: SCNVector3, _ norm: SCNVector3, _ u: SCNVector3, _ vv: SCNVector3) {
                let b = Int32(v.count), h = full/2
                v.append(contentsOf: [pos.plus(u.times(-h)).plus(vv.times(-h)), pos.plus(u.times(h)).plus(vv.times(-h)), pos.plus(u.times(h)).plus(vv.times(h)), pos.plus(u.times(-h)).plus(vv.times(h))])
                n.append(contentsOf: [norm, norm, norm, norm])
                uv.append(contentsOf: [CGPoint(x:0,y:1), CGPoint(x:1,y:1), CGPoint(x:1,y:0), CGPoint(x:0,y:0)])
                idx.append(contentsOf: [b, b+1, b+2, b, b+2, b+3])
            }
            if !world.getBlock(at: p.adding(1,0,0)).isSolid { add(SCNVector3(cx+half,cy,cz), SCNVector3(1,0,0), SCNVector3(0,0,1), SCNVector3(0,1,0)) }
            if !world.getBlock(at: p.adding(-1,0,0)).isSolid { add(SCNVector3(cx-half,cy,cz), SCNVector3(-1,0,0), SCNVector3(0,0,-1), SCNVector3(0,1,0)) }
            if !world.getBlock(at: p.adding(0,1,0)).isSolid { add(SCNVector3(cx,cy+half,cz), SCNVector3(0,1,0), SCNVector3(1,0,0), SCNVector3(0,0,-1)) }
            if !world.getBlock(at: p.adding(0,-1,0)).isSolid { add(SCNVector3(cx,cy-half,cz), SCNVector3(0,-1,0), SCNVector3(1,0,0), SCNVector3(0,0,1)) }
            if !world.getBlock(at: p.adding(0,0,1)).isSolid { add(SCNVector3(cx,cy,cz+half), SCNVector3(0,0,1), SCNVector3(-1,0,0), SCNVector3(0,1,0)) }
            if !world.getBlock(at: p.adding(0,0,-1)).isSolid { add(SCNVector3(cx,cy,cz-half), SCNVector3(0,0,-1), SCNVector3(1,0,0), SCNVector3(0,1,0)) }
        }
        if v.isEmpty {
            return SCNBox(width: 0.001, height: 0.001, length: 0.001, chamferRadius: 0)
        }
        return SCNGeometry(sources: [SCNGeometrySource(vertices: v), SCNGeometrySource(normals: n), SCNGeometrySource(textureCoordinates: uv)], elements: [SCNGeometryElement(indices: idx, primitiveType: .triangles)])
    }
}

final class ChunkBuilder {
    private let world: World
    private let queue = DispatchQueue(label: "chunk.build", qos: .userInitiated, attributes: .concurrent)
    private var pending: Set<World.ChunkKey> = []
    private var cache: [World.ChunkKey: SCNNode] = [:]
    private let lock = NSLock()
    private var timer: Timer?
    var onReady: ((World.ChunkKey, SCNNode) -> Void)?
    init(world: World) {
        self.world = world
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.process() }
    }
    deinit { timer?.invalidate() }
    func request(_ k: World.ChunkKey) { lock.lock(); pending.insert(k); lock.unlock() }
    func request(_ positions: [BlockPosition]) { lock.lock(); positions.forEach { pending.insert(world.chunkKey(for: $0)) }; lock.unlock() }
    func remove(_ k: World.ChunkKey) { lock.lock(); cache.removeValue(forKey: k); lock.unlock() }
    private func process() {
        lock.lock(); let keys = Array(pending); pending.removeAll(); lock.unlock()
        for k in keys {
            queue.async { [weak self] in
                guard let self = self else { return }
                let node = ChunkRenderer(world: self.world).buildNode(for: k)
                DispatchQueue.main.async {
                    self.lock.lock(); self.cache[k] = node; self.lock.unlock()
                    self.onReady?(k, node)
                }
            }
        }
    }
}

final class Player {
    let node = SCNNode(), cameraNode = SCNNode()
    var isGrounded = false, yaw: Float = 0, pitch: Float = 0
    init() {
        let shape = SCNCapsule(capRadius: 0.3, height: 1.7)
        let physicsShape = SCNPhysicsShape(geometry: shape, options: nil)
        node.physicsBody = SCNPhysicsBody(type: .dynamic, shape: physicsShape)
        node.physicsBody?.friction = 0
        node.physicsBody?.restitution = 0
        node.physicsBody?.angularDamping = 1
        node.physicsBody?.damping = 0.9
        node.physicsBody?.angularVelocityFactor = SCNVector3(0, 0, 0)
        node.physicsBody?.categoryBitMask = 1
        node.physicsBody?.collisionBitMask = 2
        node.physicsBody?.contactTestBitMask = 2
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.zNear = 0.05
        cameraNode.camera?.zFar = 300
        cameraNode.camera?.fieldOfView = 75
        cameraNode.position = SCNVector3(0, 0.7, 0)
        node.addChildNode(cameraNode)
    }
    func spawn(at p: SCNVector3) { node.position = p; node.physicsBody?.velocity = SCNVector3Zero }
    func rotate(dY: Float, dP: Float) {
        yaw -= dY; pitch = max(-Float.pi/2.2, min(Float.pi/2.2, pitch - dP))
        node.eulerAngles.y = yaw; cameraNode.eulerAngles.x = pitch
    }
    func move(dir: SCNVector3, run: Bool) {
        let speed: Float = run ? 8 : 5, y = node.eulerAngles.y
        let fwd = SCNVector3(-sin(y), 0, -cos(y)), rgt = SCNVector3(cos(y), 0, -sin(y))
        var mv = SCNVector3Zero
        if dir.z < 0 { mv = mv.plus(fwd) }; if dir.z > 0 { mv = mv.minus(fwd) }
        if dir.x > 0 { mv = mv.plus(rgt) }; if dir.x < 0 { mv = mv.minus(rgt) }
        let len = sqrt(mv.x*mv.x + mv.z*mv.z)
        if len > 0 { mv.x /= len; mv.z /= len }
        let cvx = node.physicsBody?.velocity.x ?? 0, cvz = node.physicsBody?.velocity.z ?? 0
        node.physicsBody?.velocity.x = cvx + (mv.x*speed - cvx)*0.25
        node.physicsBody?.velocity.z = cvz + (mv.z*speed - cvz)*0.25
    }
    func jump() { if isGrounded { node.physicsBody?.velocity.y = 9; isGrounded = false } }
    func updateGrounded() { if (node.physicsBody?.velocity.y ?? 0) < -1.5 { isGrounded = false } }
    var position: SCNVector3 { node.presentation.position }
    var forward: SCNVector3 {
        let y = node.eulerAngles.y, p = cameraNode.eulerAngles.x
        return SCNVector3(-sin(y)*cos(p), sin(p), -cos(y)*cos(p))
    }
}

final class DayNightCycle {
    let sun: SCNNode, ambient: SCNNode, moon: SCNNode
    var time: Float = 0.25
    init(sun: SCNNode, ambient: SCNNode, moon: SCNNode) { self.sun = sun; self.ambient = ambient; self.moon = moon }
    func update(dt: Float) {
        time += dt / 240; if time > 1 { time -= 1 }
        let ang = time*2*Float.pi - Float.pi/2
        sun.eulerAngles = SCNVector3(-ang, 0.3, 0); moon.eulerAngles = SCNVector3(-ang + Float.pi, 0.3, 0)
        let dayF = max(0, min(1, sin(ang)*1.5 + 0.5))
        sun.light?.intensity = CGFloat(1000*dayF); moon.light?.intensity = CGFloat(200*(1-dayF))
        ambient.light?.intensity = CGFloat(150 + 350*dayF)
    }
}

enum SaveManager {
    private static let key = "minecraft_save_v2"
    struct SaveData: Codable {
        let modifiedBlocks: [BlockPosition], blockTypes: [Int]
        let playerPosition: [Float], playerYaw: Float, playerPitch: Float
        let selectedBlock: Int, worldSeed: Int?
    }
    static func save(world: World, player: Player, selected: BlockType, seed: Int) {
        let pos = Array(world.modifiedBlocks), types = pos.map { world.getBlock(at: $0).rawValue }
        let d = SaveData(modifiedBlocks: pos, blockTypes: types, playerPosition: [player.node.position.x, player.node.position.y, player.node.position.z], playerYaw: player.yaw, playerPitch: player.pitch, selectedBlock: selected.rawValue, worldSeed: seed)
        if let e = try? JSONEncoder().encode(d) { UserDefaults.standard.set(e, forKey: key) }
    }
    static func load() -> SaveData? {
        guard let d = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(SaveData.self, from: d)
    }
}

final class SoundManager {
    static let shared = SoundManager()
    enum SoundType { case thud, pop, step, water }
    private let engine = AVAudioEngine()
    private let fmt = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1) ?? AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 44100, channels: 1, interleaved: false)!
    private var isSetup = false
    private init() {}
    private func ensure() {
        guard !isSetup else { return }; isSetup = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient); try? AVAudioSession.sharedInstance().setActive(true); try? engine.start()
    }
    func play(freq: Float, dur: Float = 0.1, type: SoundType = .thud) {
        ensure(); guard engine.isRunning else { return }
        let player = AVAudioPlayerNode(); engine.attach(player); engine.connect(player, to: engine.mainMixerNode, format: fmt)
        let frames = AVAudioFrameCount(Double(dur)*44100)
        guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: frames), let data = buf.floatChannelData?[0] else { engine.detach(player); return }
        buf.frameLength = frames
        for i in 0..<Int(frames) {
            let t = Float(i)/44100, env = exp(-t*(type == .pop ? 20 : 10))
            data[i] = (type == .step || type == .water ? Float.random(in: -1...1) : sin(2 * .pi * freq * t)) * env * 0.3
        }
        player.scheduleBuffer(buf, at: nil, options: .interrupts) { [weak self] in DispatchQueue.main.async { self?.engine.detach(player) } }
        player.play()
    }
    func playBreak(_ t: BlockType) { play(freq: t == .stone ? 80 : 100, dur: 0.12, type: .thud) }
    func playPlace() { play(freq: 150, dur: 0.08, type: .pop) }
    func playStep(_ t: BlockType) { play(freq: 70, dur: 0.06, type: .step) }
    func playJump() { play(freq: 200, dur: 0.1, type: .pop) }
}

final class JoystickView: UIView {
    private let base = CAShapeLayer(), stick = CAShapeLayer(), stickSize: CGFloat = 60
    private(set) var vector: CGPoint = .zero
    var magnitude: CGFloat { sqrt(vector.x*vector.x + vector.y*vector.y) }
    override init(frame: CGRect) { super.init(frame: frame); setup() }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }
    private func setup() {
        isUserInteractionEnabled = true; backgroundColor = .clear
        base.fillColor = UIColor.black.withAlphaComponent(0.3).cgColor; base.strokeColor = UIColor.white.withAlphaComponent(0.5).cgColor; base.lineWidth = 2
        stick.fillColor = UIColor.white.withAlphaComponent(0.5).cgColor
        layer.addSublayer(base); layer.addSublayer(stick)
    }
    override func layoutSubviews() {
        super.layoutSubviews(); base.path = UIBezierPath(ovalIn: bounds).cgPath
        stick.bounds = CGRect(x: 0, y: 0, width: stickSize, height: stickSize)
        stick.path = UIBezierPath(ovalIn: stick.bounds).cgPath
        if stick.position == .zero { stick.position = CGPoint(x: bounds.midX, y: bounds.midY) }
    }
    override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent?) { handle(t.first) }
    override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent?) { handle(t.first) }
    override func touchesEnded(_ t: Set<UITouch>, with e: UIEvent?) { reset() }
    override func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent?) { reset() }
    private func handle(_ touch: UITouch?) {
        guard let t = touch else { return }
        let loc = t.location(in: self), c = CGPoint(x: bounds.midX, y: bounds.midY)
        let r = max(1, min(bounds.width, bounds.height)/2 - stickSize/2)
        var dx = loc.x - c.x, dy = loc.y - c.y; let d = sqrt(dx*dx + dy*dy)
        if d > r { dx = dx/d*r; dy = dy/d*r }
        stick.position = CGPoint(x: c.x + dx, y: c.y + dy); vector = CGPoint(x: dx/r, y: dy/r)
    }
    private func reset() { UIView.animate(withDuration: 0.15) { self.stick.position = CGPoint(x: self.bounds.midX, y: self.bounds.midY) }; vector = .zero }
}

final class Inventory: UIView {
    let blockTypes: [BlockType]
    var selectedIndex = 0 { didSet { updateSelection(); onSelect?(selectedType) } }
    var onSelect: ((BlockType) -> Void)?
    var selectedType: BlockType { blockTypes[selectedIndex] }
    private var buttons: [UIButton] = []
    init(blockTypes: [BlockType]) {
        self.blockTypes = blockTypes
        let cell: CGFloat = 56, pad: CGFloat = 6
        super.init(frame: CGRect(x: 0, y: 0, width: CGFloat(blockTypes.count)*(cell+pad)+pad, height: cell+pad*2))
        backgroundColor = UIColor.black.withAlphaComponent(0.5); layer.cornerRadius = 12
        for (i, t) in blockTypes.enumerated() {
            let b = UIButton(frame: CGRect(x: pad+CGFloat(i)*(cell+pad), y: pad, width: cell, height: cell))
            b.backgroundColor = t.color; b.layer.cornerRadius = 8; b.layer.borderColor = UIColor.white.cgColor; b.tag = i
            b.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside); addSubview(b); buttons.append(b)
        }
        updateSelection()
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func tapped(_ s: UIButton) { selectedIndex = s.tag }
    private func updateSelection() { buttons.enumerated().forEach { $0.element.layer.borderWidth = $0.offset == selectedIndex ? 3 : 0 } }
}

final class HUDView: UIView {
    private let coordL = UILabel(), timeL = UILabel(), biomeL = UILabel(), fpsL = UILabel(), blockL = UILabel()
    private var fpsC = 0, lastUpdate = CACurrentMediaTime(), timer: Timer?
    override init(frame: CGRect) { super.init(frame: frame); setup() }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }
    private func setup() {
        backgroundColor = UIColor.black.withAlphaComponent(0.4); layer.cornerRadius = 8
        [coordL, timeL, biomeL, fpsL, blockL].forEach { $0.textColor = .white; $0.font = .monospacedSystemFont(ofSize: 12, weight: .medium); addSubview($0) }
        frame = CGRect(x: 16, y: 50, width: 200, height: 120)
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.updateFPS() }
    }
    deinit { timer?.invalidate() }
    override func layoutSubviews() {
        super.layoutSubviews(); var y: CGFloat = 4
        [coordL, timeL, biomeL, fpsL, blockL].forEach { $0.frame = CGRect(x: 8, y: y, width: bounds.width-16, height: 22); y += 22 }
    }
    func update(position: SCNVector3, time: Float, biome: Biome, block: BlockType) {
        coordL.text = String(format: "XYZ: %.1f, %.1f, %.1f", position.x, position.y, position.z)
        timeL.text = String(format: "%@ %02d:%02d", (Int(time*24) >= 6 && Int(time*24) < 20) ? "☀️" : "🌙", Int(time*24), Int((time*24 - Float(Int(time*24)))*60))
        biomeL.text = "🌍 \(biome.name)"; blockL.text = "⛏ \(block.displayName)"; fpsC += 1
    }
    private func updateFPS() { let e = CACurrentMediaTime() - lastUpdate; if e > 0 { fpsL.text = String(format: "FPS: %.0f", Double(fpsC)/e) }; fpsC = 0; lastUpdate = CACurrentMediaTime() }
}

final class GameViewController: UIViewController, SCNPhysicsContactDelegate, UIGestureRecognizerDelegate {
    private var scnView: SCNView!, scene: SCNScene!
    private var world: World!, generator: WorldGenerator!, player: Player!, chunkBuilder: ChunkBuilder!
    private var dayNight: DayNightCycle!, inventory: Inventory!, hud: HUDView!
    private var sun: SCNNode!, ambient: SCNNode!, moon: SCNNode!
    private var loadedChunks: [World.ChunkKey: SCNNode] = [:]
    private var joystick: JoystickView!
    private var timer: Timer?, lastUpdate: TimeInterval = 0, lastChunkUpdate: TimeInterval = 0, lastSave: TimeInterval = 0
    private var seed: Int = 0

    override func viewDidLoad() {
        super.viewDidLoad(); seed = Int.random(in: 0..<1_000_000)
        scene = SCNScene(); scene.background.contents = UIColor(red: 0.55, green: 0.75, blue: 1, alpha: 1)
        scene.fogColor = UIColor(red: 0.7, green: 0.8, blue: 0.95, alpha: 1); scene.fogStartDistance = 35; scene.fogEndDistance = 70
        scnView = SCNView(frame: view.bounds); scnView.autoresizingMask = [.flexibleWidth, .flexibleHeight]; scnView.scene = scene; scnView.autoenablesDefaultLighting = false
        view.addSubview(scnView)
        sun = SCNNode(); sun.light = SCNLight(); sun.light?.type = .directional; sun.light?.castsShadow = true; scene.rootNode.addChildNode(sun)
        ambient = SCNNode(); ambient.light = SCNLight(); ambient.light?.type = .ambient; scene.rootNode.addChildNode(ambient)
        moon = SCNNode(); moon.light = SCNLight(); moon.light?.type = .directional; scene.rootNode.addChildNode(moon)
        dayNight = DayNightCycle(sun: sun, ambient: ambient, moon: moon)
        world = World(); player = Player()
        var savedPos: SCNVector3?
        if let save = SaveManager.load() {
            if let s = save.worldSeed { seed = s }
            savedPos = SCNVector3(save.playerPosition[0], save.playerPosition[1], save.playerPosition[2])
            player.yaw = save.playerYaw; player.pitch = save.playerPitch
            for (i, p) in save.modifiedBlocks.enumerated() { if i < save.blockTypes.count, let t = BlockType(rawValue: save.blockTypes[i]) { world.setBlock(t, at: p) } }
        }
        generator = WorldGenerator(seed: seed); scene.rootNode.addChildNode(player.node)
        chunkBuilder = ChunkBuilder(world: world)
        chunkBuilder.onReady = { [weak self] k, n in
            guard let self = self else { return }; self.loadedChunks[k]?.removeFromParentNode(); self.scene.rootNode.addChildNode(n); self.loadedChunks[k] = n
        }
        player.spawn(at: savedPos ?? SCNVector3(0, Float(generator.surfaceHeight(x: 0, z: 0)+2), 0))
        loadChunks()
        scnView.pointOfView = player.cameraNode; scene.physicsWorld.contactDelegate = self
        joystick = JoystickView(frame: CGRect(x: 30, y: view.bounds.height-180, width: 140, height: 140)); view.addSubview(joystick)
        let jb = makeBtn("⤒", CGPoint(x: view.bounds.width-110, y: view.bounds.height-110), .systemBlue)
        jb.addTarget(self, action: #selector(jump), for: .touchDown); view.addSubview(jb)
        let bb = makeBtn("⛏", CGPoint(x: view.bounds.width-110, y: view.bounds.height-210), .systemRed)
        bb.addTarget(self, action: #selector(breakB), for: .touchDown); view.addSubview(bb)
        let pb = makeBtn("🧱", CGPoint(x: view.bounds.width-200, y: view.bounds.height-110), .systemGreen)
        pb.addTarget(self, action: #selector(placeB), for: .touchDown); view.addSubview(pb)
        hud = HUDView(); view.addSubview(hud)
        inventory = Inventory(blockTypes: [.grass, .dirt, .stone, .wood, .leaves, .sand, .brick, .glass]); view.addSubview(inventory)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(look(_:))); pan.delegate = self; scnView.addGestureRecognizer(pan)
        lastUpdate = CACurrentMediaTime()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0/60.0, repeats: true) { [weak self] _ in self?.update() }
    }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); inventory?.frame.origin = CGPoint(x: view.bounds.width-inventory.bounds.width-20, y: view.bounds.height-inventory.bounds.height-20) }
    override func viewDidDisappear(_ animated: Bool) { super.viewDidDisappear(animated); timer?.invalidate(); saveWorld() }
    private func makeBtn(_ t: String, _ p: CGPoint, _ c: UIColor) -> UIButton {
        let b = UIButton(frame: CGRect(x: p.x, y: p.y, width: 80, height: 80)); b.setTitle(t, for: .normal); b.setTitleColor(.white, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 30); b.backgroundColor = c.withAlphaComponent(0.5); b.layer.cornerRadius = 40; return b
    }
    private func loadChunks() {
        let p = player.position, pc = World.ChunkKey(x: Int(floor(Double(p.x)/16)), z: Int(floor(Double(p.z)/16)))
        for dx in -4...4 { for dz in -4...4 {
            let k = World.ChunkKey(x: pc.x+dx, z: pc.z+dz)
            if loadedChunks[k] == nil {
                if world.blocksInChunk(k).isEmpty { generator.generateChunk(key: k, into: world)
                    let minX = k.x*16, minZ = k.z*16
                    for x in minX..<minX+16 { for z in minZ..<minZ+16 { if generator.shouldGenerateTree(x: x, z: z) { generator.buildTree(x: x, baseY: generator.surfaceHeight(x: x, z: z)+1, z: z, world: world) } } }
                }
                chunkBuilder.request(k)
            }
        }}
        for (k, n) in loadedChunks { if max(abs(k.x-pc.x), abs(k.z-pc.z)) > 5 { n.removeFromParentNode(); loadedChunks.removeValue(forKey: k); chunkBuilder.remove(k) } }
    }
    @objc private func look(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: scnView); g.setTranslation(.zero, in: scnView)
        player.rotate(dY: Float(t.x)*0.005, dP: Float(t.y)*0.005)
    }
    @objc private func jump() { player.jump(); SoundManager.shared.playJump() }
    @objc private func breakB() {
        guard let h = raycast(), h.pos.y > 0 else { return }
        let old = world.getBlock(at: h.pos); world.setBlock(.air, at: h.pos)
        SoundManager.shared.playBreak(old); rebuild(h.pos)
    }
    @objc private func placeB() {
        guard let h = raycast() else { return }
        let p = h.pos.adding(Int(h.normal.x), Int(h.normal.y), Int(h.normal.z))
        world.setBlock(inventory.selectedType, at: p); SoundManager.shared.playPlace(); rebuild(p)
    }
    private func rebuild(_ p: BlockPosition) {
        var list = [p]; for (x,y,z) in [(1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)] { list.append(p.adding(x, y, z)) }
        chunkBuilder.request(list)
    }
    private func raycast() -> (pos: BlockPosition, normal: SCNVector3)? {
        let cp = player.cameraNode.presentation.worldPosition, dir = player.forward
        var p = BlockPosition(x: Int(floor(cp.x+0.5)), y: Int(floor(cp.y+0.5)), z: Int(floor(cp.z+0.5)))
        let sx = dir.x > 0 ? 1 : -1, sy = dir.y > 0 ? 1 : -1, sz = dir.z > 0 ? 1 : -1
        let tdx = abs(dir.x) > 0.0001 ? abs(1/dir.x) : Float.infinity, tdy = abs(dir.y) > 0.0001 ? abs(1/dir.y) : Float.infinity, tdz = abs(dir.z) > 0.0001 ? abs(1/dir.z) : Float.infinity
        var tmx = abs(dir.x) > 0.0001 ? abs((Float(p.x)-cp.x)/dir.x) : Float.infinity
        var tmy = abs(dir.y) > 0.0001 ? abs((Float(p.y)-cp.y)/dir.y) : Float.infinity
        var tmz = abs(dir.z) > 0.0001 ? abs((Float(p.z)-cp.z)/dir.z) : Float.infinity
        var norm = SCNVector3(0, 1, 0)
        for _ in 0..<50 {
            if world.getBlock(at: p).isSolid { return (p, norm) }
            if tmx < tmy && tmx < tmz { p = BlockPosition(x: p.x+sx, y: p.y, z: p.z); tmx += tdx; norm = SCNVector3(Float(-sx), 0, 0) }
            else if tmy < tmz { p = BlockPosition(x: p.x, y: p.y+sy, z: p.z); tmy += tdy; norm = SCNVector3(0, Float(-sy), 0) }
            else { p = BlockPosition(x: p.x, y: p.y, z: p.z+sz); tmz += tdz; norm = SCNVector3(0, 0, Float(-sz)) }
        }
        return nil
    }
    private func update() {
        let now = CACurrentMediaTime(), dt = Float(now - lastUpdate); lastUpdate = now
        player.updateGrounded()
        player.move(dir: SCNVector3(Float(joystick.vector.x), 0, Float(joystick.vector.y)), run: joystick.magnitude > 0.9)
        dayNight.update(dt: dt)
        if now - lastChunkUpdate > 0.5 { loadChunks(); lastChunkUpdate = now }
        hud.update(position: player.position, time: dayNight.time, biome: generator.biomeMapper.biome(at: Int(player.position.x), z: Int(player.position.z)), block: inventory.selectedType)
        if now - lastSave > 30 { saveWorld(); lastSave = now }
    }
    private func saveWorld() { if world != nil && player != nil { SaveManager.save(world: world, player: player, selected: inventory.selectedType, seed: seed) } }
    func physicsWorld(_ w: SCNPhysicsWorld, didBegin c: SCNPhysicsContact) {
        if c.nodeA === player.node || c.nodeB === player.node, abs(c.contactNormal.y) > 0.5 { player.isGrounded = true }
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive t: UITouch) -> Bool {
        guard let v = t.view else { return true }
        return !(v is UIButton || v is JoystickView || v.superview is JoystickView || v === inventory || v.superview === inventory || v === hud || v.superview === hud)
    }
}
