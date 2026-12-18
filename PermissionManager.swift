import AVFoundation

enum PermissionManager {
    static func requestCameraAndMic(_ completion: @escaping (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .video) { video in
            AVCaptureDevice.requestAccess(for: .audio) { audio in
                DispatchQueue.main.async { completion(video && audio) }
            }
        }
    }
}
