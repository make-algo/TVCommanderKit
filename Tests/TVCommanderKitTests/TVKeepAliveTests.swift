import XCTest
@testable import TVCommanderKit

final class TVKeepAliveTests: XCTestCase {
    private func makeKeepAlive(freshness: TimeInterval = 0) -> TVKeepAlive {
        TVKeepAlive(interval: 0.1, timeout: 0.3, freshness: freshness)
    }

    func testReportsDeadWhenAnswersStop() {
        let keepAlive = makeKeepAlive()
        let dead = expectation(description: "dead")
        var pings = 0
        keepAlive.start(sendPing: {
            pings += 1
            if pings <= 2 { DispatchQueue.main.async { keepAlive.didReceivePong() } }
        }, onDead: { dead.fulfill() })
        wait(for: [dead], timeout: 3)
        XCTAssertGreaterThan(pings, 2)
    }

    func testStaysAliveWhileAnswered() {
        let keepAlive = makeKeepAlive()
        let dead = expectation(description: "dead")
        dead.isInverted = true
        keepAlive.start(sendPing: { DispatchQueue.main.async { keepAlive.didReceivePong() } }, onDead: { dead.fulfill() })
        wait(for: [dead], timeout: 1)
        keepAlive.stop()
    }

    func testTVThatNeverAnswersPingsIsNotDeclaredDead() {
        let keepAlive = makeKeepAlive()
        let dead = expectation(description: "dead")
        dead.isInverted = true
        keepAlive.start(sendPing: {}, onDead: { dead.fulfill() })
        wait(for: [dead], timeout: 1)
        keepAlive.stop()
    }

    func testStopPreventsReport() {
        let keepAlive = makeKeepAlive()
        let dead = expectation(description: "dead")
        dead.isInverted = true
        keepAlive.start(sendPing: {}, onDead: { dead.fulfill() })
        keepAlive.didReceivePong()
        keepAlive.stop()
        wait(for: [dead], timeout: 0.6)
    }

    func testCheckSoonSkipsPingWhenAnswerIsFresh() {
        let keepAlive = TVKeepAlive(interval: 60, timeout: 60, freshness: 60)
        var pings = 0
        keepAlive.start(sendPing: { pings += 1 }, onDead: {})
        keepAlive.didReceivePong()
        keepAlive.checkSoon()
        XCTAssertEqual(pings, 1)
        keepAlive.stop()
    }
}
