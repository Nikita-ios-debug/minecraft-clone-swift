import UIKit
import SceneKit
import AVFoundation
import QuartzCore

private struct RayHit {
    let pos: BlockPosition
    let normal: SCNVector3
}

final class GameViewController: UIViewController {
    var onExit: (() -> Void)?

    private var scnView: SCNView!
    private var scene: SCNScene!
    private var world: World!
    private var generator: WorldGenerator!
    private var player: Player!
    private var dayNight: DayNightCycle!
    private var chunkBuilder: ChunkBuilder!

    private var sunNode: SCNNode!
    private var moonNode: SCNNode!
    private var ambientNode: SCNNode!

    private var joystickLeft: JoystickView!
    private var joystickRight: JoystickView!
    private var inventory: InventoryView!
    private var hud: HudView!
    private var jumpButton: UIButton!
    private var breakButton: UIButton!
    private var placeButton: UIButton!
    private var runButton: UIButton!
    private var homeButton: UIButton!
    private var backButton: UIButton!
    private var crosshairLabel: UILabel!

    private var loadedChunks: [ChunkKey: SCNNode] = [:]
    private var timer: Timer?
    private var lastTime: TimeInterval = 0
    private var lastChunkUpdate: TimeInterval = 0
    private var lastSave: TimeInterval = 0
    private var lastFpsTime: TimeInterval = 0
    private var fpsCounter = 0
    private var currentFps = 60

    private var blockCounts = [Int](repeating: 0, count: BlockType.allCases.count)
    private var runMode = false
    private var seed = 0
    private var renderDistance = 4
    private var qualityLevel = 1

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        let storedQuality = (UserDefaults.standard.object(forKey: "quality") as? NSNumber)?.intValue ?? 1
        qualityLevel = max(0, min(2, storedQuality))
        let totalMemMB = Int(ProcessInfo.processInfo.physicalMemory / (1024 * 1024))
        if totalMemMB < 2048 {
            qualityLevel = 0
        } else if totalMemMB < 4096 && qualityLevel > 1 {
            qualityLevel = 1
        }

        world = World()
        player = Player()
        inventory = InventoryView(frame: .zero)

        seed = Int.random(in: 0...999999)
        var savedPos: SCNVector3?
        if let save = SaveManager.load() {
            seed = save.seed
            savedPos = SCNVector3(x: save.px, y: save.py, z: save.pz)
            player.yaw = save.yaw
            player.pitch = save.pitch
            if let index = inventory.blockTypes.firstIndex(of: save.selected) {
                inventory.selectedIndex = index
            }
            for item in save.modified {
                world.setBlock(item.type, at: item.pos, markModified: true)
            }
        }

        generator = WorldGenerator(seed: seed)
        dayNight = DayNightCycle()
        initializeBlockCounts()

        setupScene()
        setupLights()
        applyQuality()
        player.syncNode()
        scene.rootNode.addChildNode(player.node)
        scnView.pointOfView = player.cameraNode

        chunkBuilder = ChunkBuilder(world: world)
        chunkBuilder.onReady = { [weak self] key, node in
            self?.chunkReady(key: key, node: node)
        }

        if let pos = savedPos {
            player.spawn(px: pos.x, py: pos.y, pz: pos.z)
        } else {
            player.spawn(px: 0, py: Float(generator.surfaceHeight(x: 0, z: 0) + 2), pz: 0)
        }

        setupUI()
        layoutUI()
        loadChunksAroundPlayer()

        lastTime = CACurrentMediaTime()
        lastFpsTime = lastTime
        lastChunkUpdate = 0
        lastSave = 0
        startTimer()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
    }

    deinit {
        timer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    override var prefersStatusBarHidden: Bool {
        return true
    }

    override var prefersHomeIndicatorAutoHidden: Bool {
        return true
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutUI()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        timer?.invalidate()
        timer = nil
        saveWorld()
    }

    @objc private func appDidEnterBackground() {
        saveWorld()
    }

    private func initializeBlockCounts() {
        blockCounts[BlockType.grass.id] = 64
        blockCounts[BlockType.dirt.id] = 32
        blockCounts[BlockType.stone.id] = 32
        blockCounts[BlockType.wood.id] = 16
        blockCounts[BlockType.glass.id] = 8
    }

    private func setupScene() {
        scene = SCNScene()
        scene.background.contents = UIColor(red: 0.55, green: 0.75, blue: 1.0, alpha: 1)
        scene.fogColor = UIColor(red: 0.7, green: 0.8, blue: 0.95, alpha: 1)
        scene.fogStartDistance = 35
        scene.fogEndDistance = 70

        scnView = SCNView(frame: view.bounds)
        scnView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scnView.scene = scene
        scnView.autoenablesDefaultLighting = false
        scnView.isPlaying = true
        scnView.rendersContinuously = true
        view.addSubview(scnView)
    }

    private func setupLights() {
        sunNode = SCNNode()
        let sunLight = SCNLight()
        sunLight.type = .directional
        sunLight.intensity = 1000
        sunLight.castsShadow = true
        sunLight.shadowColor = UIColor(white: 0, alpha: 0.45)
        sunLight.shadowRadius = 3
        sunLight.shadowMode = .deferred
        sunLight.shadowMapSize = CGSize(width: 1024, height: 1024)
        sunNode.light = sunLight
        scene.rootNode.addChildNode(sunNode)

        ambientNode = SCNNode()
        let ambientLight = SCNLight()
        ambientLight.type = .ambient
        ambientLight.intensity = 300
        ambientNode.light = ambientLight
        scene.rootNode.addChildNode(ambientNode)

        moonNode = SCNNode()
        let moonLight = SCNLight()
        moonLight.type = .directional
        moonLight.intensity = 200
        moonLight.color = UIColor(red: 0.7, green: 0.8, blue: 1.0, alpha: 1)
        moonNode.light = moonLight
        scene.rootNode.addChildNode(moonNode)
    }

    private func applyQuality() {
        switch qualityLevel {
        case 0:
            renderDistance = 3
        case 1:
            renderDistance = 4
        default:
            renderDistance = 6
        }

        guard scnView != nil else { return }
        scnView.antialiasingMode = qualityLevel == 0 ? .none : .multisampling2X
        sunNode?.light?.castsShadow = qualityLevel > 0
        let shadowSize: CGFloat = qualityLevel == 2 ? 2048 : 1024
        sunNode?.light?.shadowMapSize = CGSize(width: shadowSize, height: shadowSize)
    }

    private func setupUI() {
        joystickLeft = JoystickView()
        view.addSubview(joystickLeft)

        view.addSubview(inventory)

        joystickRight = JoystickView()
        view.addSubview(joystickRight)

        hud = HudView()
        view.addSubview(hud)

        jumpButton = makeButton("⤒", color: .systemBlue) { [weak self] in
            guard let self = self else { return }
            self.player.jump()
            SoundManager.shared.playJump()
        }
        view.addSubview(jumpButton)

        breakButton = makeButton("⛏", color: .systemRed) { [weak self] in
            self?.breakBlock()
        }
        view.addSubview(breakButton)

        placeButton = makeButton("🧱", color: .systemGreen) { [weak self] in
            self?.placeBlock()
        }
        view.addSubview(placeButton)

        runButton = makeButton("🏃", color: .systemOrange) { [weak self] in
            self?.runMode.toggle()
        }
        view.addSubview(runButton)

        homeButton = makeButton("🏠", color: .systemPurple) { [weak self] in
            self?.teleportToSpawn()
        }
        view.addSubview(homeButton)

        crosshairLabel = UILabel()
        crosshairLabel.text = "+"
        crosshairLabel.font = .systemFont(ofSize: 30, weight: .regular)
        crosshairLabel.textColor = .white
        crosshairLabel.textAlignment = .center
        crosshairLabel.isUserInteractionEnabled = false
        crosshairLabel.backgroundColor = .clear
        view.addSubview(crosshairLabel)

        backButton = makeButton("←", color: .darkGray) { [weak self] in
            self?.exitToMenu()
        }
        view.addSubview(backButton)
    }

    private func makeButton(_ title: String, color: UIColor, action: @escaping () -> Void) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 26, weight: .semibold)
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.5
        button.backgroundColor = color.withAlphaComponent(0.6)
        button.layer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
        button.layer.borderWidth = 1.5
        button.clipsToBounds = true
        button.addAction(UIAction { _ in action() }, for: .touchDown)
        return button
    }

    private func layoutUI() {
        guard inventory != nil, joystickLeft != nil, joystickRight != nil, hud != nil, backButton != nil else {
            return
        }

        let w = view.bounds.width
        let h = view.bounds.height
        let safeTop = view.safeAreaInsets.top
        let shortSide = min(w, h)

        let jsSize = min(max(shortSide * 0.40, 90), 170)
        let buttonSize = min(max(shortSide * 0.13, 48), 64)
        let side: CGFloat = 12
        let rightControlBottom: CGFloat = 95
        let leftBottom: CGFloat = 100

        backButton.frame = CGRect(x: 12, y: safeTop + 6, width: 44, height: 44)
        hud.frame = CGRect(x: 12, y: safeTop + 56, width: min(280, w - 24), height: 104)

        let invSize = inventory.bounds.size
        inventory.frame = CGRect(
            x: w - 8 - invSize.width,
            y: h - 8 - invSize.height,
            width: invSize.width,
            height: invSize.height
        )

        joystickLeft.frame = CGRect(x: 14, y: h - leftBottom - jsSize, width: jsSize, height: jsSize)
        joystickRight.frame = CGRect(
            x: w - 14 - jsSize,
            y: h - rightControlBottom - jsSize,
            width: jsSize,
            height: jsSize
        )

        let jumpY = h - (rightControlBottom + jsSize * 0.9) - buttonSize
        let breakY = h - (rightControlBottom + jsSize * 1.4) - buttonSize
        let placeX = w - (side + jsSize * 0.9 + buttonSize)

        jumpButton.frame = CGRect(x: w - side - buttonSize, y: jumpY, width: buttonSize, height: buttonSize)
        breakButton.frame = CGRect(x: w - side - buttonSize, y: breakY, width: buttonSize, height: buttonSize)
        placeButton.frame = CGRect(x: placeX, y: jumpY, width: buttonSize, height: buttonSize)

        let topY = safeTop + 30
        runButton.frame = CGRect(x: w - side - buttonSize, y: topY, width: buttonSize, height: buttonSize)
        homeButton.frame = CGRect(
            x: w - side - buttonSize,
            y: topY + buttonSize + 10,
            width: buttonSize,
            height: buttonSize
        )

        jumpButton.layer.cornerRadius = buttonSize / 2
        breakButton.layer.cornerRadius = buttonSize / 2
        placeButton.layer.cornerRadius = buttonSize / 2
        runButton.layer.cornerRadius = buttonSize / 2
        homeButton.layer.cornerRadius = buttonSize / 2
        backButton.layer.cornerRadius = 22

        crosshairLabel.frame = view.bounds
        view.bringSubviewToFront(backButton)
    }

    private func startTimer() {
        let newTimer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = Float(min(max(now - lastTime, 0.001), 0.1))
        lastTime = now

        update(dt: dt, now: now)
        updateLighting()

        fpsCounter += 1
        if now - lastFpsTime > 0.5 {
            let elapsed = now - lastFpsTime
            if elapsed > 0 {
                currentFps = Int(Double(fpsCounter) * 1000.0 / elapsed)
            }
            fpsCounter = 0
            lastFpsTime = now

            let biome = generator.biomeMapper.biome(at: Int(player.x), z: Int(player.z))
            hud.update(
                px: player.x, py: player.y, pz: player.z,
                time: dayNight.timeOfDay,
                biome: biome,
                block: inventory.selectedType,
                fps: currentFps,
                blockCount: blockCounts[inventory.selectedType.id]
            )
        }

        scnView.setNeedsDisplay()
    }

    private func update(dt: Float, now: TimeInterval) {
        let jx = Float(joystickLeft.vector.dx)
        let jz = Float(joystickLeft.vector.dy)
        player.inWater = isInWater(px: player.x, py: player.y, pz: player.z)
        player.move(dirX: jx, dirZ: jz, run: runMode || joystickLeft.magnitude > 0.9)

        if joystickRight.magnitude > 0.05 {
            let sens: Float = 0.03
            player.rotate(
                dYaw: Float(joystickRight.vector.dx) * sens,
                dPitch: Float(joystickRight.vector.dy) * sens
            )
        }

        applyPhysics(dt: dt)
        dayNight.update(dt: dt)

        if now - lastChunkUpdate > 0.5 {
            loadChunksAroundPlayer()
            lastChunkUpdate = now
        }

        chunkBuilder.processOne()

        if now - lastSave > 30 {
            saveWorld()
            lastSave = now
        }
    }

    private func updateLighting() {
        let direction = dayNight.sunDirection()
        let sunColor = dayNight.sunColor()
        let dayFactor = CGFloat(dayNight.dayFactor())

        let dir = SCNVector3(x: direction[0], y: direction[1], z: direction[2])
        sunNode.position = SCNVector3(x: dir.x * 100, y: dir.y * 100, z: dir.z * 100)
        sunNode.look(at: SCNVector3Zero)
        sunNode.light?.color = UIColor(
            red: CGFloat(sunColor[0]),
            green: CGFloat(sunColor[1]),
            blue: CGFloat(sunColor[2]),
            alpha: 1
        )
        sunNode.light?.intensity = 900 * dayFactor

        let moonDir = SCNVector3(x: -dir.x, y: 0.8, z: -dir.z)
        moonNode.position = SCNVector3(x: moonDir.x * 100, y: moonDir.y * 100, z: moonDir.z * 100)
        moonNode.look(at: SCNVector3Zero)
        moonNode.light?.intensity = 150 * (1 - dayFactor)
        ambientNode.light?.intensity = 250 + 450 * dayFactor

        if player.inWater {
            let waterColor = UIColor(red: 0.1, green: 0.3, blue: 0.6, alpha: 1)
            scene.fogColor = waterColor
            scene.fogStartDistance = 2
            scene.fogEndDistance = 12
            scene.background.contents = waterColor
        } else {
            scene.fogColor = UIColor(red: 0.7, green: 0.8, blue: 0.95, alpha: 1)
            scene.fogStartDistance = 35
            scene.fogEndDistance = 70
            scene.background.contents = UIColor(red: 0.55, green: 0.75, blue: 1.0, alpha: 1)
        }
    }

    private func isInWater(px: Float, py: Float, pz: Float) -> Bool {
        let pos = BlockPosition(x: Int(px), y: Int(py + 0.5), z: Int(pz))
        return world.getBlock(at: pos) == .water
    }

    private func applyPhysics(dt: Float) {
        player.gravityStep(dt: dt)

        let newX = player.x + player.vx * dt
        if !isColliding(px: newX, py: player.y, pz: player.z) {
            player.x = newX
        } else {
            player.vx = 0
        }

        let newZ = player.z + player.vz * dt
        if !isColliding(px: player.x, py: player.y, pz: newZ) {
            player.z = newZ
        } else {
            player.vz = 0
        }

        let newY = player.y + player.vy * dt
        if !isColliding(px: player.x, py: newY, pz: player.z) {
            player.y = newY
            player.isGrounded = false
        } else {
            if player.vy < 0 {
                player.isGrounded = true
            }
            player.vy = 0
        }

        player.syncNode()
    }

    private func isColliding(px: Float, py: Float, pz: Float) -> Bool {
        let r: Float = 0.3
        let minX = Int(px - r)
        let maxX = Int(px + r)
        let minY = Int(py)
        let maxY = Int(py + 1.7)
        let minZ = Int(pz - r)
        let maxZ = Int(pz + r)

        for x in minX...maxX {
            for y in minY...maxY {
                for z in minZ...maxZ {
                    if world.getBlock(at: BlockPosition(x: x, y: y, z: z)).isSolid {
                        return true
                    }
                }
            }
        }
        return false
    }

    private func playerChunk() -> ChunkKey {
        return world.chunkKey(for: BlockPosition(x: Int(player.x), y: 0, z: Int(player.z)))
    }

    private func chunkReady(key: ChunkKey, node: SCNNode) {
        let pc = playerChunk()
        if max(abs(key.x - pc.x), abs(key.z - pc.z)) <= renderDistance + 1 {
            loadedChunks[key]?.removeFromParentNode()
            scene.rootNode.addChildNode(node)
            loadedChunks[key] = node
        }
    }

    private func loadChunksAroundPlayer() {
        let pc = playerChunk()
        for dx in -renderDistance...renderDistance {
            for dz in -renderDistance...renderDistance {
                let key = ChunkKey(x: pc.x + dx, z: pc.z + dz)
                if loadedChunks[key] == nil && !chunkBuilder.isPending(key) {
                    if world.blocksInChunk(key).isEmpty {
                        generator.generateChunk(key: key, into: world)
                    }
                    chunkBuilder.request(key)
                }
            }
        }

        let toRemove = loadedChunks.keys.filter {
            max(abs($0.x - pc.x), abs($0.z - pc.z)) > renderDistance + 1
        }
        for key in toRemove {
            loadedChunks.removeValue(forKey: key)?.removeFromParentNode()
        }
    }

    private func breakBlock() {
        guard let hit = raycast(), hit.pos.y > 0 else { return }
        let old = world.getBlock(at: hit.pos)
        world.setBlock(.air, at: hit.pos)
        blockCounts[old.id] += 1
        SoundManager.shared.playBreak(old)
        rebuildAround(hit.pos)
    }

    private func placeBlock() {
        guard let hit = raycast() else { return }
        let selected = inventory.selectedType
        guard blockCounts[selected.id] > 0 else { return }
        let place = hit.pos.adding(Int(hit.normal.x), Int(hit.normal.y), Int(hit.normal.z))
        world.setBlock(selected, at: place)
        blockCounts[selected.id] -= 1
        SoundManager.shared.playPlace()
        rebuildAround(place)
    }

    private func rebuildAround(_ pos: BlockPosition) {
        let positions = [
            pos,
            pos.adding(1, 0, 0), pos.adding(-1, 0, 0),
            pos.adding(0, 1, 0), pos.adding(0, -1, 0),
            pos.adding(0, 0, 1), pos.adding(0, 0, -1)
        ]
        for p in positions {
            let key = world.chunkKey(for: p)
            if loadedChunks[key] != nil || chunkBuilder.isPending(key) {
                chunkBuilder.request(key)
            }
        }
    }

    private func teleportToSpawn() {
        player.spawn(px: 0, py: Float(generator.surfaceHeight(x: 0, z: 0) + 2), pz: 0)
    }

    private func raycast() -> RayHit? {
        let cp = player.eyePos()
        let dir = player.forwardVector()
        var p = BlockPosition(
            x: Int(floor(Double(cp.x + 0.5))),
            y: Int(floor(Double(cp.y + 0.5))),
            z: Int(floor(Double(cp.z + 0.5)))
        )
        let sx = dir.x > 0 ? 1 : -1
        let sy = dir.y > 0 ? 1 : -1
        let sz = dir.z > 0 ? 1 : -1
        let tdx: Float = abs(dir.x) > 0.0001 ? abs(1 / dir.x) : Float.infinity
        let tdy: Float = abs(dir.y) > 0.0001 ? abs(1 / dir.y) : Float.infinity
        let tdz: Float = abs(dir.z) > 0.0001 ? abs(1 / dir.z) : Float.infinity
        var tmx: Float = abs(dir.x) > 0.0001 ? abs((Float(p.x) - cp.x) / dir.x) : Float.infinity
        var tmy: Float = abs(dir.y) > 0.0001 ? abs((Float(p.y) - cp.y) / dir.y) : Float.infinity
        var tmz: Float = abs(dir.z) > 0.0001 ? abs((Float(p.z) - cp.z) / dir.z) : Float.infinity
        var normal = SCNVector3(x: 0, y: 1, z: 0)

        for _ in 0..<50 {
            if world.getBlock(at: p).isSolid {
                return RayHit(pos: p, normal: normal)
            }
            if tmx < tmy && tmx < tmz {
                p = p.adding(sx, 0, 0)
                tmx += tdx
                normal = SCNVector3(x: Float(-sx), y: 0, z: 0)
            } else if tmy < tmz {
                p = p.adding(0, sy, 0)
                tmy += tdy
                normal = SCNVector3(x: 0, y: Float(-sy), z: 0)
            } else {
                p = p.adding(0, 0, sz)
                tmz += tdz
                normal = SCNVector3(x: 0, y: 0, z: Float(-sz))
            }
        }
        return nil
    }

    private func saveWorld() {
        guard world != nil, player != nil, inventory != nil else { return }
        SaveManager.save(world: world, player: player, selected: inventory.selectedType, seed: seed)
    }

    private func exitToMenu() {
        saveWorld()
        timer?.invalidate()
        timer = nil
        onExit?()
    }
}
