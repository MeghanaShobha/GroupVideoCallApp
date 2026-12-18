import Foundation

struct ParticipantModel: Identifiable, Equatable {
    let id: String
    var name: String
    var isMuted: Bool
    var isVideoOn: Bool

    init?(dict: [String: Any]) {
        guard let id = dict["userId"] as? String else { return nil }
        self.id = id
        self.name = dict["name"] as? String ?? "Guest"
        self.isMuted = dict["muted"] as? Bool ?? false
        self.isVideoOn = dict["videoOn"] as? Bool ?? true
    }
}
