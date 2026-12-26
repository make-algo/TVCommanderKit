//
//  TVKeepAlive.swift
//
//
//  Detects a TV that stopped answering without closing the WebSocket.
//

import Foundation

/// Pings the TV while a session is open and reports it dead when an answer stops arriving.
/// Must be used from the main queue, where the WebSocket events are delivered.
///
/// A TV is only declared dead if it answered an earlier ping in the same session: a firmware
/// that never answers pings keeps working as if there were no keep-alive.
final class TVKeepAlive {
    private let interval: TimeInterval
    private let timeout: TimeInterval
    /// A ping sent for a command is skipped if the TV answered this recently.
    private let freshness: TimeInterval
    private var sendPing: (() -> Void)?
    private var onDead: (() -> Void)?
    private var nextPing: DispatchWorkItem?
    private var deadline: DispatchWorkItem?
    private var lastPongAt: DispatchTime?

    init(interval: TimeInterval = 10, timeout: TimeInterval = 3, freshness: TimeInterval = 2) {
        self.interval = interval
        self.timeout = timeout
        self.freshness = freshness
    }

    func start(sendPing: @escaping () -> Void, onDead: @escaping () -> Void) {
        stop()
        self.sendPing = sendPing
        self.onDead = onDead
        ping()
    }

    func stop() {
        nextPing?.cancel()
        deadline?.cancel()
        nextPing = nil
        deadline = nil
        lastPongAt = nil
        sendPing = nil
        onDead = nil
    }

    /// Checks the connection now instead of waiting for the next interval.
    func checkSoon() {
        guard sendPing != nil, deadline == nil else { return }
        if let lastPongAt, DispatchTime.now() < lastPongAt + freshness { return }
        ping()
    }

    func didReceivePong() {
        guard sendPing != nil else { return }
        lastPongAt = .now()
        deadline?.cancel()
        deadline = nil
    }

    private func ping() {
        guard let sendPing else { return }
        nextPing?.cancel()
        let next = DispatchWorkItem { [weak self] in self?.ping() }
        nextPing = next
        DispatchQueue.main.asyncAfter(deadline: .now() + interval, execute: next)

        if deadline == nil {
            let item = DispatchWorkItem { [weak self] in self?.deadlinePassed() }
            deadline = item
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout, execute: item)
        }
        sendPing()
    }

    private func deadlinePassed() {
        deadline = nil
        guard lastPongAt != nil else { return }
        let onDead = onDead
        stop()
        onDead?()
    }
}
