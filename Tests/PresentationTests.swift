import XCTest
@testable import CollegeBasketballCore
final class PresentationTests: XCTestCase {
    func testCueEdges() {
        let start = MatchPresentation()
        let scored = MatchPresentation(score: 2, fouls: 1, turnovers: 1)
        XCTAssertEqual(scored.cues(since: start), [.score,.whistle,.turnover])
        XCTAssertTrue(scored.cues(since: scored).isEmpty)
    }
    func testPeriodAndFinalHorn() {
        let old = MatchPresentation(score: 10, fouls: 4)
        let half = MatchPresentation(score: 10, half: 2)
        XCTAssertEqual(half.cues(since: old), [.horn])
        let final = MatchPresentation(score: 10, half: 2, finished: true)
        XCTAssertEqual(final.cues(since: half), [.horn])
        XCTAssertTrue(final.cues(since: final).isEmpty)
    }
    func testShotHeightIsBoundedAndReturnsToFloor() {
        var g = Game(seed: 42)
        XCTAssertEqual(g.ballHeight, 0)
        g.shoot(); var highest = 0.0
        for _ in 0..<30 { g.step(0.025); highest = max(highest, g.ballHeight); XCTAssertTrue((0...50).contains(g.ballHeight)) }
        XCTAssertGreaterThan(highest, 20)
        for _ in 0..<60 { g.step(0.025) }
        XCTAssertEqual(g.ballHeight, 0)
    }
    func testLegacyPresentationSettings() throws {
        let old = Data("{\"homeID\":\"NBR\",\"awayID\":\"RWS\",\"depthCharts\":{}}".utf8)
        let settings = try JSONDecoder().decode(ExhibitionSettings.self, from: old)
        XCTAssertNil(settings.soundEffects); XCTAssertNil(settings.leftHanded); XCTAssertNil(settings.reducedMotion)
    }
    func testPresentationSettingsRoundTrip() throws {
        var s = ExhibitionSettings(); s.soundEffects = false; s.crowdAudio = false; s.haptics = false; s.leftHanded = true; s.reducedMotion = true
        XCTAssertEqual(try JSONDecoder().decode(ExhibitionSettings.self, from: JSONEncoder().encode(s)), s)
    }
    func testBroadcastTotalsIncludeEveryRosterRow() {
        let league = League.generate()
        var g = Game(seed:12,home:league.schools[0],away:league.schools[1])
        for _ in 0..<120 { if g.canShoot { g.shoot() }; g.step(0.05) }
        for team in Team.allCases {
            let rows = g.boxScore(for:team)
            let total = g.teamTotals(for:team)
            XCTAssertEqual(total.points,team == .home ? g.homeScore : g.awayScore)
            XCTAssertEqual(total.attempts,rows.reduce(0) { $0 + $1.stats.attempts })
            XCTAssertEqual(total.rebounds,rows.reduce(0) { $0 + $1.stats.rebounds })
            XCTAssertEqual(total.assists,rows.reduce(0) { $0 + $1.stats.assists })
        }
    }

    func testPlayerOfGameRequiresFinalAndBelongsToWinner() {
        var g = Game(seed:42,halfLength:8)
        XCTAssertNil(g.playerOfGame())
        for _ in 0..<20000 {
            if g.finished { break }
            if g.canShoot { g.shoot() }
            g.step(0.05)
        }
        XCTAssertTrue(g.finished)
        guard let award = g.playerOfGame() else { return XCTFail("Missing final award") }
        let winningTeam:Team = g.homeScore > g.awayScore ? .home : .away
        XCTAssertTrue(g.boxScore(for:winningTeam).contains(award))
        XCTAssertEqual(award,g.playerOfGame())
    }
}
