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

    func testCareerObjectivesAndHistoryUseRecordedResults() throws {
        let l = League.generate()
        var c = PlayerCareer(name:"Point Guard",position:.pg,height:74,focus:.speed)
        XCTAssertTrue(c.objectives.isEmpty); XCTAssertTrue(c.seasonHistory.isEmpty)
        XCTAssertTrue(c.commit(to:try XCTUnwrap(c.offers(in:l).first?.id),in:l))
        XCTAssertEqual(c.seasonHistory.first?.games,0)
        let game = try XCTUnwrap(c.season?.next)
        var box = PlayerBox(); box.points = 12; box.makes = 6; box.attempts = 8; box.assists = 10
        XCTAssertTrue(c.record(id:game.id,teamPoints:70,opponentPoints:60,stats:box))
        XCTAssertEqual(c.objectives.first { $0.id == "position" }?.progress,10)
        XCTAssertEqual(c.seasonHistory.first?.pointsPerGame,12)
        XCTAssertEqual(c.seasonHistory.first?.wins,1)
        XCTAssertEqual(c.seasonHistory.first?.played,1)
        c.advanceRound(); c.advanceRound()
        XCTAssertEqual(c.seasonHistory.first?.games,2)
        XCTAssertEqual(c.seasonHistory.first?.played,1)
        let restored = try PlayerCareer.loadSave(JSONEncoder().encode(c))
        XCTAssertEqual(restored.objectives,c.objectives)
        XCTAssertEqual(restored.seasonHistory,c.seasonHistory)
    }
    func testSeasonHistorySurvivesYearTransition() throws {
        let l = League.generate()
        var c = PlayerCareer(name:"Center",position:.c,height:84,focus:.defense)
        XCTAssertTrue(c.commit(to:try XCTUnwrap(c.offers(in:l).first?.id),in:l))
        while c.season?.phase != .complete { c.advanceRound() }
        let history = try XCTUnwrap(c.seasonHistory.first)
        XCTAssertGreaterThanOrEqual(history.games,26)
        XCTAssertTrue(c.advanceYear())
        XCTAssertEqual(c.seasonHistory.first,history)
        XCTAssertEqual(c.seasonHistory.last?.games,0)
        XCTAssertEqual(c.objectives.first { $0.id == "position" }?.progress,0)
        XCTAssertEqual(c.objectives.first { $0.id == "position" }?.target,150)
    }

    func testDraftProjectionRequiresTenAppearancesAndRewardsProduction() throws {
        let l = League.generate()
        var good = PlayerCareer(name:"Guard",position:.pg,height:74,focus:.speed)
        XCTAssertEqual(good.scoutingReport.projection,.unscouted)
        XCTAssertTrue(good.commit(to:try XCTUnwrap(good.offers(in:l).first?.id),in:l))
        var poor = good
        for i in 0..<10 {
            let game = try XCTUnwrap(good.season?.next)
            var strong = PlayerBox(); strong.points = 20; strong.makes = 10; strong.attempts = 12; strong.assists = 12; strong.steals = 3
            var weak = PlayerBox(); weak.turnovers = 5
            XCTAssertTrue(good.record(id:game.id,teamPoints:70,opponentPoints:60,stats:strong))
            XCTAssertTrue(poor.record(id:game.id,teamPoints:60,opponentPoints:70,stats:weak))
            if i < 9 { XCTAssertEqual(good.scoutingReport.projection,.unscouted) }
            good.advanceRound(); poor.advanceRound()
        }
        XCTAssertNotEqual(good.scoutingReport.projection,.unscouted)
        XCTAssertGreaterThan(good.scoutingReport.grade,poor.scoutingReport.grade)
        XCTAssertEqual(good.scoutingReport,try PlayerCareer.loadSave(JSONEncoder().encode(good)).scoutingReport)
    }
    func testScoutingStrengthsReflectTraining() throws {
        var c = PlayerCareer(name:"Guard",position:.sg,height:76,focus:.shooting)
        XCTAssertFalse(c.scoutingReport.strengths.contains("Shooting"))
        for _ in 0..<3 { XCTAssertTrue(c.train(.shooting)) }
        XCTAssertTrue(c.scoutingReport.strengths.contains("Shooting"))
        XCTAssertTrue(c.scoutingReport.developmentNeeds.contains("Defense"))
        XCTAssertEqual(c.scoutingReport.projection,.unscouted)
    }
}
