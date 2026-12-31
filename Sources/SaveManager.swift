import Foundation

enum SaveManager {
    private static let key = "minecraft_save_v2"

    struct ModifiedBlock {
        let pos: BlockPosition
        let type: BlockType
    }

    struct SaveData {
        let modified: [ModifiedBlock]
        let px: Float
        let py: Float
        let pz: Float
        let yaw: Float
        let pitch: Float
        let selected: BlockType
        let seed: Int
    }

    static func save(world: World, player: Player, selected: BlockType, seed: Int) {
        var mods: [[String: Any]] = []
        for pos in world.modifiedBlocks {
            mods.append([
                "x": pos.x,
                "y": pos.y,
                "z": pos.z,
                "t": world.getBlock(at: pos).id
            ])
        }

        let root: [String: Any] = [
            "mods": mods,
            "px": Double(player.x),
            "py": Double(player.y),
            "pz": Double(player.z),
            "yaw": Double(player.yaw),
            "pitch": Double(player.pitch),
            "sel": selected.id,
            "seed": seed
        ]

        if JSONSerialization.isValidJSONObject(root),
           let data = try? JSONSerialization.data(withJSONObject: root),
           let json = String(data: data, encoding: .utf8) {
            UserDefaults.standard.set(json, forKey: key)
        }
    }

    static func load() -> SaveData? {
        guard let string = UserDefaults.standard.string(forKey: key),
              let data = string.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let root = object as? [String: Any] else {
            return nil
        }

        let modsJSON = root["mods"] as? [[String: Any]] ?? []
        var mods: [ModifiedBlock] = []
        for item in modsJSON {
            guard let x = (item["x"] as? NSNumber)?.intValue,
                  let y = (item["y"] as? NSNumber)?.intValue,
                  let z = (item["z"] as? NSNumber)?.intValue else {
                continue
            }
            let typeId = (item["t"] as? NSNumber)?.intValue ?? 0
            mods.append(ModifiedBlock(
                pos: BlockPosition(x: x, y: y, z: z),
                type: BlockType.fromId(typeId)
            ))
        }

        let px = (root["px"] as? NSNumber)?.floatValue ?? 0
        let py = (root["py"] as? NSNumber)?.floatValue ?? 0
        let pz = (root["pz"] as? NSNumber)?.floatValue ?? 0
        let yaw = (root["yaw"] as? NSNumber)?.floatValue ?? 0
        let pitch = (root["pitch"] as? NSNumber)?.floatValue ?? 0
        let selected = BlockType.fromId((root["sel"] as? NSNumber)?.intValue ?? 0)
        let seed = (root["seed"] as? NSNumber)?.intValue ?? 0

        return SaveData(
            modified: mods,
            px: px,
            py: py,
            pz: pz,
            yaw: yaw,
            pitch: pitch,
            selected: selected,
            seed: seed
        )
    }

    static func reset() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
