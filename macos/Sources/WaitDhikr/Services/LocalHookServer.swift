import Foundation
import Network

/// Lightweight localhost HTTP server (127.0.0.1:47831) so CLI wrappers,
/// Claude Code hooks, and browser extensions can signal AI/build waiting states.
final class LocalHookServer {
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "dev.waitdhikr.hookserver")
    private let port: UInt16
    var onDebugRequest: (() -> String)?

    init(port: UInt16 = 47831) {
        self.port = port
    }

    func start() {
        guard listener == nil else { return }
        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            let nwPort = NWEndpoint.Port(rawValue: port)!
            let listener = try NWListener(using: params, on: nwPort)

            listener.stateUpdateHandler = { state in
                DispatchQueue.main.async {
                    switch state {
                    case .ready:
                        AppState.shared.hookServerRunning = true
                    case .failed, .cancelled:
                        AppState.shared.hookServerRunning = false
                    default:
                        break
                    }
                }
            }

            listener.newConnectionHandler = { [weak self] connection in
                self?.handle(connection: connection)
            }

            listener.start(queue: queue)
            self.listener = listener
        } catch {
            DispatchQueue.main.async {
                AppState.shared.hookServerRunning = false
            }
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        DispatchQueue.main.async {
            AppState.shared.hookServerRunning = false
        }
    }

    private func handle(connection: NWConnection) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            guard let self = self, let data = data, let requestText = String(data: data, encoding: .utf8) else {
                connection.cancel()
                return
            }

            let responseBody = self.route(requestText: requestText)
            let response = [
                "HTTP/1.1 200 OK",
                "Content-Type: application/json",
                "Access-Control-Allow-Origin: *",
                "Access-Control-Allow-Methods: GET, POST, OPTIONS",
                "Access-Control-Allow-Headers: Content-Type",
                "Content-Length: \(responseBody.utf8.count)",
                "Connection: close",
                "",
                responseBody
            ].joined(separator: "\r\n")

            connection.send(content: response.data(using: .utf8), completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }

    private func route(requestText: String) -> String {
        let firstLine = requestText.components(separatedBy: "\r\n").first ?? ""
        let parts = firstLine.components(separatedBy: " ")
        let method = parts.count > 0 ? parts[0] : "GET"
        let rawPath = parts.count > 1 ? parts[1] : "/"

        if method == "OPTIONS" {
            return "{\"ok\":true}"
        }

        let urlComponents = URLComponents(string: "http://localhost\(rawPath)")
        let path = urlComponents?.path ?? "/"
        let label = urlComponents?.queryItems?.first(where: { $0.name == "label" })?.value

        switch path {
        case "/start":
            AppState.shared.startWaiting(label: label?.isEmpty == false ? label! : "AI is thinking")
            return "{\"status\":\"waiting\",\"label\":\"\(escape(label ?? "AI is thinking"))\"}"
        case "/stop":
            AppState.shared.stopWaiting()
            return "{\"status\":\"idle\"}"
        case "/reset":
            AppState.shared.startEyeBreathReset(duration: 20)
            return "{\"status\":\"eye_reset_started\"}"
        case "/debug":
            return onDebugRequest?() ?? "debug unavailable"
        case "/perf":
            return PerfMetrics.shared.report()
        case "/status":
            let waiting = AppState.shared.isWaiting
            let rem = AppState.shared.remembrancesToday
            let sec = AppState.shared.reclaimedSecondsToday
            return "{\"waiting\":\(waiting),\"remembrancesToday\":\(rem),\"reclaimedSecondsToday\":\(sec)}"
        default:
            return "{\"app\":\"WaitDhikr\",\"endpoints\":[\"/start?label=...\",\"/stop\",\"/reset\",\"/status\"]}"
        }
    }

    private func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "\"", with: "\\\"")
    }
}
