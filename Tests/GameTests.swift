import XCTest
@testable import CollegeBasketballCore
final class GameTests: XCTestCase {
    func testInitialStateAndMovement() {
        var game = Game(); XCTAssertEqual(game.players.count,10); XCTAssertEqual(game.possession,0)
        let start = game.players[0].position; game.input = Vec(1,0); for _ in 0..<20 {game.step(0.05)}
        XCTAssertGreaterThan(game.players[0].position.x,start.x); XCTAssertLessThan(game.gameClock,120)
    }
    func testPassTransfersControl() {
        var game = Game(); game.pass(); XCTAssertNil(game.possession)
        for _ in 0..<25 {game.step(0.05)}
        XCTAssertNotNil(game.possession); XCTAssertNotEqual(game.possession,0); XCTAssertEqual(game.selected,game.possession)
    }
    func testShotResolves() {
        var game = Game(); game.shoot(); XCTAssertEqual(game.attempts,1)
        for _ in 0..<35 {game.step(0.05)}
        XCTAssertNotNil(game.possession); XCTAssertTrue([0,2,3].contains(game.homeScore))
    }
    func testShotClockAndOpponentAI() {
        var game = Game(halfLength: 120)
        for _ in 0..<610 {game.step(0.05)}
        XCTAssertGreaterThan(game.turnovers,0); XCTAssertEqual(game.possession.map {game.players[$0].team},.away)
        for _ in 0..<450 {game.step(0.05)}
        XCTAssertTrue(game.awayScore >= 0); XCTAssertTrue(game.players.allSatisfy{$0.position.x >= 20 && $0.position.x <= 920})
    }
    func testHalfAndOvertime() {
        var game = Game(halfLength: 1)
        for _ in 0..<22 {game.step(0.05)}; XCTAssertEqual(game.half,2)
        for _ in 0..<22 {game.step(0.05)}; XCTAssertEqual(game.half,3); XCTAssertFalse(game.finished)
    }
    func testTimedReleaseAndCancellation() {
        var g = Game(); g.beginShot(); XCTAssertEqual(g.shotMeter,0)
        for _ in 0..<12 {g.step(0.05)}
        XCTAssertEqual(g.shotMeter!,0.6/0.85,accuracy:0.001)
        g.releaseShot(); XCTAssertNil(g.shotMeter); XCTAssertEqual(g.attempts,1)
        XCTAssertTrue(g.lastShotFeedback.contains("Excellent"))
        var cancelled = Game(); cancelled.beginShot(); cancelled.cancelShot(); cancelled.releaseShot(); XCTAssertEqual(cancelled.attempts,0)
    }
    func testSprintConsumesEnergyAndRestRecovers() {
        var g = Game(); g.input = Vec(0,1); g.sprinting = true
        for _ in 0..<80 {g.step(0.05)}
        XCTAssertLessThan(g.players[0].stamina,0.8)
        let energy = g.players[0].stamina; g.input = .zero; g.sprinting = false
        for _ in 0..<40 {g.step(0.05)}
        XCTAssertGreaterThan(g.players[0].stamina,energy)
    }
    func testShootingFoulAndFreeThrows() {
        var g = Game(); g.registerFoul(defender:5,shooter:0,shots:3)
        XCTAssertEqual(g.awayFouls,1); XCTAssertEqual(g.players[5].fouls,1)
        XCTAssertEqual(g.freeThrowsRemaining,3); XCTAssertTrue(g.isHomeFreeThrow)
        let clock = g.gameClock; g.step(0.05); XCTAssertEqual(g.gameClock,clock)
        for _ in 0..<3 {g.shoot(timing:1)}
        XCTAssertEqual(g.freeThrowsRemaining,0); XCTAssertEqual(g.freeThrowsAttempted,3)
        XCTAssertEqual(g.homeScore,g.freeThrowsMade); XCTAssertEqual(g.possession,5)
    }
    func testOpponentFreeThrowsAutomaticallyResolve() {
        var g = Game(); g.registerFoul(defender:0,shooter:5,shots:2)
        for _ in 0..<50 {g.step(0.05)}
        XCTAssertEqual(g.freeThrowsRemaining,0); XCTAssertEqual(g.possession,0)
        XCTAssertTrue((0...2).contains(g.awayScore)); XCTAssertEqual(g.homeFouls,1)
    }
    func testReachInFoulRetainsPossession() {
        var g = Game(); for _ in 0..<400 {g.step(0.05)}
        g.registerFoul(defender:5,shooter:0,shots:0)
        XCTAssertEqual(g.possession,0); XCTAssertEqual(g.freeThrowsRemaining,0)
        XCTAssertGreaterThanOrEqual(g.shotClock,20)
    }
    func testSimulationStaysWithinBounds() {
        for seed in 1...8 {
            var g = Game(seed:UInt64(seed),halfLength:30)
            for tick in 0..<2200 {
                if g.finished {break}
                if g.isHomeFreeThrow {g.shoot(timing:0.8)}
                else if tick%43 == 0 {g.shoot(timing:0.75)}
                else if tick%31 == 0 {g.pass()}
                else if tick%17 == 0 {g.defend()}
                g.input = Vec(sin(Double(tick)/40),cos(Double(tick)/40)); g.sprinting = tick%50 < 15
                g.step(0.05)
                XCTAssertTrue(g.players.allSatisfy { (20...920).contains($0.position.x) && (20...480).contains($0.position.y) && (0.15...1).contains($0.stamina) })
                XCTAssertGreaterThanOrEqual(g.shotClock,0)
            }
        }
    }

    func testSubstitutionPreservesIdentityAndStatistics() {
        let school = League.generate().schools[0]
        var g = Game(home:school)
        g.automaticRotations = false
        let starter = school.starters[0].id
        let reserve = school.bench().first { $0.position == .pg }!.id
        XCTAssertTrue(g.substitute(slot:0,rosterID:reserve))
        XCTAssertEqual(g.players[0].rosterID,reserve)
        XCTAssertEqual(g.players[0].id,0)
        XCTAssertEqual(g.statistics(for:starter),PlayerBox())
        XCTAssertTrue(g.substitute(slot:0,rosterID:starter))
        g.step(0.05)
        XCTAssertFalse(g.substitute(slot:0,rosterID:reserve))
        g.registerFoul(defender:5,shooter:0,shots:1)
        g.shoot(timing:1)
        let oldStats = g.statistics(for:starter)
        let oldSeconds = g.secondsPlayed(for:starter)
        XCTAssertTrue(g.substitute(slot:0,rosterID:reserve))
        XCTAssertEqual(g.statistics(for:starter),oldStats)
        XCTAssertEqual(g.secondsPlayed(for:starter),oldSeconds)
        XCTAssertEqual(g.statistics(for:reserve),PlayerBox())
        XCTAssertTrue(g.substitute(slot:0,rosterID:starter))
        XCTAssertEqual(g.statistics(for:starter),oldStats)
        XCTAssertEqual(g.secondsPlayed(for:starter),oldSeconds)
        XCTAssertEqual(g.substitutionCount,4)
    }
    func testLockedCareerAndWrongPositionCannotSubstitute() {
        let school = League.generate().schools[0]
        let reserve = school.bench().first { $0.position == .pg }!.id
        var career = Game(home:school,lockedPlayer:0)
        XCTAssertFalse(career.substitute(slot:0,rosterID:reserve))
        var regular = Game(home:school)
        XCTAssertFalse(regular.substitute(slot:1,rosterID:reserve))
        XCTAssertFalse(regular.substitute(slot:-1,rosterID:reserve))
        XCTAssertFalse(regular.substitute(slot:0,rosterID:"missing"))
        XCTAssertEqual(regular.substitutionCount,0)
    }
    func testFatiguedStarterRotatesAtPossessionReset() {
        let school = League.generate().schools[0]
        var g = Game(home:school)
        let original = g.players[0].rosterID!
        g.input = Vec(1,0); g.sprinting = true
        for _ in 0..<120 { g.step(0.05) }
        XCTAssertLessThan(g.players[0].stamina,0.58)
        g.registerFoul(defender:5,shooter:0,shots:1)
        g.shoot(timing:1)
        XCTAssertNotEqual(g.players[0].rosterID,original)
        XCTAssertGreaterThan(g.substitutionCount,0)
        XCTAssertNotNil(g.statistics(for:original))
        XCTAssertGreaterThan(g.secondsPlayed(for:original) ?? 0,0)
        XCTAssertEqual(g.players.count,10)
    }

    func testQueuedSubstitutionWaitsForResetAndCanBeCanceled() {
        let school = League.generate().schools[0]
        var g = Game(home:school)
        g.automaticRotations = false
        let starter = g.players[0].rosterID!
        let reserve = school.bench().first { $0.position == .pg }!.id
        g.step(0.05)
        XCTAssertTrue(g.requestSubstitution(slot:0,rosterID:reserve))
        XCTAssertEqual(g.pendingSubstitutions[0],reserve)
        XCTAssertEqual(g.players[0].rosterID,starter)
        g.cancelSubstitution(slot:0)
        XCTAssertTrue(g.pendingSubstitutions.isEmpty)
        XCTAssertTrue(g.requestSubstitution(slot:0,rosterID:reserve))
        g.registerFoul(defender:5,shooter:0,shots:1)
        g.shoot(timing:1)
        XCTAssertEqual(g.players[0].rosterID,reserve)
        XCTAssertTrue(g.pendingSubstitutions.isEmpty)
        XCTAssertEqual(g.substitutionCount,1)
    }
    func testBoxScoreIncludesEveryAthleteAndPreservesTotals() {
        let league = League.generate(), home = league.schools[0], away = league.schools[1]
        var g = Game(home:home,away:away)
        g.automaticRotations = false
        let starter = g.players[0].rosterID!
        let reserve = home.bench().first { $0.position == .pg }!.id
        g.registerFoul(defender:5,shooter:0,shots:1)
        g.shoot(timing:1)
        XCTAssertTrue(g.requestSubstitution(slot:0,rosterID:reserve))
        let rows = g.boxScore(for:.home)
        XCTAssertEqual(rows.count,home.roster.count)
        XCTAssertEqual(rows.filter { $0.active }.count,5)
        XCTAssertEqual(Set(rows.map(\.id)).count,rows.count)
        XCTAssertEqual(rows.reduce(0) { $0 + $1.stats.points },g.homeScore)
        XCTAssertEqual(rows.first { $0.rosterID == starter }?.active,false)
        XCTAssertEqual(rows.first { $0.rosterID == reserve }?.active,true)
        XCTAssertEqual(g.boxScore(for:.away).count,away.roster.count)
        XCTAssertFalse(g.requestSubstitution(slot:5,rosterID:away.bench()[0].id))
    }

    func testFiveFoulReplacementAndNoReentryWhenBackupAvailable() {
        let school = League.generate().schools[0]
        var g = Game(home:school)
        g.automaticRotations = false
        let original = g.players[0].rosterID!
        for _ in 0..<5 {
            g.registerFoul(defender:0,shooter:5,shots:1)
            for _ in 0..<23 { g.step(0.05) }
        }
        XCTAssertNotEqual(g.players[0].rosterID,original)
        XCTAssertEqual(g.statistics(for:original)?.fouls,5)
        XCTAssertFalse(g.requestSubstitution(slot:0,rosterID:original))
        XCTAssertEqual(g.boxScore(for:.home).first { $0.rosterID == original }?.active,false)
    }
    func testFirstHalfFoulTroubleTriggersOptionalRotation() {
        let school = League.generate().schools[0]
        var g = Game(home:school)
        let original = g.players[0].rosterID!
        for _ in 0..<2 {
            g.registerFoul(defender:0,shooter:5,shots:1)
            for _ in 0..<23 { g.step(0.05) }
        }
        XCTAssertNotEqual(g.players[0].rosterID,original)
        var manual = Game(home:school)
        manual.automaticHomeRotations = false
        for _ in 0..<2 {
            manual.registerFoul(defender:0,shooter:5,shots:1)
            for _ in 0..<23 { manual.step(0.05) }
        }
        XCTAssertEqual(manual.players[0].rosterID,original)
    }
    func testBenchPointsUseOriginalStarterStatus() {
        let school = League.generate().schools[0]
        var g = Game(home:school)
        g.automaticRotations = false
        let original = g.players[0].rosterID!
        let backup = school.bench().first { $0.position == .pg }!.id
        XCTAssertTrue(g.substitute(slot:0,rosterID:backup))
        g.registerFoul(defender:5,shooter:0,shots:3)
        for _ in 0..<3 { g.shoot(timing:1) }
        XCTAssertTrue(g.substitute(slot:0,rosterID:original))
        XCTAssertEqual(g.benchPoints(for:.home),g.homeScore)
        XCTAssertEqual(g.starterPoints(for:.home),0)
        XCTAssertEqual(g.boxScore(for:.home).filter { $0.started }.count,5)
        XCTAssertEqual(g.boxScore(for:.home).first { $0.rosterID == backup }?.started,false)
    }

    func testPlaybooksChangeCourtSpacingAndDefensiveTargets() throws {
        var g = Game()
        let normal = g.formation(.home,attacking:true)
        let man = try XCTUnwrap(g.defensiveTarget(for:1))
        XCTAssertTrue(g.setPlaybook(offense:.spread,defense:.zone))
        let spread = g.formation(.home,attacking:true)
        XCTAssertGreaterThan(spread[4].y,normal[4].y)
        XCTAssertGreaterThan(spread[3].x,normal[3].x)
        XCTAssertNotEqual(g.defensiveTarget(for:1),man)
        let zone = g.formation(.home,attacking:false)
        XCTAssertEqual(zone.count,5)
        XCTAssertEqual(zone[0].x,zone[1].x)
        XCTAssertTrue(zone[2...4].allSatisfy { $0.x < zone[0].x })
        XCTAssertTrue(g.setPlaybook(offense:.highLow,defense:.pressure))
        let post = g.formation(.home,attacking:true)
        XCTAssertEqual(post[3].y,250)
        XCTAssertLessThan(post[4].distance(post[3]),200)
        XCTAssertNotEqual(g.defensiveTarget(for:1),man)
    }
    func testPlaybookChangesAffectLiveMovementAndPreservePlayerCareer() {
        var normal = Game(seed:17)
        var spread = normal
        XCTAssertTrue(spread.setPlaybook(offense:.spread,defense:.zone))
        for _ in 0..<40 { normal.step(0.05); spread.step(0.05) }
        XCTAssertNotEqual(normal.players[4].position,spread.players[4].position)
        XCTAssertEqual(normal.gameClock,spread.gameClock)
        XCTAssertTrue(spread.players.allSatisfy { (20...920).contains($0.position.x) && (20...480).contains($0.position.y) })
        var career = Game(lockedPlayer:0)
        XCTAssertFalse(career.setPlaybook(offense:.highLow,defense:.pressure))
        XCTAssertEqual(career.homeOffense,.balanced)
        XCTAssertEqual(career.homeDefense,.man)
    }

    func testPickAndRollLifecycle() throws {
        var g = Game(seed:17)
        XCTAssertTrue(g.canCallScreen)
        XCTAssertTrue(g.callScreen())
        let screener = try XCTUnwrap(g.screeningPlayer)
        XCTAssertTrue([3,4].contains(screener))
        XCTAssertEqual(g.screenPhase,.approaching)
        XCTAssertFalse(g.callScreen())
        let start = g.players[screener].position
        var planted = false
        for _ in 0..<120 {
            g.step(0.05)
            if g.screenPhase == .planted { planted = true }
            if g.screenPhase == .rolling { break }
        }
        XCTAssertTrue(planted)
        XCTAssertEqual(g.screenPhase,.rolling)
        XCTAssertNotEqual(g.players[screener].position,start)
        XCTAssertTrue(g.canRollPass)
        XCTAssertTrue(g.passToRoller())
        XCTAssertNil(g.possession)
        XCTAssertFalse(g.canRollPass)
        XCTAssertFalse(g.callScreen())
        for _ in 0..<35 { g.step(0.05) }
        XCTAssertNil(g.screenPhase)
        XCTAssertTrue(g.players.allSatisfy { (20...920).contains($0.position.x) && (20...480).contains($0.position.y) })
    }
    func testScreenCancelsOnShotOrFoulAndIsUnavailableInCareer() {
        var g = Game()
        XCTAssertTrue(g.callScreen())
        g.shoot()
        XCTAssertNil(g.screenPhase)
        XCTAssertFalse(g.canCallScreen)
        var foul = Game()
        XCTAssertTrue(foul.callScreen())
        foul.registerFoul(defender:5,shooter:0,shots:2)
        XCTAssertNil(foul.screenPhase)
        XCTAssertFalse(foul.canCallScreen)
        var career = Game(lockedPlayer:0)
        XCTAssertFalse(career.callScreen())
        XCTAssertFalse(career.passToRoller())
    }

    func testFullCourtPressStartsOpponentInBackcourt() {
        var normal = Game(seed:17,halfLength:2)
        var pressed = normal
        XCTAssertTrue(pressed.setPlaybook(offense:.balanced,defense:.fullCourtPress))
        for _ in 0..<41 { normal.step(0.05); pressed.step(0.05) }
        XCTAssertEqual(pressed.half,2)
        XCTAssertEqual(pressed.possession,5)
        XCTAssertGreaterThan(pressed.players[5].position.x,750)
        XCTAssertGreaterThan(pressed.players[5].position.x,normal.players[5].position.x)
        XCTAssertTrue(pressed.pressureDefense)
        XCTAssertNotEqual(pressed.defensiveTarget(for:1),normal.defensiveTarget(for:1))
        let initialEnergy = pressed.players[1].stamina
        for _ in 0..<15 { pressed.step(0.05) }
        XCTAssertLessThan(pressed.players[1].stamina,initialEnergy)
        XCTAssertTrue(pressed.players.allSatisfy { (20...920).contains($0.position.x) && (20...480).contains($0.position.y) })
    }
    func testPressTrapsOnlyInBackcourtNearSideline() {
        var g = Game()
        XCTAssertTrue(g.setPlaybook(offense:.balanced,defense:.fullCourtPress))
        XCTAssertEqual(g.pressTrapSlots(handler:5,position:Vec(800,60)),[0,1])
        XCTAssertEqual(g.pressTrapSlots(handler:7,position:Vec(800,440)),[2,0])
        XCTAssertTrue(g.pressTrapSlots(handler:5,position:Vec(800,250)).isEmpty)
        XCTAssertTrue(g.pressTrapSlots(handler:5,position:Vec(300,60)).isEmpty)
        XCTAssertTrue(g.pressTrapSlots(handler:0,position:Vec(800,60)).isEmpty)
        XCTAssertTrue(g.setPlaybook(offense:.balanced,defense:.man))
        XCTAssertTrue(g.pressTrapSlots(handler:5,position:Vec(800,60)).isEmpty)
    }

    func testTimeoutFreezesClocksAndRecoversEnergy() {
        var g = Game(seed:17)
        g.input = Vec(0,1); g.sprinting = true
        for _ in 0..<35 { g.step(0.05) }
        let energy = g.players[g.selected].stamina
        let clock = g.gameClock, shot = g.shotClock, possession = g.possession
        let score = g.homeScore
        XCTAssertTrue(g.callTimeout())
        XCTAssertEqual(g.homeTimeoutsRemaining,3)
        XCTAssertTrue(g.timeoutActive)
        XCTAssertGreaterThan(g.players[g.selected].stamina,energy)
        XCTAssertFalse(g.callTimeout())
        XCTAssertFalse(g.canPass)
        XCTAssertFalse(g.canShoot)
        g.pass(); g.shoot(); g.defend()
        for _ in 0..<60 { g.step(0.05) }
        XCTAssertEqual(g.gameClock,clock)
        XCTAssertEqual(g.shotClock,shot)
        XCTAssertEqual(g.possession,possession)
        XCTAssertEqual(g.homeScore,score)
        XCTAssertTrue(g.setPlaybook(offense:.highLow,defense:.zone))
        XCTAssertTrue(g.endTimeout())
        XCTAssertFalse(g.timeoutActive)
        g.step(0.05)
        XCTAssertLessThan(g.gameClock,clock)
        XCTAssertLessThan(g.shotClock,shot)
    }
    func testTimeoutBudgetAndEligibility() {
        var g = Game()
        for remaining in stride(from:3,through:0,by:-1) {
            XCTAssertTrue(g.callTimeout())
            XCTAssertEqual(g.homeTimeoutsRemaining,remaining)
            XCTAssertTrue(g.endTimeout())
        }
        XCTAssertFalse(g.callTimeout())
        XCTAssertFalse(g.endTimeout())
        var career = Game(lockedPlayer:0)
        XCTAssertFalse(career.callTimeout())
        var passing = Game()
        passing.pass()
        XCTAssertFalse(passing.callTimeout())
        var defense = Game(halfLength:2)
        for _ in 0..<41 { defense.step(0.05) }
        XCTAssertEqual(defense.possession,5)
        XCTAssertFalse(defense.callTimeout())
        var freeThrow = Game()
        freeThrow.registerFoul(defender:5,shooter:0,shots:2)
        XCTAssertFalse(freeThrow.callTimeout())
    }
    func testTimeoutEnablesImmediateSubstitution() throws {
        let league = League.generate()
        let home = league.schools[0], away = league.schools[1]
        var g = Game(home:home,away:away)
        g.automaticHomeRotations = false
        let slot = try XCTUnwrap((0..<5).first { !(g.reserves[$0] ?? []).isEmpty })
        let reserve = try XCTUnwrap(g.reserves[slot]?.first?.player.rosterID)
        g.step(0.05)
        XCTAssertFalse(g.canSubstitute)
        XCTAssertTrue(g.callTimeout())
        XCTAssertTrue(g.canSubstitute)
        XCTAssertTrue(g.requestSubstitution(slot:slot,rosterID:reserve))
        XCTAssertEqual(g.players[slot].rosterID,reserve)
        XCTAssertTrue(g.endTimeout())
        XCTAssertEqual(g.homeTimeoutsRemaining,3)
    }

    func testArcadeTimingIsMoreForgivingAndDifficultyAware() {
        let original = Game()
        let rookie = Game(difficulty:.rookie,arcade:true)
        let standard = Game(arcade:true)
        let expert = Game(difficulty:.expert,arcade:true)
        XCTAssertGreaterThan(rookie.greenWindow,standard.greenWindow)
        XCTAssertGreaterThan(standard.greenWindow,expert.greenWindow)
        XCTAssertLessThan(standard.shotMeterDuration,original.shotMeterDuration)
        XCTAssertGreaterThan(standard.releaseQuality(at:0),original.releaseQuality(at:0))
        XCTAssertEqual(standard.releaseQuality(at:0.57),1)
        XCTAssertLessThan(expert.releaseQuality(at:0.57),1)
        XCTAssertEqual(standard.releaseQuality(at:Double.nan),0)
        var g = standard
        g.beginShot()
        for _ in 0..<9 { g.step(0.05) }
        XCTAssertEqual(g.shotMeter!,0.45/0.68,accuracy:0.001)
        g.releaseShot()
        XCTAssertEqual(g.attempts,1)
        XCTAssertTrue(g.lastShotFeedback.contains("Excellent"))
    }
    func testArcadeSprintIsFasterAndConsumesLessEnergy() {
        var classic = Game()
        var arcade = Game(arcade:true)
        let start = classic.players[0].position
        classic.input = Vec(1,0); classic.sprinting = true
        arcade.input = Vec(1,0); arcade.sprinting = true
        for _ in 0..<10 { classic.step(0.05); arcade.step(0.05) }
        XCTAssertGreaterThan(arcade.players[0].position.distance(start),classic.players[0].position.distance(start))
        XCTAssertGreaterThan(arcade.players[0].stamina,classic.players[0].stamina)
    }

    func testMatchAchievementsAreCompletionGatedAndPersistWithoutDuplicates() throws {
        var stats = PlayerBox(); stats.makes = 7; stats.attempts = 10; stats.assists = 10; stats.rebounds = 15; stats.steals = 5
        XCTAssertTrue(MatchAchievement.earned(finished:false,home:70,away:50,stats:stats,dunks:1,stage:.nationalFinal).isEmpty)
        let earned = MatchAchievement.earned(finished:true,home:70,away:50,stats:stats,dunks:1,stage:.nationalFinal)
        XCTAssertTrue(earned.isSuperset(of:[.firstFinish,.firstWin,.blowout,.sharpShooter,.ballMovement,.glassCleaner,.pickpocket,.slamTime,.nationalChampion]))
        XCTAssertFalse(earned.contains(.thriller))
        XCTAssertFalse(earned.contains(.conferenceChampion))
        var cabinet = AchievementCabinet()
        XCTAssertEqual(cabinet.unlock(earned),earned)
        XCTAssertTrue(cabinet.unlock(earned).isEmpty)
        XCTAssertEqual(try JSONDecoder().decode(AchievementCabinet.self,from:JSONEncoder().encode(cabinet)),cabinet)
        XCTAssertFalse(MatchAchievement.earned(finished:true,home:50,away:70,stats:stats,dunks:0,stage:.nationalFinal).contains(.nationalChampion))
    }
    func testDunkEligibilityRequiresRimEnergyAndSprint() {
        XCTAssertTrue(Game.dunkEligible(distance:60,stamina:0.8,contest:0.4,sprinting:true))
        XCTAssertFalse(Game.dunkEligible(distance:71,stamina:0.8,contest:0.4,sprinting:true))
        XCTAssertFalse(Game.dunkEligible(distance:60,stamina:0.3,contest:0.4,sprinting:true))
        XCTAssertFalse(Game.dunkEligible(distance:60,stamina:0.8,contest:0.8,sprinting:true))
        XCTAssertFalse(Game.dunkEligible(distance:60,stamina:0.8,contest:0.4,sprinting:false))
        XCTAssertFalse(Game(arcade:true).canDunk)
    }

    func testExpandedAchievementLifetimeCountersAndBadgeTiers() throws {
        var cabinet = AchievementCabinet()
        var stats = PlayerBox(); stats.points = 30; stats.makes = 12; stats.attempts = 15; stats.freeThrowsMade = 3
        stats.assists = 10; stats.steals = 5
        let id = UUID()
        XCTAssertTrue(cabinet.recordMatch(id:id,finished:false,home:30,away:20,stats:stats,dunks:2,stage:.exhibition).isEmpty)
        XCTAssertEqual(cabinet.totals[.games],0)
        let first = cabinet.recordMatch(id:id,finished:true,home:30,away:20,stats:stats,dunks:2,stage:.exhibition)
        XCTAssertTrue(first.contains(.points30)); XCTAssertTrue(first.contains(.threes3)); XCTAssertTrue(first.contains(.dunks2))
        XCTAssertTrue(cabinet.recordMatch(id:id,finished:true,home:30,away:20,stats:stats,dunks:2,stage:.exhibition).isEmpty)
        XCTAssertEqual(cabinet.totals[.games],1)
        for _ in 0..<4 { cabinet.recordMatch(id:UUID(),finished:true,home:30,away:20,stats:stats,dunks:2,stage:.exhibition) }
        XCTAssertEqual(cabinet.totals[.threes],15)
        XCTAssertTrue(cabinet.unlocked.contains(.lifegames5))
        XCTAssertEqual(SkillBadge.dunker.tier(in:cabinet.totals),.silver)
        XCTAssertEqual(cabinet,try JSONDecoder().decode(AchievementCabinet.self,from:JSONEncoder().encode(cabinet)))
    }
    func testAchievementProgressAndLegacyCabinet() throws {
        let old = Data("{\"unlocked\":[\"firstWin\"]}".utf8)
        let cabinet = try JSONDecoder().decode(AchievementCabinet.self,from:old)
        XCTAssertTrue(cabinet.unlocked.contains(.firstWin))
        XCTAssertEqual(cabinet.totals[.games],0)
        var stats = PlayerBox(); stats.points = 15
        let live = AchievementTotals.match(finished:false,home:15,away:5,stats:stats,dunks:0,stage:.exhibition)
        XCTAssertTrue(cabinet.progressNotices(previous:AchievementTotals(),current:live).contains { $0.contains("Thirty Ball") })
        XCTAssertTrue(cabinet.progressNotices(previous:live,current:live).isEmpty)
    }

    func testCrossoverBurstAndCooldown() {
        var game = Game(arcade:true)
        XCTAssertTrue(game.canCrossover)
        let start = game.players[0].position
        let energy = game.players[0].stamina
        XCTAssertTrue(game.crossover())
        XCTAssertTrue(game.crossingOver)
        XCTAssertLessThan(game.players[0].stamina,energy)
        XCTAssertFalse(game.crossover())
        for _ in 0..<5 { game.step(0.05) }
        XCTAssertGreaterThan(game.players[0].position.x,start.x+30)
        XCTAssertGreaterThan(abs(game.players[0].position.y-start.y),10)
        for _ in 0..<30 { game.step(0.05) }
        XCTAssertFalse(game.crossingOver)
        XCTAssertEqual(game.crossoverCooldown,0,accuracy:0.001)
        XCTAssertFalse(Game().canCrossover)
    }
    func testCrossoverCancelsOnPassAndShot() {
        var game = Game(arcade:true)
        XCTAssertTrue(game.crossover())
        game.pass()
        XCTAssertFalse(game.crossingOver)
        var shooter = Game(arcade:true)
        XCTAssertTrue(shooter.crossover())
        shooter.shoot(timing:1)
        XCTAssertFalse(shooter.crossingOver)
        XCTAssertEqual(shooter.attempts,1)
    }
}
