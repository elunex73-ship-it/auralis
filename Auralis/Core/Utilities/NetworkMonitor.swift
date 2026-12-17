import Combine
import Foundation
import Network

/// Publishes a simple online/offline flag. Auralis uses it only to show an
/// offline state quickly and to try the disk cache first; no data leaves the
/// device because of this monitor.
@MainActor
final class NetworkMonitor: ObservableObject {
    static let shared = NetworkMonitor()

    @Published private(set) var isConnected = true

    private let monitor: NWPathMonitor?

    init(start: Bool = true) {
        guard start else {
            self.monitor = nil
            return
        }
        let pathMonitor = NWPathMonitor()
        self.monitor = pathMonitor
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            Task { @MainActor [weak self] in
                guard let self, self.isConnected != connected else { return }
                self.isConnected = connected
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "app.auralis.network-monitor"))
    }
}
