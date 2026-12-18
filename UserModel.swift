import Foundation

struct UserModel {
    let id: String
    var name: String

    /// Stable per-install id used as `userId` on the server.
    static var deviceId: String {
        let key = "group_call_device_id"
        if let id = UserDefaults.standard.string(forKey: key) { return id }
        let id = UUID().uuidString
        UserDefaults.standard.set(id, forKey: key)
        return id
    }
}
