import Foundation
import XCTest
@testable import CollegeBasketballCore

final class ReleaseTests: XCTestCase {
    private func altered<T: Encodable>(_ value: T, _ change: (inout [String:Any]) -> Void) throws -> Data {
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String:Any])
        change(&object)
        return try JSONSerialization.data(withJSONObject:object)
    }
    func testSeasonSaveAtEveryPhase() throws {
        var season = Season(league:.generate(),user:"NBR")
        while true {
            XCTAssertEqual(try Season.loadSave(JSONEncoder().encode(season)), season)
            if season.phase == .complete { break }
            season.simulateRound()
        }
    }
    func testRejectMalformedSeason() throws {
        let season = Season(league:.generate(),user:"NBR")
        XCTAssertThrowsError(try Season.loadSave(altered(season) { $0["round"] = 99 }))
        XCTAssertThrowsError(try Season.loadSave(altered(season) { $0["user"] = "missing" }))
        XCTAssertThrowsError(try Season.loadSave(altered(season) { $0["games"] = [] }))
        XCTAssertThrowsError(try Season.loadSave(altered(season) { object in
            var games = object["games"] as! [[String:Any]]
            games[0]["homeScore"] = 90
            object["games"] = games
        }))
    }
    func testPlayedCurrentRoundAndScoreGuard() throws {
        var season = Season(league:.generate(),user:"NBR")
        let game = try XCTUnwrap(season.next)
        XCTAssertFalse(season.record(id:game.id,userPoints:Int.max,opponentPoints:2))
        XCTAssertTrue(season.record(id:game.id,userPoints:75,opponentPoints:62))
        XCTAssertEqual(try Season.loadSave(JSONEncoder().encode(season)),season)
    }
    func testDynastySaveAfterOffseasons() throws {
        var dynasty = Dynasty(league:.generate(),user:"NBR")
        for _ in 0..<3 {
            dynasty.finishSeason(); XCTAssertTrue(dynasty.openPortal()); XCTAssertTrue(dynasty.advanceYear())
            XCTAssertEqual(try Dynasty.loadSave(JSONEncoder().encode(dynasty)),dynasty)
        }
        XCTAssertThrowsError(try Dynasty.loadSave(altered(dynasty) { $0["points"] = -1 }))
    }
    func testCareerSettingsAndSave() throws {
        let league = League.generate()
        var career = PlayerCareer(name:"Rookie",position:.pg,height:75,focus:.speed)
        XCTAssertEqual(try PlayerCareer.loadSave(JSONEncoder().encode(career)),career)
        XCTAssertTrue(career.commit(to:try XCTUnwrap(career.offers(in:league).first?.id),in:league))
        var global = ExhibitionSettings(); global.leftHanded = true; global.soundEffects = false; global.crowdAudio = false; global.haptics = false; global.reducedMotion = true; global.difficulty = .expert
        let settings = career.matchSettings(inheriting:global)
        XCTAssertEqual(settings.leftHanded,true); XCTAssertEqual(settings.soundEffects,false); XCTAssertEqual(settings.crowdAudio,false); XCTAssertEqual(settings.haptics,false); XCTAssertEqual(settings.reducedMotion,true); XCTAssertEqual(settings.difficulty,.expert)
        XCTAssertEqual(settings.depthCharts[try XCTUnwrap(career.schoolID)]?["PG"],"CAREER-USER")
        for _ in 0..<4 { while career.season?.phase != .complete { career.advanceRound() }; XCTAssertTrue(career.advanceYear()); XCTAssertEqual(try PlayerCareer.loadSave(JSONEncoder().encode(career)),career) }
        XCTAssertThrowsError(try PlayerCareer.loadSave(altered(career) { $0["year"] = 7 }))
    }
}
