//
//  NetworkMonitor.swift
//  MOD
//
//  Created by Rajpal singh on 19/11/26.
//

import Foundation
import Network
import Combine

final class NetworkMonitor {
    static let shared = NetworkMonitor()

    // NotificationCenter name to broadcast connectivity changes
    static let connectivityDidChangeNotification = Notification.Name("NetworkMonitor.connectivityDidChange")

    // Combine publisher for connectivity changes
    var connectivityPublisher: AnyPublisher<Bool, Never> {
        subject.eraseToAnyPublisher()
    }

    // Public, thread-safe connectivity state
    private(set) var isConnected: Bool {
        get { stateQueue.sync { _isConnected } }
        set {
            stateQueue.sync {
                guard _isConnected != newValue else { return }
                _isConnected = newValue
                NotificationCenter.default.post(
                    name: NetworkMonitor.connectivityDidChangeNotification,
                    object: self,
                    userInfo: ["isConnected": newValue]
                )
                subject.send(newValue)
            }
        }
    }

    // MARK: - Private
    private let monitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "NetworkMonitor.monitorQueue")
    private let stateQueue = DispatchQueue(label: "NetworkMonitor.stateQueue")
    private var _isConnected: Bool = true
    private let subject = CurrentValueSubject<Bool, Never>(true)

    private init() {}

    func startMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            self?.isConnected = (path.status == .satisfied)
        }
        monitor.start(queue: monitorQueue)
    }

    func stopMonitoring() {
        monitor.cancel()
    }
}
