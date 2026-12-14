import XCTest
@testable import CollegeBasketballCore
final class GameTests: XCTestCase {
    func testInitialStateAndMovement() {
        var game = Game(); XCTAssertEqual(game.players.count,10); XCTAssertEqual(game.possession,0)
        let start = game.players[0].position; game.input = Vec(1,0); for _ in 0..<20 {game.step(0.05)}
        XCTAssertGreaterThan(game.players[0].position.x,start.x); XCTAssertLessThan(game.gameClock,120)
    }
    func testPassTransfersControl() {
        var game = Game(); game.pass(); XCTAssertNil(game.possession)
        for _ in 0..<25 {game.step(0.05)}
        XCTAssertNotNil(game.possession); XCTAssertNotEqual(game.possession,0); XCTAssertEqual(game.selected,game.possession)
    }
    func testShotResolves() {
        var game = Game(); game.shoot(); XCTAssertEqual(game.attempts,1)
        for _ in 0..<35 {game.step(0.05)}
        XCTAssertNotNil(game.possession); XCTAssertTrue([0,2,3].contains(game.homeScore))
    }
    func testShotClockAndOpponentAI() {
        var game = Game(halfLength: 120)
        for _ in 0..<610 {game.step(0.05)}
        XCTAssertGreaterThan(game.turnovers,0); XCTAssertEqual(game.possession.map {game.players[$0].team},.away)
        for _ in 0..<450 {game.step(0.05)}
        XCTAssertTrue(game.awayScore >= 0); XCTAssertTrue(game.players.allSatisfy{$0.position.x >= 20 && $0.position.x <= 920})
    }
    func testHalfAndOvertime() {
        var game = Game(halfLength: 1)
        for _ in 0..<22 {game.step(0.05)}; XCTAssertEqual(game.half,2)
        for _ in 0..<22 {game.step(0.05)}; XCTAssertEqual(game.half,3); XCTAssertFalse(game.finished)
    }
    func testTimedReleaseAndCancellation() {
        var g = Game(); g.beginShot(); XCTAssertEqual(g.shotMeter,0)
        for _ in 0..<12 {g.step(0.05)}
        XCTAssertEqual(g.shotMeter!,0.6/0.85,accuracy:0.001)
        g.releaseShot(); XCTAssertNil(g.shotMeter); XCTAssertEqual(g.attempts,1)
        XCTAssertTrue(g.lastShotFeedback.contains("Excellent"))
        var cancelled = Game(); cancelled.beginShot(); cancelled.cancelShot(); cancelled.releaseShot(); XCTAssertEqual(cancelled.attempts,0)
    }
    func testSprintConsumesEnergyAndRestRecovers() {
        var g = Game(); g.input = Vec(0,1); g.sprinting = true
        for _ in 0..<80 {g.step(0.05)}
        XCTAssertLessThan(g.players[0].stamina,0.8)
        let energy = g.players[0].stamina; g.input = .zero; g.sprinting = false
        for _ in 0..<40 {g.step(0.05)}
        XCTAssertGreaterThan(g.players[0].stamina,energy)
    }
    func testShootingFoulAndFreeThrows() {
        var g = Game(); g.registerFoul(defender:5,shooter:0,shots:3)
        XCTAssertEqual(g.awayFouls,1); XCTAssertEqual(g.players[5].fouls,1)
        XCTAssertEqual(g.freeThrowsRemaining,3); XCTAssertTrue(g.isHomeFreeThrow)
        let clock = g.gameClock; g.step(0.05); XCTAssertEqual(g.gameClock,clock)
        for _ in 0..<3 {g.shoot(timing:1)}
        XCTAssertEqual(g.freeThrowsRemaining,0); XCTAssertEqual(g.freeThrowsAttempted,3)
        XCTAssertEqual(g.homeScore,g.freeThrowsMade); XCTAssertEqual(g.possession,5)
    }
    func testOpponentFreeThrowsAutomaticallyResolve() {
        var g = Game(); g.registerFoul(defender:0,shooter:5,shots:2)
        for _ in 0..<50 {g.step(0.05)}
        XCTAssertEqual(g.freeThrowsRemaining,0); XCTAssertEqual(g.possession,0)
        XCTAssertTrue((0...2).contains(g.awayScore)); XCTAssertEqual(g.homeFouls,1)
    }
    func testReachInFoulRetainsPossession() {
        var g = Game(); for _ in 0..<400 {g.step(0.05)}
        g.registerFoul(defender:5,shooter:0,shots:0)
        XCTAssertEqual(g.possession,0); XCTAssertEqual(g.freeThrowsRemaining,0)
        XCTAssertGreaterThanOrEqual(g.shotClock,20)
    }
    func testSimulationStaysWithinBounds() {
        for seed in 1...8 {
            var g = Game(seed:UInt64(seed),halfLength:30)
            for tick in 0..<2200 {
                if g.finished {break}
                if g.isHomeFreeThrow {g.shoot(timing:0.8)}
                else if tick%43 == 0 {g.shoot(timing:0.75)}
                else if tick%31 == 0 {g.pass()}
                else if tick%17 == 0 {g.defend()}
                g.input = Vec(sin(Double(tick)/40),cos(Double(tick)/40)); g.sprinting = tick%50 < 15
                g.step(0.05)
                XCTAssertTrue(g.players.allSatisfy { (20...920).contains($0.position.x) && (20...480).contains($0.position.y) && (0.15...1).contains($0.stamina) })
                XCTAssertGreaterThanOrEqual(g.shotClock,0)
            }
        }
    }
}
