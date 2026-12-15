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

    func testFullDepthChartPromotesStarterAndPreservesRoster() {
        let school = League.generate().schools[0]
        let original = school.depthChart()
        let backup = original[.pg]!.last!
        let overrides = ["PG":backup.id]
        let chart = school.depthChart(overrides:overrides)
        XCTAssertEqual(chart[.pg]?.first,backup)
        XCTAssertEqual(school.lineup(overrides:overrides).first,backup)
        XCTAssertEqual(chart[.pg]!.dropFirst().map(\.id),original[.pg]!.filter { $0.id != backup.id }.map(\.id))
        let combined = school.lineup(overrides:overrides) + school.bench(overrides:overrides)
        XCTAssertEqual(combined.count,school.roster.count)
        XCTAssertEqual(Set(combined.map(\.id)),Set(school.roster.map(\.id)))
        XCTAssertEqual(school.bench(overrides:overrides).count,7)
    }
    func testDepthChartRejectsInvalidPositionAndBreaksTiesByID() {
        var school = League.generate().schools[0]
        for index in school.roster.indices where school.roster[index].position == .pg {
            school.roster[index].shooting = 70
            school.roster[index].speed = 70
            school.roster[index].defense = 70
        }
        let wrongPosition = school.roster.first { $0.position == .c }!.id
        let expected = school.roster.filter { $0.position == .pg }.map(\.id).sorted()
        XCTAssertEqual(school.depthChart(overrides:["PG":wrongPosition])[.pg]?.map(\.id),expected)
        school.roster.reverse()
        XCTAssertEqual(school.depthChart()[.pg]?.map(\.id),expected)
        XCTAssertEqual(school.depthChart(overrides:["PG":"missing"])[.pg]?.map(\.id),expected)
    }

    func testExpandedUniverseStructureAndUniqueIdentities() {
        let league = League.generateExpanded()
        XCTAssertEqual(league.schools.count,364)
        XCTAssertEqual(league.conferences.count,32)
        XCTAssertEqual(Set(league.schools.map(\.id)).count,364)
        XCTAssertEqual(Set(league.schools.map(\.abbreviation)).count,364)
        XCTAssertEqual(Set(league.schools.map(\.name)).count,364)
        let players = league.schools.flatMap(\.roster)
        XCTAssertEqual(players.count,4368)
        XCTAssertEqual(Set(players.map(\.id)).count,4368)
        XCTAssertEqual(Set(players.map(\.name)).count,4368)
        let sizes = league.conferences.map { c in league.schools.filter { $0.conference == c }.count }
        XCTAssertEqual(sizes.filter { $0 == 8 }.count,4)
        XCTAssertEqual(sizes.filter { $0 == 11 }.count,4)
        XCTAssertEqual(sizes.filter { $0 == 12 }.count,24)
        for school in league.schools {
            XCTAssertEqual(school.roster.count,12)
            XCTAssertEqual(Set(school.roster.map(\.number)).count,12)
            XCTAssertEqual(school.starters.map(\.position),Position.allCases)
            XCTAssertTrue(school.roster.allSatisfy { (35...99).contains($0.overall) && $0.potential >= $0.overall && $0.potential <= 99 })
        }
    }
    func testExpandedGeneratorIsDeterministicAndPreservesLegacySchools() throws {
        let legacy = League.generate(seed:19)
        let expanded = League.generateExpanded(seed:19)
        XCTAssertEqual(Array(expanded.schools.prefix(32)),legacy.schools)
        XCTAssertEqual(expanded,League.generateExpanded(seed:19))
        XCTAssertNotEqual(expanded,League.generateExpanded(seed:20))
        XCTAssertEqual(expanded,try JSONDecoder().decode(League.self,from:JSONEncoder().encode(expanded)))
        try expanded.validateCustomLeague()
        try expanded.validateCampaignRoster(allowExpanded:true)
        XCTAssertThrowsError(try expanded.validateCampaignRoster())
    }

    func testCourtDesignCoverageAndStableSchoolBranding() {
        let league = League.generateExpanded()
        XCTAssertEqual(Set(league.schools.map { $0.identity.courtPattern }),Set(0...3))
        XCTAssertEqual(Set(league.schools.map { $0.identity.arena }).count,league.schools.count)
        for original in league.schools {
            let identity = original.identity
            XCTAssertTrue((2400...21600).contains(identity.capacity))
            XCTAssertFalse(identity.tradition.isEmpty)
            XCTAssertFalse(identity.mascotSymbol.isEmpty)
            XCTAssertTrue(identity.arena.hasPrefix(original.name))
            XCTAssertLessThanOrEqual(original.primary,0xFFFFFF)
            XCTAssertLessThanOrEqual(original.secondary,0xFFFFFF)
            var evolved = original
            evolved.roster.reverse()
            evolved.prestige += 1
            XCTAssertEqual(evolved.identity,identity,"Roster and prestige changes must not change arena identity")
        }
    }

    func testSchoolIdentityAndConferenceRivals() throws {
        let league = League.generateExpanded()
        let restored = try JSONDecoder().decode(League.self,from:JSONEncoder().encode(league))
        XCTAssertEqual(league.schools.map(\.identity),restored.schools.map(\.identity))
        XCTAssertEqual(Set(league.schools.map { $0.identity.arena }).count,364)
        for school in league.schools {
            XCTAssertTrue((0...3).contains(school.identity.courtPattern))
            XCTAssertTrue((1820...1975).contains(school.identity.founded))
            let rival = try XCTUnwrap(league.featuredRival(for:school.id))
            XCTAssertNotEqual(rival.id,school.id)
            XCTAssertEqual(rival.conference,school.conference)
        }
        XCTAssertEqual(league.conferenceStyle("Atlantic"),"Atlantic power league")
        XCTAssertNil(league.featuredRival(for:"missing"))
    }
}
