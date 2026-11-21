//
//  NetworkAlertPresentator.swift
//  MOD
//
//  Created by Rajpal singh on 19/11/26.
//

import UIKit

/// Centralized UI presenter for network-related alerts using UIAlertController.
/// Safe to call from any thread. Debounced to avoid repeated alerts during flapping.
final class NetworkAlertPresenter {
    static let shared = NetworkAlertPresenter()

    private var isPresentingAlert = false
    private var lastAlertAt: Date?
    private let debounceInterval: TimeInterval = 1.0

    private init() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleConnectivityChange(_:)),
            name: NetworkMonitor.connectivityDidChangeNotification,
            object: nil
        )
    }

    // MARK: - Public API

    /// Show a "No Internet" alert.
    func showOffline() {
        presentNoInternetAlert()
    }

    // MARK: - Connectivity notifications

    @objc private func handleConnectivityChange(_ note: Notification) {
        guard let connected = note.userInfo?["isConnected"] as? Bool else { return }

        // Debounce to avoid spamming alerts during quick flaps
        if let last = lastAlertAt, Date().timeIntervalSince(last) < debounceInterval {
            return
        }

        if !connected {
            lastAlertAt = Date()
            presentNoInternetAlert()
        }
        // On reconnection we do nothing (no alert)
    }

    // MARK: - Alert presentation

    private func presentNoInternetAlert() {
        DispatchQueue.main.async {
            guard !self.isPresentingAlert else { return }
            guard let topVC = self.topViewController() else { return }

            let alert = UIAlertController(
                title: "No Internet Connection",
                message: "Please check your connection and try again.",
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "OK", style: .default, handler: { _ in
                self.isPresentingAlert = false
            }))

            self.isPresentingAlert = true
            topVC.present(alert, animated: true, completion: nil)
        }
    }

    private func topViewController(base: UIViewController? = nil) -> UIViewController? {
        let baseVC: UIViewController? = {
            if let base = base { return base }
            // Support multi-scene
            let scenes = UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .filter { $0.activationState == .foregroundActive }

            if let windowScene = scenes.first {
                if let keyWindow = windowScene.windows.first(where: { $0.isKeyWindow }) {
                    return keyWindow.rootViewController
                }
                return windowScene.windows.first?.rootViewController
            }
            return UIApplication.shared.windows.first?.rootViewController
        }()

        if let nav = baseVC as? UINavigationController {
            return topViewController(base: nav.visibleViewController)
        }
        if let tab = baseVC as? UITabBarController {
            return topViewController(base: tab.selectedViewController)
        }
        if let presented = baseVC?.presentedViewController {
            return topViewController(base: presented)
        }
        return baseVC
    }
}

