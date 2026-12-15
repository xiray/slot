import Foundation
import ServiceManagement

/// Thin wrapper around `SMAppService.mainApp`, available on macOS 13+.
enum LaunchAtLogin {
    static var status: SMAppService.Status {
        SMAppService.mainApp.status
    }

    /// Enabled, or registered but still waiting for the user's approval in
    /// System Settings → General → Login Items.
    static var isActive: Bool {
        status == .enabled || status == .requiresApproval
    }

    static var needsApproval: Bool {
        status == .requiresApproval
    }

    static func setEnabled(_ enabled: Bool) throws {
        let service = SMAppService.mainApp
        if enabled {
            switch service.status {
            case .enabled, .requiresApproval:
                return
            default:
                try service.register()
            }
        } else {
            switch service.status {
            case .notRegistered:
                return
            default:
                try service.unregister()
            }
        }
    }
}
