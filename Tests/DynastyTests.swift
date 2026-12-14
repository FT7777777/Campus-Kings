import XCTest
@testable import CollegeBasketballCore
final class DynastyTests: XCTestCase {
    let league = League.generate()
    func testRecruitClassAndDeterminism() {
        let d = Dynasty(league:league,user:"NBR",seed:17)
        XCTAssertEqual(d,Dynasty(league:league,user:"NBR",seed:17))
        XCTAssertEqual(d.recruits.count,192); XCTAssertEqual(Set(d.recruits.map(\.id)).count,192)
        XCTAssertTrue(d.recruits.allSatisfy { (1...5).contains($0.stars) && $0.rival != d.school.id && $0.player.year == .freshman })
    }
    func testBudgetOffersAndInvalidActions() {
        var d = Dynasty(league:league,user:"NBR",seed:17); let id = d.recruits[0].id
        XCTAssertFalse(d.advanceYear()); XCTAssertFalse(d.scout("unknown")); XCTAssertFalse(d.contact("unknown")); XCTAssertFalse(d.offer("unknown"))
        XCTAssertTrue(d.scout(id)); XCTAssertFalse(d.scout(id)); XCTAssertEqual(d.points,90)
        let initial = d.interest(d.recruits[0]); for _ in 0..<4 { XCTAssertTrue(d.contact(id)) }
        XCTAssertFalse(d.contact(id)); XCTAssertEqual(d.points,10); XCTAssertGreaterThan(d.interest(d.recruits[0]),initial)
        let slots = d.availableOffers; XCTAssertGreaterThan(slots,0)
        for r in d.recruits.prefix(slots) { XCTAssertTrue(d.offer(r.id)) }
        XCTAssertEqual(d.availableOffers,0); XCTAssertFalse(d.offer(d.recruits[slots].id)); d.withdraw(id); XCTAssertEqual(d.availableOffers,1)
        d.advanceRound(); XCTAssertEqual(d.points,100); XCTAssertEqual(d.effort(id).contact,80)
    }
    func testSigningAndGraduation() {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let old = d.school, recruit = d.recruits.first { $0.stars == 1 }!
        XCTAssertTrue(d.offer(recruit.id)); for _ in 0..<2 { for _ in 0..<5 { XCTAssertTrue(d.contact(recruit.id)) }; d.advanceRound() }
        XCTAssertFalse(d.contact(recruit.id)); XCTAssertGreaterThanOrEqual(d.interest(recruit),recruit.difficulty)
        d.finishSeason(); let wins = d.careerWins; XCTAssertTrue(d.advanceYear()); XCTAssertEqual(d.year,2027); XCTAssertEqual(d.careerWins,wins)
        XCTAssertTrue(d.school.roster.contains{$0.id == recruit.id}); XCTAssertTrue(d.history[0].signed.contains(recruit.player.name))
        for p in old.roster { let next = d.school.roster.first{$0.id == p.id}; if p.year == .senior { XCTAssertNil(next) } else { XCTAssertEqual(next?.year,ClassYear.allCases[ClassYear.allCases.firstIndex(of:p.year)!+1]); XCTAssertGreaterThanOrEqual(next!.overall,p.overall); XCTAssertLessThanOrEqual(next!.overall,max(p.potential,p.overall)) } }
        XCTAssertTrue(d.board.isEmpty); XCTAssertEqual(d.points,100); XCTAssertEqual(d.season.round,1)
    }
    func testSaveResumeAndPlayedResult() throws {
        var d = Dynasty(league:league,user:"NBR",seed:20); let r = d.recruits[1]; _ = d.scout(r.id); _ = d.offer(r.id); _ = d.contact(r.id)
        let g = d.season.next!; XCTAssertTrue(d.record(id:g.id,userPoints:70,opponentPoints:65)); XCTAssertFalse(d.record(id:g.id,userPoints:1,opponentPoints:2))
        var copy = try JSONDecoder().decode(Dynasty.self,from:JSONEncoder().encode(d)); XCTAssertEqual(copy,d)
        d.finishSeason(); copy.finishSeason(); XCTAssertTrue(d.advanceYear()); XCTAssertTrue(copy.advanceYear()); XCTAssertEqual(d,copy)
    }
    func testTenYearRosterIntegrity() {
        var d = Dynasty(league:league,user:"NBR",seed:42); var allWins = 0
        for y in 0..<10 {
            d.finishSeason(); allWins += d.season.records()[d.school.id]!.wins; XCTAssertTrue(d.advanceYear()); XCTAssertEqual(d.year,2027+y)
            let players = d.season.league.schools.flatMap(\.roster); XCTAssertEqual(Set(players.map(\.id)).count,players.count)
            for s in d.season.league.schools { XCTAssertTrue((12...13).contains(s.roster.count)); XCTAssertEqual(Set(s.roster.map(\.number)).count,s.roster.count); XCTAssertEqual(Set(s.starters.map(\.position)).count,5); XCTAssertTrue((1...5).contains(s.prestige)) }
        }
        XCTAssertEqual(d.history.count,10); XCTAssertEqual(d.careerWins,allWins)
    }
}
