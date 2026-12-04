import Foundation
import StoreKit

/// Where the running binary came from. TestFlight and the App Store receive the same binary,
/// so features meant only for testers are gated at runtime instead of with a compiler flag.
enum DistributionChannel: Equatable {
    case xcode
    case testFlight
    case appStore
    case unknown

    /// Beta features (e.g. direct submission to the eBeihilfe server) are only offered outside the App Store.
    var allowsBetaFeatures: Bool {
        switch self {
        case .xcode, .testFlight: true
        case .appStore, .unknown: false
        }
    }

    var displayName: String {
        switch self {
        case .xcode: "Xcode"
        case .testFlight: "TestFlight"
        case .appStore: "App Store"
        case .unknown: "Unbekannt"
        }
    }

    /// Determines the channel from the app transaction; TestFlight builds are signed in the sandbox
    /// environment. This only decides whether a menu is shown, not a security boundary, so an
    /// unverified transaction is accepted. If StoreKit cannot provide one (offline, not signed in),
    /// the receipt name tells TestFlight (`sandboxReceipt`) apart from the App Store.
    static func current() async -> DistributionChannel {
        #if DEBUG
        return .xcode
        #else
        if let result = try? await AppTransaction.shared {
            switch result.unsafePayloadValue.environment {
            case .xcode: return .xcode
            case .sandbox: return .testFlight
            case .production: return .appStore
            default: break
            }
        }

        switch Bundle.main.appStoreReceiptURL?.lastPathComponent {
        case "sandboxReceipt": return .testFlight
        case "receipt": return .appStore
        default: return .unknown
        }
        #endif
    }
}
