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
        let year = try XCTUnwrap(c.seasonSummaries.first)
        XCTAssertEqual(year.year,1)
        XCTAssertEqual(year.playedGames,1)
        XCTAssertEqual(year.simulatedGames,1)
        XCTAssertEqual(year.totals.points,c.total.points)
        XCTAssertEqual(year.pointsPerGame,Double(c.total.points)/2)
        XCTAssertEqual(year.reboundsPerGame,Double(c.total.rebounds)/2)
        XCTAssertEqual(year.assistsPerGame,Double(c.total.assists)/2)
        XCTAssertEqual(year.losses,c.results.filter { $0.teamPoints < $0.opponentPoints }.count)
        XCTAssertEqual(year.bestScoringGame?.stats.points,c.results.map(\.stats.points).max())
        XCTAssertEqual(c.gameLog(source:.played).map(\.id),[c.results[0].id])
        XCTAssertEqual(c.gameLog(inYear:1, source:.played, outcome:.wins).map(\.id),[c.results[0].id])
        XCTAssertTrue(c.gameLog(inYear:1, source:.played, outcome:.losses).isEmpty)
        let opponent = c.results[0].opponent.uppercased()
        XCTAssertEqual(c.gameLog(inYear:1, source:.played, outcome:.wins, opponent:"  \(opponent)  ").map(\.id),
                       [c.results[0].id])
        XCTAssertTrue(c.gameLog(inYear:1, source:.played, opponent:"missing fictional opponent").isEmpty)
        XCTAssertEqual(c.gameLog(opponent:"  \n  "),c.gameLog())
        XCTAssertEqual(c.gameLog(source:.simulated).map(\.id),[c.results[1].id])
        XCTAssertEqual(c.gameLog(inYear:1, source:.played),c.gameLog(source:.played))
        XCTAssertTrue(c.gameLog(inYear:2, source:.simulated).isEmpty)
        XCTAssertEqual(c.gameLog(source:.all).count,c.results.count)
        XCTAssertEqual(c.gameLog(source:.played).count + c.gameLog(source:.simulated).count,c.results.count)
        let reloaded = try PlayerCareer.loadSave(JSONEncoder().encode(c))
        XCTAssertEqual(reloaded.seasonSummaries,c.seasonSummaries)
        for source in CareerGameSource.allCases {
            XCTAssertEqual(reloaded.gameLog(inYear:1,source:source),c.gameLog(inYear:1,source:source))
        }
    }
    func testOpponentSearchNormalizesDashesApostrophesAndAccents() {
        XCTAssertTrue(CareerOpponentQuery("sao johns").matches("São–John’s"))
        XCTAssertTrue(CareerOpponentQuery("JOHN’S—SÃO").matches("Sao John's"))
        XCTAssertTrue(CareerOpponentQuery(" ＳãＯ ").matches("Sao Valley"))
        XCTAssertTrue(CareerOpponentQuery("  \n ").matches("Any school"))
        XCTAssertFalse(CareerOpponentQuery("—’").matches("Any school"))
        XCTAssertFalse(CareerOpponentQuery("sao college").matches("São–John’s"))
    }

    func testCareerGameRecordCountsOnlyTheProvidedRows() {
        func result(_ id: String, _ home: Int, _ away: Int) -> CareerResult {
            CareerResult(id:id,year:1,opponent:"Example",teamPoints:home,opponentPoints:away,
                         simulated:false,stats:PlayerBox())
        }
        let games = [result("win",70,64),result("loss",55,59),result("old-tie",60,60)]
        let record = CareerGameRecord(games:games)
        XCTAssertEqual(record.wins,1)
        XCTAssertEqual(record.losses,1)
        XCTAssertEqual(record.ties,1)
        XCTAssertEqual(CareerGameRecord(games:[games[1]]).losses,1)
        XCTAssertEqual(CareerGameRecord(games:[]).wins,0)
    }

    func testSeasonScoringHighPrefersPlayedThenMostRecentOnTie() {
        func result(_ id: String, points: Int, simulated: Bool) -> CareerResult {
            var stats = PlayerBox()
            stats.points = points
            return CareerResult(id:id,year:1,opponent:"Example",teamPoints:50,opponentPoints:43,simulated:simulated,stats:stats)
        }
        let played = result("first", points:12, simulated:false)
        let simulated = result("second", points:12, simulated:true)
        XCTAssertTrue(played.isPreferredScoringHigh(over:nil))
        XCTAssertFalse(simulated.isPreferredScoringHigh(over:played))
        XCTAssertTrue(played.isPreferredScoringHigh(over:simulated))
        XCTAssertTrue(result("later", points:12, simulated:false).isPreferredScoringHigh(over:played))
        XCTAssertTrue(result("higher", points:13, simulated:true).isPreferredScoringHigh(over:played))
    }

    func testFourYearCareerGraduates() {
        let l = League.generate(); var c = PlayerCareer(name:"Center",position:.c,height:84,focus:.defense)
        XCTAssertTrue(c.commit(to:c.offers(in:l)[0].id,in:l)); XCTAssertFalse(c.advanceYear())
        for year in 1...4 { XCTAssertEqual(c.year,year); for _ in 0..<34 {c.advanceRound()}; XCTAssertEqual(c.season?.phase,.complete); XCTAssertTrue(c.advanceYear()) }
        XCTAssertTrue(c.graduated); XCTAssertGreaterThanOrEqual(c.results.count,104); XCTAssertEqual(Set(c.results.map(\.id)).count,c.results.count); XCTAssertTrue(c.achievements.contains("College graduate")); XCTAssertFalse(c.train(.speed)); XCTAssertFalse(c.advanceYear())
        XCTAssertEqual(c.seasonSummaries.map(\.year),[1,2,3,4])
        XCTAssertEqual(c.seasonSummaries.map(\.games).reduce(0,+),c.results.count)
        XCTAssertEqual(c.seasonSummaries.map { $0.totals.points }.reduce(0,+),c.total.points)
        XCTAssertEqual(c.gameLog().map(\.id),c.results.reversed().map(\.id))
        XCTAssertEqual(c.gameLog(inYear:2).map(\.id),c.results.filter { $0.year == 2 }.reversed().map(\.id))
        XCTAssertTrue(c.gameLog(inYear:5).isEmpty)
        XCTAssertEqual(c.gameLog(inYear:2, source:.simulated),c.results.filter { $0.year == 2 && $0.simulated }.reversed().map { $0 })
        let newest = c.gameLog(inYear:2, source:.simulated)
        let closest = c.gameLog(inYear:2, source:.simulated, order:.closest)
        XCTAssertEqual(Set(closest.map(\.id)),Set(newest.map(\.id)))
        let margins = newest.map { abs($0.teamPoints - $0.opponentPoints) }
        XCTAssertEqual(closest.map(\.scoreMargin),margins.sorted().map(UInt.init))
        for margin in Set(margins) {
            XCTAssertEqual(closest.filter { abs($0.teamPoints - $0.opponentPoints) == margin }.map(\.id),
                           newest.filter { abs($0.teamPoints - $0.opponentPoints) == margin }.map(\.id))
        }
        XCTAssertEqual(c.gameLog(inYear:2, source:.simulated, outcome:.wins, order:.closest),
                       closest.filter { $0.teamPoints > $0.opponentPoints })
        XCTAssertTrue(c.gameLog(inYear:5, order:.closest).isEmpty)
        let scoring = c.gameLog(inYear:2, source:.simulated, order:.scoring)
        XCTAssertEqual(c.gameLog(inYear:2, source:.simulated, outcome:.losses, order:.scoring),
                       scoring.filter { $0.teamPoints < $0.opponentPoints })
        XCTAssertEqual(c.gameLog(inYear:2, source:.simulated, outcome:.wins, order:.scoring),
                       scoring.filter { $0.teamPoints > $0.opponentPoints })
        XCTAssertEqual(Set(scoring.map(\.id)), Set(newest.map(\.id)))
        XCTAssertEqual(scoring.map(\.stats.points), newest.map(\.stats.points).sorted(by: >))
        for points in Set(newest.map(\.stats.points)) {
            XCTAssertEqual(scoring.filter { $0.stats.points == points }.map(\.id),
                           newest.filter { $0.stats.points == points }.map(\.id))
        }
        XCTAssertTrue(c.gameLog(inYear:5, order:.scoring).isEmpty)
        let statistics: [(CareerGameOrder, KeyPath<PlayerBox, Int>)] = [(.rebounding, \.rebounds), (.assisting, \.assists), (.stealing, \.steals), (.ballSecurity, \.turnovers)]
        for (order, statistic) in statistics {
            let sorted = c.gameLog(inYear:2, source:.simulated, order:order)
            XCTAssertEqual(Set(sorted.map(\.id)), Set(newest.map(\.id)))
            XCTAssertEqual(sorted.map { $0.stats[keyPath:statistic] }, newest.map { $0.stats[keyPath:statistic] }.sorted { order == .ballSecurity ? $0 < $1 : $0 > $1 })
            for count in Set(newest.map { $0.stats[keyPath:statistic] }) {
                XCTAssertEqual(sorted.filter { $0.stats[keyPath:statistic] == count }.map(\.id),
                               newest.filter { $0.stats[keyPath:statistic] == count }.map(\.id))
            }
        }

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

    func testExperiencePurchasesPersistAndUpdateAthlete() throws {
        let l = League.generate()
        var c = PlayerCareer(name:"Guard",position:.pg,height:73,focus:.shooting)
        XCTAssertFalse(c.spendExperience(on:.shooting))
        XCTAssertTrue(c.commit(to:c.offers(in:l)[0].id,in:l))
        XCTAssertFalse(c.spendExperience(on:.shooting))
        for _ in 0..<4 {
            let game = try XCTUnwrap(c.season?.next)
            var box = PlayerBox(); box.points = 24; box.makes = 12; box.attempts = 14; box.assists = 7
            XCTAssertTrue(c.record(id:game.id,teamPoints:70,opponentPoints:60,stats:box))
            c.advanceRound()
        }
        let old = c.shooting, xp = c.availableExperience, cost = c.upgradeCost(.shooting), workouts = c.workouts
        XCTAssertTrue(c.spendExperience(on:.shooting))
        XCTAssertEqual(c.shooting,old+1)
        XCTAssertEqual(c.athlete?.shooting,old+1)
        XCTAssertEqual(c.availableExperience,xp-cost)
        XCTAssertEqual(c.workouts,workouts)
        XCTAssertEqual(c,try PlayerCareer.loadSave(JSONEncoder().encode(c)))
    }
    func testCoachTrustRespondsToPerformance() throws {
        let l = League.generate()
        var good = PlayerCareer(name:"Guard",position:.pg,height:73,focus:.speed)
        XCTAssertTrue(good.commit(to:good.offers(in:l)[0].id,in:l))
        var poor = good
        let initial = good.coachTrust
        for _ in 0..<6 {
            let game = try XCTUnwrap(good.season?.next)
            var strong = PlayerBox(); strong.points = 20; strong.makes = 10; strong.attempts = 12; strong.assists = 8
            var weak = PlayerBox(); weak.turnovers = 5
            XCTAssertTrue(good.record(id:game.id,teamPoints:70,opponentPoints:60,stats:strong))
            XCTAssertTrue(poor.record(id:game.id,teamPoints:60,opponentPoints:70,stats:weak))
            good.advanceRound(); poor.advanceRound()
        }
        XCTAssertGreaterThan(good.coachTrust,initial)
        XCTAssertLessThan(poor.coachTrust,initial)
        XCTAssertGreaterThan(good.role.simulatedMinutes,poor.role.simulatedMinutes)
        XCTAssertEqual(good.coachTrust,try PlayerCareer.loadSave(JSONEncoder().encode(good)).coachTrust)
    }
}
