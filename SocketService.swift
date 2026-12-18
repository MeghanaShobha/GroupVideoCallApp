import Foundation
import SocketIO

enum SocketError: LocalizedError {
    case timeout
    case server(String)

    var errorDescription: String? {
        switch self {
        case .timeout: return "Could not reach the server."
        case .server(let code): return code == "ROOM_FULL" ? "This room is full." : "Server error: \(code)"
        }
    }
}

/// Thin wrapper around the group call server's events. Callbacks arrive on the main queue.
final class SocketService {
    private let manager: SocketManager
    private let socket: SocketIOClient

    var onParticipantJoined: ((ParticipantModel) -> Void)?
    var onParticipantLeft: ((_ userId: String, _ hostId: String?) -> Void)?
    var onMute: ((_ userId: String, _ muted: Bool) -> Void)?
    var onVideo: ((_ userId: String, _ videoOn: Bool) -> Void)?
    var onSignal: ((_ from: String, _ data: [String: Any]) -> Void)?
    var onRoomEnded: (() -> Void)?
    var onDisconnected: (() -> Void)?

    init(urlString: String) {
        let url = URL(string: urlString) ?? URL(string: "http://localhost:4000")!
        manager = SocketManager(socketURL: url,
                                config: [.log(false), .compress, .forceWebsockets(true), .reconnects(false)])
        socket = manager.defaultSocket
        registerHandlers()
    }

    // MARK: Connection

    func connect(completion: @escaping (Bool) -> Void) {
        if socket.status == .connected { completion(true); return }
        var finished = false
        let finish: (Bool) -> Void = { ok in
            guard !finished else { return }
            finished = true
            completion(ok)
        }
        socket.once(clientEvent: .connect) { _, _ in finish(true) }
        socket.connect(timeoutAfter: 10) { finish(false) }
    }

    func disconnect() { socket.disconnect() }

    // MARK: Emit

    func joinRoom(roomId: String, userId: String, name: String, muted: Bool, videoOn: Bool,
                  completion: @escaping (Result<(hostId: String, participants: [ParticipantModel]), Error>) -> Void) {
        let payload: [String: Any] = ["roomId": roomId, "userId": userId, "name": name,
                                      "muted": muted, "videoOn": videoOn]
        socket.emitWithAck("join:room", payload).timingOut(after: 8) { data in
            guard let res = data.first as? [String: Any] else {
                return completion(.failure(SocketError.timeout))
            }
            if res["ok"] as? Bool == true {
                let hostId = res["hostId"] as? String ?? ""
                let list = (res["participants"] as? [[String: Any]] ?? []).compactMap(ParticipantModel.init(dict:))
                completion(.success((hostId, list)))
            } else {
                completion(.failure(SocketError.server(res["error"] as? String ?? "UNKNOWN")))
            }
        }
    }

    func leaveRoom() { socket.emit("leave:room") }
    func endRoom() { socket.emit("room:end") }
    func sendMute(_ muted: Bool) { socket.emit("participant:mute", ["muted": muted]) }
    func sendVideo(_ videoOn: Bool) { socket.emit("participant:video", ["videoOn": videoOn]) }
    func sendSignal(to: String, data: [String: Any]) { socket.emit("signal", ["to": to, "data": data]) }

    // MARK: Receive

    private func registerHandlers() {
        socket.on(clientEvent: .disconnect) { [weak self] _, _ in self?.onDisconnected?() }

        socket.on("participant:joined") { [weak self] data, _ in
            if let d = data.first as? [String: Any], let p = ParticipantModel(dict: d) {
                self?.onParticipantJoined?(p)
            }
        }
        socket.on("participant:left") { [weak self] data, _ in
            guard let d = data.first as? [String: Any], let id = d["userId"] as? String else { return }
            self?.onParticipantLeft?(id, d["hostId"] as? String)
        }
        socket.on("participant:mute") { [weak self] data, _ in
            guard let d = data.first as? [String: Any],
                  let id = d["userId"] as? String, let muted = d["muted"] as? Bool else { return }
            self?.onMute?(id, muted)
        }
        socket.on("participant:video") { [weak self] data, _ in
            guard let d = data.first as? [String: Any],
                  let id = d["userId"] as? String, let on = d["videoOn"] as? Bool else { return }
            self?.onVideo?(id, on)
        }
        socket.on("signal") { [weak self] data, _ in
            guard let d = data.first as? [String: Any],
                  let from = d["from"] as? String, let payload = d["data"] as? [String: Any] else { return }
            self?.onSignal?(from, payload)
        }
        socket.on("room:ended") { [weak self] _, _ in self?.onRoomEnded?() }
    }
}
