import Foundation

enum CallStatusModel: Equatable {
    case idle
    case connecting
    case connected
    case ended(String)
    case failed(String)
}
