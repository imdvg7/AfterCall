import CallKit
import Foundation
import UserNotifications

/// Strictly App-Store compliant iOS 16+ offline call-end observer.
///
/// Respects Apple's iOS sandbox:
/// - Does NOT use private APIs to read caller phone numbers in background.
/// - Does NOT attempt silent background SMS sending.
/// - Fires a local interactive notification when a call disconnects so the user
///   can open their pre-loaded contact card / SMS / WhatsApp shortcut in one tap.
@available(iOS 16.0, *)
final class CallObserverBridge: NSObject, CXCallObserverDelegate {
    private let callObserver = CXCallObserver()
    private var activeCallIds: Set<UUID> = []

    override init() {
        super.init()
        callObserver.setDelegate(self, queue: .main)
    }

    func requestNotificationPermission(completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                DispatchQueue.main.async {
                    completion(granted)
                }
            }
    }

    func callObserver(_ callObserver: CXCallObserver, callChanged call: CXCall) {
        if call.hasEnded {
            if activeCallIds.remove(call.uuid) != nil {
                postFollowUpShortcutNotification()
            }
        } else {
            activeCallIds.insert(call.uuid)
        }
    }

    private func postFollowUpShortcutNotification() {
        let content = UNMutableNotificationContent()
        content.title = "Call Ended — Ready to Follow Up"
        content.body = "Tap to open your active contact card in Messages or WhatsApp."
        content.sound = .default
        content.categoryIdentifier = "AFTERCALL_QUICK_SEND"

        let request = UNNotificationRequest(
            identifier: "aftercall_followup_\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}
