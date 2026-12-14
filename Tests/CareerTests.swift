import XCTest
@testable import CollegeBasketballCore
final class CareerTests: XCTestCase {
    func testCreateTrainCommit() throws {
        let league = League.generate()
        var c = PlayerCareer(name:"  Test Guard  ",position:.sg,height:76,focus:.shooting)
        XCTAssertEqual(c.name,"Test Guard"); XCTAssertEqual(c.shooting,77)
        for _ in 0..<3 { XCTAssertTrue(c.train(.shooting)) }; XCTAssertFalse(c.train(.shooting))
        XCTAssertFalse(c.commit(to:"BAD",in:league)); let offer = try XCTUnwrap(c.offers(in:league).first)
        XCTAssertTrue(c.commit(to:offer.id,in:league)); XCTAssertTrue(c.offers(in:league).isEmpty)
        XCTAssertEqual(c.athlete?.shooting,80); XCTAssertTrue(c.train(.shooting)); XCTAssertEqual(c.athlete?.shooting,81)
        let school = try XCTUnwrap(c.school); XCTAssertEqual(school.lineup(overrides:c.settings.depthCharts[school.id]!)[1].name,"Test Guard")
        XCTAssertEqual(Set(school.roster.map(\.number)).count,school.roster.count)
    }
    func testLockedControlsAndCallPass() {
        var g = Game(lockedPlayer:1); XCTAssertEqual(g.selected,1); XCTAssertFalse(g.canShoot)
        g.shoot(); XCTAssertEqual(g.attempts,0); g.pass(); XCTAssertNil(g.possession)
        for _ in 0..<35 { g.step(0.05) }; XCTAssertEqual(g.selected,1); XCTAssertEqual(g.possession,1); XCTAssertTrue(g.canShoot)
        g.pass(); for _ in 0..<30 {g.step(0.05)}; XCTAssertEqual(g.selected,1)
    }
    func testCareerStatsAndAutomaticTeammates() {
        var g = Game(seed:88,halfLength:50,lockedPlayer:4)
        for _ in 0..<6000 { if g.finished { break }; g.step(0.05); XCTAssertEqual(g.selected,4) }
        XCTAssertTrue(g.finished); XCTAssertGreaterThan(g.homeScore,0); XCTAssertGreaterThan(g.awayScore,0)
        XCTAssertEqual(g.playerStats.prefix(5).map(\.points).reduce(0,+),g.homeScore)
        XCTAssertEqual(g.playerStats.suffix(5).map(\.points).reduce(0,+),g.awayScore)
    }
    func testRecordedGameAndNoDuplicates() throws {
        let l = League.generate(); var c = PlayerCareer(name:"Guard",position:.pg,height:73,focus:.speed)
        XCTAssertTrue(c.commit(to:c.offers(in:l)[0].id,in:l)); let game = try XCTUnwrap(c.season?.next)
        var box = PlayerBox(); box.points = 8; box.makes = 4; box.attempts = 6
        XCTAssertFalse(c.record(id:game.id,teamPoints:4,opponentPoints:3,stats:box))
        XCTAssertTrue(c.record(id:game.id,teamPoints:40,opponentPoints:35,stats:box)); XCTAssertFalse(c.record(id:game.id,teamPoints:40,opponentPoints:35,stats:box))
        c.advanceRound(); XCTAssertEqual(c.results.count,1); XCTAssertEqual(c.total.points,8); XCTAssertFalse(c.results[0].simulated)
        c.advanceRound(); XCTAssertEqual(c.results.count,2); XCTAssertTrue(c.results[1].simulated)
        XCTAssertEqual(try JSONDecoder().decode(PlayerCareer.self,from:JSONEncoder().encode(c)),c)
    }
    func testFourYearCareerGraduates() {
        let l = League.generate(); var c = PlayerCareer(name:"Center",position:.c,height:84,focus:.defense)
        XCTAssertTrue(c.commit(to:c.offers(in:l)[0].id,in:l)); XCTAssertFalse(c.advanceYear())
        for year in 1...4 { XCTAssertEqual(c.year,year); for _ in 0..<34 {c.advanceRound()}; XCTAssertEqual(c.season?.phase,.complete); XCTAssertTrue(c.advanceYear()) }
        XCTAssertTrue(c.graduated); XCTAssertGreaterThanOrEqual(c.results.count,104); XCTAssertEqual(Set(c.results.map(\.id)).count,c.results.count); XCTAssertTrue(c.achievements.contains("College graduate")); XCTAssertFalse(c.train(.speed)); XCTAssertFalse(c.advanceYear())
    }
}
