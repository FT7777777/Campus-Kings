import XCTest
@testable import CollegeBasketballCore
final class SeasonTests: XCTestCase {
    let league = League.generate()
    func testBalancedSchedule() {
        let s = Season(league:league,user:"NBR")
        XCTAssertEqual(s.games.count,416); XCTAssertEqual(Set(s.games.map(\.id)).count,416)
        for round in 1...26 {
            let g = s.games.filter {$0.round == round}; XCTAssertEqual(g.count,16); XCTAssertEqual(Set(g.flatMap {[$0.home,$0.away]}).count,32)
        }
        for t in league.schools {
            let g = s.games.filter {$0.involves(t.id)}; XCTAssertEqual(g.count,26); XCTAssertEqual(g.filter {$0.home == t.id}.count,13)
            for opponent in league.schools where opponent.id != t.id && opponent.conference == t.conference {
                XCTAssertEqual(g.filter {$0.involves(opponent.id)}.count,2); XCTAssertEqual(g.filter {$0.home == t.id && $0.away == opponent.id}.count,1)
            }
            XCTAssertEqual(g.filter {league.school($0.home)?.conference != league.school($0.away)?.conference}.count,12)
            XCTAssertEqual(Set(g.filter {league.school($0.home)?.conference != league.school($0.away)?.conference}.map {$0.home == t.id ? $0.away:$0.home}).count,12)
        }
    }
    func testManualResultAndDuplicateProtection() {
        var s = Season(league:league,user:"NBR")
        let g = s.next!; XCTAssertFalse(s.record(id:g.id,userPoints:4,opponentPoints:4)); XCTAssertFalse(s.record(id:g.id,userPoints:-1,opponentPoints:4)); XCTAssertFalse(s.record(id:"no",userPoints:3,opponentPoints:4))
        XCTAssertTrue(s.record(id:g.id,userPoints:50,opponentPoints:45)); XCTAssertFalse(s.record(id:g.id,userPoints:1,opponentPoints:90)); XCTAssertNil(s.next)
        s.simulateRound(); let result = s.games.first {$0.id == g.id}!; XCTAssertTrue(result.played); XCTAssertEqual(result.winner,"NBR"); XCTAssertEqual(s.records()["NBR"]?.points,50); XCTAssertEqual(s.round,2)
        let away = s.next!; XCTAssertEqual(away.away,"NBR"); XCTAssertTrue(s.record(id:away.id,userPoints:31,opponentPoints:20)); let score = s.games.first {$0.id == away.id}!; XCTAssertEqual(score.awayScore,31); XCTAssertEqual(score.homeScore,20)
    }
    func testSeasonAndBrackets() {
        var s = Season(league:league,user:"NBR")
        for _ in 0..<26 { s.simulateRound() }
        XCTAssertEqual(s.phase,.conference); XCTAssertEqual(s.current.count,16)
        for c in league.conferences {
            let teams = s.standings(c); XCTAssertEqual(teams.count,8)
            XCTAssertTrue(teams.allSatisfy {$0.count == 26 && $0.confWins+$0.confLosses == 14})
            let matches = s.current.filter {$0.bracket == c}; XCTAssertEqual(matches[0].home,teams[0].id); XCTAssertEqual(matches[0].away,teams[7].id)
        }
        for expected in [8,4,8] { let prev = s.current; s.simulateRound(); XCTAssertEqual(s.current.count,expected); if s.phase == .conference { XCTAssertEqual(Set(s.current.flatMap {[$0.home,$0.away]}),Set(prev.compactMap { old in s.games.first {$0.id == old.id}?.winner })) } }
        XCTAssertEqual(s.phase,.national); XCTAssertEqual(s.nationalSeeds.count,16); XCTAssertEqual(Set(s.nationalSeeds).count,16); XCTAssertTrue(Set(s.conferenceChampions.values).isSubset(of:Set(s.nationalSeeds)))
        for expected in [4,2,1] { let prev = s.current; s.simulateRound(); XCTAssertEqual(s.current.count,expected); XCTAssertEqual(Set(s.current.flatMap {[$0.home,$0.away]}),Set(prev.compactMap { old in s.games.first {$0.id == old.id}?.winner })) }
        s.simulateRound(); XCTAssertEqual(s.phase,.complete); XCTAssertEqual(s.champion,s.current.first?.winner); XCTAssertEqual(s.games.count,459); XCTAssertTrue(s.games.allSatisfy {$0.winner != nil && $0.homeScore != $0.awayScore})
        let r = s.records().values; XCTAssertEqual(r.reduce(0){$0+$1.wins},459); XCTAssertEqual(r.reduce(0){$0+$1.losses},459); XCTAssertEqual(r.reduce(0){$0+$1.points},r.reduce(0){$0+$1.allowed})
        let finished = s; s.simulateRound(); XCTAssertEqual(s,finished)
    }
    func testSaveResumeAndDeterminism() throws {
        var a = Season(league:league,user:"NBR",seed:42); for _ in 0..<17 { a.simulateRound() }
        var b = try JSONDecoder().decode(Season.self,from:JSONEncoder().encode(a)); XCTAssertEqual(a,b)
        for _ in 17..<33 { a.simulateRound(); b.simulateRound() }; XCTAssertEqual(a,b); XCTAssertEqual(a.phase,.complete)
        XCTAssertEqual(a.rankings().count,32); XCTAssertEqual(Set(a.rankings().map(\.id)).count,32)
    }
    func testMultipleCompleteSeasons() {
        for seed in 1...5 { var s = Season(league:league,user:"RWS",seed:UInt64(seed)); for _ in 0..<33 { s.simulateRound() }; XCTAssertEqual(s.phase,.complete); XCTAssertNotNil(s.champion); XCTAssertEqual(s.games.count,459) }
    }
}
