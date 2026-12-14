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

    func testExpandedCareerOffersAreUniqueAndDeterministic() throws {
        let league = League.generateExpanded()
        var career = PlayerCareer(name:"Test Guard",position:.sg,height:76,focus:.shooting)
        let offers = career.offers(in:league)
        XCTAssertEqual(offers.count,24)
        XCTAssertEqual(Set(offers.map(\.id)).count,24)
        XCTAssertEqual(offers,career.offers(in:league))
        XCTAssertTrue(offers.contains { $0.id.hasPrefix("X") })
        XCTAssertTrue(offers.allSatisfy { league.school($0.id) != nil })
        XCTAssertFalse(career.commit(to:"BAD",in:league))
        let offer = try XCTUnwrap(offers.first { $0.id.hasPrefix("X") })
        XCTAssertTrue(career.commit(to:offer.id,in:league))
        XCTAssertEqual(career.season?.league.schools.count,364)
        XCTAssertEqual(career.athlete?.id,"CAREER-USER")
        XCTAssertEqual(career,try PlayerCareer.loadSave(JSONEncoder().encode(career)))
    }
    func testExpandedCareerRegeneratesRostersAndPreservesIdentity() throws {
        let league = League.generateExpanded()
        var career = PlayerCareer(name:"Test Center",position:.c,height:84,focus:.defense)
        let offer = try XCTUnwrap(career.offers(in:league).first { $0.id.hasPrefix("X") })
        XCTAssertTrue(career.commit(to:offer.id,in:league))
        let original = try XCTUnwrap(career.season?.league)
        for _ in 0..<37 { career.advanceRound() }
        XCTAssertEqual(career.season?.phase,.complete)
        XCTAssertGreaterThanOrEqual(career.results.count,26)
        XCTAssertTrue(career.advanceYear())
        XCTAssertEqual(career.year,2)
        let updated = try XCTUnwrap(career.season?.league)
        XCTAssertEqual(updated.schools.map(\.id),original.schools.map(\.id))
        XCTAssertEqual(updated.schools.map(\.conference),original.schools.map(\.conference))
        XCTAssertNotEqual(updated.school("X332")?.roster,original.school("X332")?.roster)
        XCTAssertEqual(career.athlete?.year,.sophomore)
        XCTAssertEqual(career.schoolID,offer.id)
        XCTAssertEqual(career,try PlayerCareer.loadSave(JSONEncoder().encode(career)))
    }
}
