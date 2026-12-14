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

    func testExpandedSeasonWeeklySchedule() {
        let league = League.generateExpanded()
        let s = Season(league:league,user:"X001",seed:42)
        XCTAssertEqual(s.games.count,4732)
        XCTAssertEqual(Set(s.games.map(\.id)).count,4732)
        for round in 1...26 {
            let games = s.games.filter { $0.round == round }
            XCTAssertEqual(games.count,182)
            XCTAssertEqual(Set(games.flatMap { [$0.home,$0.away] }).count,364)
        }
        for school in league.schools {
            let games = s.games.filter { $0.involves(school.id) }
            XCTAssertEqual(games.count,26)
            let cross = games.filter { $0.round >= 13 }
            XCTAssertEqual(cross.filter { $0.home == school.id }.count,7)
            XCTAssertEqual(Set(cross.map { $0.home == school.id ? $0.away : $0.home }).count,14)
            XCTAssertTrue(cross.allSatisfy { league.school($0.home)?.conference != league.school($0.away)?.conference })
        }
    }
    func testExpandedSeasonChampionshipAndSaveReplay() throws {
        let league = League.generateExpanded()
        var season = Season(league:league,user:"X001",seed:42)
        for _ in 0..<26 { season.simulateRound() }
        XCTAssertEqual(season.phase,.conference)
        for expected in [108,128,64,32] {
            XCTAssertEqual(season.current.count,expected)
            season.simulateRound()
        }
        XCTAssertEqual(season.phase,.national)
        XCTAssertEqual(season.conferenceChampions.count,32)
        XCTAssertEqual(season.nationalSeeds.count,68)
        XCTAssertEqual(Set(season.nationalSeeds).count,68)
        XCTAssertTrue(Set(season.conferenceChampions.values).isSubset(of:Set(season.nationalSeeds)))
        for expected in [4,32,16,8,4,2,1] {
            XCTAssertEqual(season.current.count,expected)
            XCTAssertEqual(Set(season.current.flatMap { [$0.home,$0.away] }).count,expected*2)
            season.simulateRound()
        }
        XCTAssertEqual(season.phase,.complete)
        XCTAssertNotNil(season.champion)
        XCTAssertEqual(season.round,37)
        XCTAssertEqual(season.games.count,5131)
        XCTAssertTrue(season.games.allSatisfy { $0.winner != nil })
        XCTAssertEqual(season,try Season.loadSave(JSONEncoder().encode(season)))
    }

    func testOptionalInjurySimulationAndRecovery() throws {
        var s = Season(league:league,user:"NBR",seed:42,injuriesEnabled:true)
        var recovered = false
        for _ in 0..<26 {
            s.simulateRound()
            for team in league.schools {
                let available = try XCTUnwrap(s.availableSchool(team.id))
                let active = s.activeInjuries(for:team.id)
                XCTAssertTrue(active.allSatisfy { injury in !available.roster.contains { $0.id == injury.playerID } })
                XCTAssertTrue(Position.allCases.allSatisfy { pos in available.roster.contains { $0.position == pos } })
            }
            recovered = recovered || (s.injuryHistory ?? []).contains { $0.returnRound <= s.round }
        }
        XCTAssertFalse((s.injuryHistory ?? []).isEmpty)
        XCTAssertTrue(recovered)
        XCTAssertEqual(s,try Season.loadSave(JSONEncoder().encode(s)))
        var legacy = Season(league:league,user:"NBR",seed:42)
        legacy.simulateRound()
        XCTAssertFalse(legacy.injuriesAreEnabled)
        XCTAssertNil(legacy.injuryHistory)
    }
    func testInjurySimulationIsDeterministicAcrossSaveResume() throws {
        var a = Season(league:league,user:"NBR",seed:17,injuriesEnabled:true)
        for _ in 0..<10 { a.simulateRound() }
        var b = try Season.loadSave(JSONEncoder().encode(a))
        while a.phase != .complete { a.simulateRound(); b.simulateRound() }
        XCTAssertEqual(a,b)
        XCTAssertEqual(a,try Season.loadSave(JSONEncoder().encode(a)))
        XCTAssertTrue(a.activeInjuries(for:a.user).isEmpty)
    }

    func testEstimatedScoringConservesRecordedPoints() throws {
        var s = Season(league:league,user:"NBR",seed:17,injuriesEnabled:true)
        XCTAssertNil(s.seasonHonors())
        let redshirt = try XCTUnwrap(league.school(s.user)?.roster.first { $0.year != .senior })
        XCTAssertTrue(s.setRedshirt(redshirt.id,enabled:true))
        for _ in 0..<10 { s.simulateRound() }
        let lines = s.estimatedScoring()
        XCTAssertFalse(lines.contains { $0.id == redshirt.id })
        let records = s.records()
        for team in league.schools {
            XCTAssertEqual(lines.filter { $0.schoolID == team.id }.reduce(0) { $0+$1.points },records[team.id]?.points)
        }
        XCTAssertEqual(lines,try Season.loadSave(JSONEncoder().encode(s)).estimatedScoring())
    }
    func testCompletedSeasonHonorsAndConferenceCoverage() throws {
        var s = Season(league:League.generateExpanded(),user:"X001",seed:42)
        while s.phase != .complete { s.simulateRound() }
        let honors = try XCTUnwrap(s.seasonHonors())
        XCTAssertEqual(honors.champion,s.champion)
        XCTAssertNotEqual(honors.champion,honors.runnerUp)
        XCTAssertEqual(honors.awards.count,39)
        XCTAssertEqual(Set(honors.awards.map(\.id)).count,39)
        XCTAssertEqual(honors.awards.first { $0.id == "national-foy" }?.player.year,.freshman)
        let allAmerican = honors.awards.filter { $0.id.hasPrefix("all-american-") }
        XCTAssertEqual(Set(allAmerican.map(\.player.position)),Set(Position.allCases))
        XCTAssertEqual(honors.scoringLeaders.count,25)
        XCTAssertEqual(honors,try Season.loadSave(JSONEncoder().encode(s)).seasonHonors())
    }

    func testPlayedBoxScorePersistsAndConservesScoring() throws {
        var s = Season(league:league,user:"NBR",seed:17)
        s.simulateRound()
        let game = try XCTUnwrap(s.next)
        let opponentID = game.home == s.user ? game.away : game.home
        let home = try XCTUnwrap(league.school(s.user))
        let away = try XCTUnwrap(league.school(opponentID))
        func lines(_ school:School,score:Int) -> [RecordedPlayerLine] {
            school.roster.enumerated().map { index,player in
                var stats = PlayerBox()
                if index == 0 { stats.points = score; stats.makes = score/2; stats.attempts = score/2; stats.assists = 3 }
                return RecordedPlayerLine(id:player.id,seconds:index < 5 ? 1200 : 0,stats:stats)
            }
        }
        let box = RecordedGameBox(home:lines(home,score:80),away:lines(away,score:60))
        XCTAssertFalse(s.record(id:game.id,userPoints:82,opponentPoints:60,userBox:box))
        XCTAssertTrue(s.record(id:game.id,userPoints:80,opponentPoints:60,userBox:box))
        XCTAssertFalse(s.record(id:game.id,userPoints:80,opponentPoints:60,userBox:box))
        XCTAssertEqual(s.recordedBoxCount,1)
        let stats = s.recordedPlayerStats()
        XCTAssertEqual(stats.reduce(0){ $0+$1.stats.points },140)
        XCTAssertEqual(stats.count,10)
        XCTAssertEqual(stats.first?.stats.points,80)
        XCTAssertEqual(s,try Season.loadSave(JSONEncoder().encode(s)))
        s.simulateRound()
        XCTAssertEqual(s,try Season.loadSave(JSONEncoder().encode(s)))
        let mixed = s.estimatedScoring()
        XCTAssertEqual(mixed.reduce(0){ $0+$1.points },s.records().values.reduce(0){ $0+$1.points })
    }

    func testTournamentStagesFollowActualBrackets() {
        for expanded in [false,true] {
            let league = expanded ? League.generateExpanded() : League.generate()
            var s = Season(league:league,user:league.schools[0].id,seed:12)
            var conferenceFinals = 0, nationalFinals = 0
            while s.phase != .complete {
                for game in s.current {
                    let stage = game.stage(expanded:expanded)
                    if stage == .conferenceFinal {
                        conferenceFinals += 1
                        XCTAssertEqual(s.current.filter { $0.bracket == game.bracket }.count,1)
                    }
                    if stage == .nationalFinal {
                        nationalFinals += 1
                        XCTAssertEqual(s.current.count,1)
                    }
                    if game.phase == .regular { XCTAssertEqual(stage,.regular) }
                    if stage.isChampionship { XCTAssertNotEqual(game.phase,.regular) }
                }
                s.simulateRound()
            }
            XCTAssertEqual(conferenceFinals,league.conferences.count)
            XCTAssertEqual(nationalFinals,1)
        }
    }
}
