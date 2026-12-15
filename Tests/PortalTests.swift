import XCTest
@testable import CollegeBasketballCore
final class PortalTests: XCTestCase {
    func fresh() -> Dynasty { Dynasty(league:League.generate(),user:"NBR",seed:17) }
    func testNILBudgetAndRecruitInterest() {
        var d = fresh(); let r = d.recruits[0]; let initial = d.interest(r)
        XCTAssertFalse(d.setNIL("unknown",amount:10)); XCTAssertFalse(d.setNIL(r.id,amount:-10)); XCTAssertFalse(d.setNIL(r.id,amount:65)); XCTAssertFalse(d.setNIL(r.id,amount:15))
        XCTAssertTrue(d.setNIL(r.id,amount:60)); XCTAssertGreaterThan(d.interest(r),initial); XCTAssertEqual(d.nilRemaining,d.nilBudget-60)
        for recruit in d.recruits.dropFirst() { _ = d.setNIL(recruit.id,amount:60) }
        XCTAssertLessThanOrEqual(d.nilSpent,d.nilBudget); XCTAssertFalse(d.setNIL(r.id,amount:70)); XCTAssertTrue(d.setNIL(r.id,amount:0)); XCTAssertEqual(d.interest(r),initial)
    }
    func testPortalWindowAndSharedScholarships() {
        var d = fresh(); XCTAssertFalse(d.openPortal()); XCTAssertFalse(d.offerTransfer("unknown")); d.finishSeason(); XCTAssertTrue(d.openPortal()); XCTAssertFalse(d.openPortal())
        let candidates = d.market!.candidates; XCTAssertFalse(candidates.isEmpty); XCTAssertTrue(candidates.allSatisfy{$0.source != d.school.id && $0.player.year != .senior}); XCTAssertEqual(Set(candidates.map(\.id)).count,candidates.count)
        let count = d.availableOffers; XCTAssertTrue(d.offerTransfer(candidates[0].id)); XCTAssertEqual(d.availableOffers,count-1); XCTAssertFalse(d.offerTransfer(candidates[0].id))
        for recruit in d.recruits.filter({ d.aiCommitment($0.id) == nil }).prefix(count-1) { XCTAssertTrue(d.offer(recruit.id)) }; XCTAssertEqual(d.availableOffers,0); XCTAssertFalse(d.offerTransfer(candidates[1].id)); d.withdrawTransfer(candidates[0].id); XCTAssertEqual(d.availableOffers,1)
    }
    func testRetentionAndTransferEligibility() {
        var d = fresh(); d.finishSeason(); XCTAssertTrue(d.openPortal()); let p = d.school.roster.first{d.atRisk($0)}!
        let previous = d.happiness(p); XCTAssertTrue(d.meetPlayer(p.id)); XCTAssertFalse(d.meetPlayer(p.id)); XCTAssertGreaterThan(d.happiness(p),previous); XCTAssertTrue(d.setNIL(p.id,amount:60)); XCTAssertFalse(d.atRisk(p))
        let candidates = d.market!.candidates; let candidate = candidates.first{d.portalInterest($0)+30 >= $0.targetInterest}!
        XCTAssertTrue(d.setNIL(candidate.id,amount:60)); XCTAssertTrue(d.offerTransfer(candidate.id)); XCTAssertTrue(d.advanceYear()); XCTAssertTrue(d.school.roster.contains{$0.id == p.id}); XCTAssertTrue(d.history.last!.marketReport!.retained.contains(p.name)); let signed = d.school.roster.first{$0.id == candidate.id}; XCTAssertNotNil(signed); XCTAssertEqual(signed?.year,ClassYear.allCases[ClassYear.allCases.firstIndex(of:candidate.player.year)!+1]); XCTAssertFalse(d.season.league.school(candidate.source)!.roster.contains{$0.id == candidate.id}); XCTAssertNil(d.market); XCTAssertEqual(d.nilSpent,0)
    }
    func testLegacySaveAndMarketRoundTrip() throws {
        var d = fresh(); d.finishSeason(); XCTAssertTrue(d.advanceYear())
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with:JSONEncoder().encode(d)) as? [String:Any]); old.removeValue(forKey:"market"); var history = old["history"] as! [[String:Any]]; history[0].removeValue(forKey:"marketReport"); old["history"] = history
        var copy = try JSONDecoder().decode(Dynasty.self,from:JSONSerialization.data(withJSONObject:old)); XCTAssertEqual(copy,d); copy.finishSeason(); XCTAssertTrue(copy.openPortal()); let p = copy.market!.candidates[0]; _ = copy.offerTransfer(p.id); _ = copy.setNIL(p.id,amount:30)
        var loaded = try JSONDecoder().decode(Dynasty.self,from:JSONEncoder().encode(copy)); XCTAssertEqual(loaded,copy); XCTAssertTrue(copy.advanceYear()); XCTAssertTrue(loaded.advanceYear()); XCTAssertEqual(copy,loaded)
    }
    func testRepeatedPortalRosterIntegrity() throws {
        var d = fresh(); var departures = 0
        for _ in 0..<6 {
            if d.needsCoachingJob {
                let offer = try XCTUnwrap(d.availableCoachingOffers.first)
                XCTAssertTrue(d.acceptCoachingOffer(offer.id))
            }
            d.finishSeason(); XCTAssertTrue(d.openPortal()); XCTAssertTrue(d.advanceYear()); departures += d.history.last!.marketReport!.departed.count
            XCTAssertEqual(d.history.count,d.year-2026)
            let players = d.season.league.schools.flatMap(\.roster); XCTAssertEqual(Set(players.map(\.id)).count,players.count)
            for school in d.season.league.schools { XCTAssertTrue((12...13).contains(school.roster.count)); XCTAssertEqual(Set(school.roster.map(\.number)).count,school.roster.count); XCTAssertEqual(Set(school.roster.map(\.position)).count,5) }
        }
        XCTAssertEqual(d.year,2032)
        XCTAssertEqual(d.history.count,6)
        XCTAssertGreaterThan(departures,0)
    }
}
