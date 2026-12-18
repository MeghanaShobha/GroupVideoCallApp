import Foundation

enum AppConfig {
    /// Your ngrok https URL, or a LAN address such as "http://192.168.1.10:4000"
    static let serverURL = "https://YOUR-NGROK-URL"
    static let stunServers = ["stun:stun.l.google.com:19302"]
}
