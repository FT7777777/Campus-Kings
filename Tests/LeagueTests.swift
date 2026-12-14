import XCTest
@testable import CollegeBasketballCore
final class LeagueTests: XCTestCase {
    func testLeagueStructure() {
        let league = League.generate()
        XCTAssertEqual(league.schools.count,32); XCTAssertEqual(league.conferences.count,4)
        XCTAssertEqual(Set(league.schools.map(\.id)).count,32)
        let players = league.schools.flatMap(\.roster)
        XCTAssertEqual(players.count,384); XCTAssertEqual(Set(players.map(\.id)).count,384); XCTAssertEqual(Set(players.map(\.name)).count,384)
        for conference in league.conferences { XCTAssertEqual(league.schools.filter{$0.conference == conference}.count,8) }
        for school in league.schools {
            XCTAssertEqual(school.roster.count,12); XCTAssertEqual(Set(school.roster.map(\.number)).count,12)
            XCTAssertEqual(school.starters.map(\.position),Position.allCases)
            XCTAssertTrue(school.roster.allSatisfy{ (35...99).contains($0.shooting) && (35...99).contains($0.speed) && (35...99).contains($0.defense) && $0.potential >= $0.overall && $0.potential <= 99 })
        }
    }
    func testDeterministicGenerationAndCoding() throws {
        let a = League.generate(seed:19), b = League.generate(seed:19)
        XCTAssertEqual(a,b); XCTAssertNotEqual(a,League.generate(seed:20))
        XCTAssertEqual(a,try JSONDecoder().decode(League.self,from:JSONEncoder().encode(a)))
        XCTAssertEqual(League.generate(seed:0),League.generate(seed:0))
    }
    func testDepthChartAndMatchIntegration() {
        let league = League.generate(), home = league.schools[4], away = league.schools[19]
        let bench = home.roster.first { $0.position == .pg && $0.id != home.starters[0].id }!
        let lineup = [Position.pg.rawValue:bench.id]
        XCTAssertEqual(home.lineup(overrides:lineup)[0],bench)
        XCTAssertEqual(home.lineup(overrides:["PG":away.starters[0].id]),home.starters)
        var game = Game(home:home,away:away,homeLineup:lineup)
        XCTAssertEqual(game.homeName,home.name); XCTAssertEqual(game.awayName,away.name)
        XCTAssertEqual(game.players[0].name,bench.name); XCTAssertEqual(game.players[0].number,bench.number)
        XCTAssertEqual(game.players[0].shooting,Double(bench.shooting)/100)
        XCTAssertEqual(game.players[0].speed,100+Double(bench.speed)*1.35)
        XCTAssertEqual(game.players[0].defense,Double(bench.defense)/100)
        XCTAssertEqual(game.players[5].name,away.starters[0].name)
        XCTAssertEqual(game.status,"\(home.name) ball")
        for _ in 0..<610 { game.step(0.05) }
        XCTAssertTrue(game.status.contains(away.name) || game.turnovers > 0)
    }
    func testSavedSettingsNormalizeAndRoundTrip() throws {
        let league = League.generate(); var settings = ExhibitionSettings()
        settings.homeID = "unknown"; settings.awayID = "NBR"; settings.normalize(in:league)
        XCTAssertNotEqual(settings.homeID,settings.awayID); XCTAssertNotNil(league.school(settings.homeID)); XCTAssertNotNil(league.school(settings.awayID))
        settings.depthCharts[settings.homeID] = ["PG":league.school(settings.homeID)!.starters[0].id]
        XCTAssertEqual(settings,try JSONDecoder().decode(ExhibitionSettings.self,from:JSONEncoder().encode(settings)))
    }
}
