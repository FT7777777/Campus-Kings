import XCTest
@testable import CollegeBasketballCore
final class CustomizationTests: XCTestCase {
    func testArchiveRoundTripAndPlayedGame() throws {
        var league = League.generate()
        league.schools[0].name = "Custom University"; league.schools[0].mascot = "Comets"; league.schools[0].primary = 0x123456
        let id = league.schools[0].starters[0].id
        let i = league.schools[0].roster.firstIndex{$0.id == id}!
        league.schools[0].roster[i].name = "Custom Athlete"; league.schools[0].roster[i].shooting = 99; league.schools[0].roster[i].potential = 99
        let loaded = try LeagueArchive.load(LeagueArchive(league:league).encode())
        XCTAssertEqual(loaded,league)
        let game = Game(home:loaded.schools[0],away:loaded.schools[16],homeLineup:["PG":id])
        XCTAssertEqual(game.homeName,"Custom University"); XCTAssertEqual(game.players[0].name,"Custom Athlete"); XCTAssertEqual(game.players[0].shooting,0.99)
    }
    func testRejectInvalidArchive() throws {
        let valid = League.generate(); var league = valid
        league.schools[0].roster[1].number = league.schools[0].roster[0].number
        XCTAssertThrowsError(try LeagueArchive(league:league).encode())
        XCTAssertThrowsError(try LeagueArchive.load(JSONEncoder().encode(LeagueArchive(league:league))))
        league = valid; league.schools[0].roster.removeAll{$0.position == .pg}
        XCTAssertThrowsError(try league.validateCustomLeague())
        league = valid; league.schools[0].roster[0].shooting = Int.max
        XCTAssertThrowsError(try league.validateCustomLeague())
        league = valid; league.schools[0].conference = league.schools[8].conference
        XCTAssertThrowsError(try league.validateCustomLeague())
        XCTAssertThrowsError(try LeagueArchive.load(Data(repeating:0,count:2_000_001)))
        XCTAssertThrowsError(try LeagueArchive.load(Data("{\"version\":2}".utf8)))
    }
    func testConferenceEditingAndFullSeason() throws {
        var league = League.generate(); let other = league.schools[8].conference
        try league.renameConference("Atlantic",to:"Coastal")
        try league.swapConferences(league.schools[0].id,league.schools[8].id)
        XCTAssertEqual(league.schools[0].conference,other); XCTAssertEqual(league.schools[8].conference,"Coastal")
        try league.validateCustomLeague()
        var season = Season(league:league,user:league.schools[0].id)
        for _ in 0..<33 { season.simulateRound() }
        XCTAssertEqual(season.phase,.complete); XCTAssertNotNil(season.champion)
    }
    func testDifficultyAndLegacySettings() throws {
        let old = Data("{\"homeID\":\"NBR\",\"awayID\":\"RWS\",\"depthCharts\":{}}".utf8)
        var settings = try JSONDecoder().decode(ExhibitionSettings.self,from:old)
        XCTAssertNil(settings.difficulty); XCTAssertEqual(settings.effectiveMinutes,2)
        settings.difficulty = .expert; settings.courtStyle = .team; settings.exhibitionMinutes = 10
        XCTAssertEqual(try JSONDecoder().decode(ExhibitionSettings.self,from:JSONEncoder().encode(settings)),settings)
        let easy = Game(difficulty:.rookie), standard = Game(), hard = Game(difficulty:.expert)
        XCTAssertEqual(easy.players[0].shooting,hard.players[0].shooting)
        XCTAssertLessThan(easy.players[5].shooting,standard.players[5].shooting); XCTAssertLessThan(standard.players[5].shooting,hard.players[5].shooting)
        XCTAssertLessThan(easy.players[5].speed,hard.players[5].speed); XCTAssertLessThan(easy.players[5].defense,hard.players[5].defense)
    }
    func testCustomSchoolPersistsCareerAndDynastySnapshots() throws {
        var league = League.generate(); let id = league.schools[0].id
        league.schools[0].name = "Custom College"; try league.renameConference("Atlantic",to:"Coastal")
        let dynasty = Dynasty(league:league,user:id)
        let restored = try JSONDecoder().decode(Dynasty.self,from:JSONEncoder().encode(dynasty))
        XCTAssertEqual(restored.school.name,"Custom College")
        var career = PlayerCareer(name:"Player",position:.pg,height:74,focus:.shooting)
        let target = career.offers(in:league)[0].id
        XCTAssertTrue(career.commit(to:target,in:league))
        for _ in 0..<33 { career.advanceRound() }
        XCTAssertTrue(career.advanceYear()); XCTAssertEqual(career.season?.league.school(id)?.name,"Custom College"); XCTAssertEqual(career.season?.league.school(id)?.conference,"Coastal")
    }

    func testExpandedArchiveAndRealignment() throws {
        var league = League.generateExpanded()
        let id = "X001"
        let originalConference = try XCTUnwrap(league.school(id)?.conference)
        try league.renameConference(originalConference,to:"New Frontier")
        try league.swapConferences(id,"NBR")
        XCTAssertEqual(league.school("NBR")?.conference,"New Frontier")
        XCTAssertEqual(league.school(id)?.conference,"Atlantic")
        let archive = LeagueArchive(league:league)
        XCTAssertEqual(archive.version,2)
        XCTAssertEqual(try LeagueArchive.load(archive.encode()),league)
        let season = Season(league:league,user:id)
        XCTAssertEqual(season.games.count,4732)
        try season.validateSave()
        league.schools.removeLast()
        XCTAssertThrowsError(try league.validateCustomLeague())
    }
}
