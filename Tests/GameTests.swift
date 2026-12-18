import XCTest
@testable import CollegeBasketballCore
final class GameTests: XCTestCase {
    func testLateGameCoachingPolicy() {
        XCTAssertTrue(Game.shouldUseOpponentTimeout(half:2,seconds:20,deficit:4))
        XCTAssertFalse(Game.shouldUseOpponentTimeout(half:1,seconds:20,deficit:4))
        XCTAssertFalse(Game.shouldUseOpponentTimeout(half:2,seconds:20,deficit:0))
        XCTAssertTrue(Game.shouldFoulLate(half:2,seconds:12,deficit:3,shotClock:15))
        XCTAssertFalse(Game.shouldFoulLate(half:2,seconds:12,deficit:3,shotClock:8))
        XCTAssertFalse(Game.shouldFoulLate(half:2,seconds:30,deficit:3,shotClock:30))
        XCTAssertFalse(Game.shouldFoulLate(half:2,seconds:12,deficit:7,shotClock:15))
    }
    func testOpponentTimeoutAutomaticallyResumesWithoutClockLoss() {
        var game = Game()
        XCTAssertFalse(game.callOpponentTimeout())
        game.registerFoul(defender:5,shooter:0,shots:1)
        game.shoot(timing:1)
        XCTAssertTrue(game.callOpponentTimeout())
        XCTAssertEqual(game.awayTimeoutsRemaining,3)
        XCTAssertEqual(game.homeTimeoutsRemaining,4)
        XCTAssertEqual(game.timeoutTeam,.away)
        let clock = game.gameClock, shot = game.shotClock
        for _ in 0..<36 { game.step(0.05) }
        XCTAssertEqual(game.gameClock,clock)
        XCTAssertEqual(game.shotClock,shot)
        if game.timeoutActive { game.step(0.05) }
        XCTAssertFalse(game.timeoutActive)
        XCTAssertNil(game.timeoutTeam)
        game.step(0.05)
        XCTAssertLessThan(game.gameClock,clock)
    }
    func testDribblingPastSidelineTriggersInbound() {
        var game = Game()
        game.input = Vec(0,1)
        for _ in 0..<80 {
            game.step(0.05)
            if game.inboundActive { break }
        }
        XCTAssertTrue(game.inboundActive)
        XCTAssertEqual(game.attackingTeam,.away)
        XCTAssertEqual(game.turnovers,1)
    }
    func testBoundaryTolerance() {
        XCTAssertFalse(Game.crossedBoundary(Vec(20,480)))
        XCTAssertFalse(Game.crossedBoundary(Vec(19,481)))
        XCTAssertTrue(Game.crossedBoundary(Vec(17,250)))
        XCTAssertTrue(Game.crossedBoundary(Vec(923,250)))
        XCTAssertTrue(Game.crossedBoundary(Vec(470,17)))
        XCTAssertTrue(Game.crossedBoundary(Vec(470,483)))
        XCTAssertFalse(Game.crossedBoundary(Vec(.nan,250)))
    }
    func testOutOfBoundsTurnsBallOverAndFreezesClocks() {
        var game = Game()
        XCTAssertFalse(game.registerOutOfBounds(handler:1))
        XCTAssertTrue(game.registerOutOfBounds(handler:0))
        XCTAssertEqual(game.attackingTeam,.away)
        XCTAssertEqual(game.turnovers,1)
        XCTAssertEqual(game.playerStats[0].turnovers,1)
        XCTAssertTrue(game.inboundActive)
        XCTAssertFalse(game.canSwitchPlayer)
        XCTAssertFalse(game.canGuard)
        let clock = game.gameClock, shot = game.shotClock
        for _ in 0..<13 { game.step(0.05) }
        XCTAssertEqual(game.gameClock,clock)
        XCTAssertEqual(game.shotClock,shot)
        if game.inboundActive { game.step(0.05) }
        XCTAssertFalse(game.inboundActive)
        XCTAssertTrue(game.canSwitchPlayer)
        game.step(0.05)
        XCTAssertLessThan(game.gameClock,clock)
    }
    func testShootingContactFoulProbability() {
        XCTAssertEqual(Game.shootingFoulChance(contest:0.4,distance:40),0)
        XCTAssertEqual(Game.shootingFoulChance(contest:.nan,distance:40),0)
        XCTAssertEqual(Game.shootingFoulChance(contest:0.9,distance:-1),0)
        XCTAssertGreaterThan(Game.shootingFoulChance(contest:0.9,distance:40),Game.shootingFoulChance(contest:0.9,distance:200))
        XCTAssertGreaterThan(Game.shootingFoulChance(contest:0.9,distance:40),Game.shootingFoulChance(contest:0.6,distance:40))
        XCTAssertLessThanOrEqual(Game.shootingFoulChance(contest:1,distance:30),0.14)
    }
    func testShootingContactTracksTheDefenderWhoActuallyContested() {
        let shooter = Player(id:0,team:.home,number:1,position:Vec(800,250),shooting:0.65,speed:1)
        let closest = Player(id:5,team:.away,number:6,position:Vec(805,250),shooting:0.65,speed:1)
        let help = Player(id:6,team:.away,number:7,position:Vec(818,250),shooting:0.65,speed:1)
        let players = [shooter, closest, help]
        let ordinary = Game.shotContest(shooter:shooter,players:players,fooledDefender:nil)
        let afterFake = Game.shotContest(shooter:shooter,players:players,fooledDefender:closest.id)
        XCTAssertEqual(ordinary.defender,closest.id)
        XCTAssertEqual(afterFake.defender,help.id)
        XCTAssertGreaterThan(afterFake.pressure,0.55)
        XCTAssertLessThan(afterFake.pressure,ordinary.pressure)
        let open = Game.shotContest(shooter:shooter,players:[shooter],fooledDefender:nil)
        XCTAssertEqual(open.pressure,0)
        XCTAssertNil(open.defender)
    }
    func testInitialStateAndMovement() {
        var game = Game(); XCTAssertEqual(game.players.count,10); XCTAssertEqual(game.possession,0)
        let start = game.players[0].position; game.input = Vec(1,0); for _ in 0..<20 {game.step(0.05)}
        XCTAssertGreaterThan(game.players[0].position.x,start.x); XCTAssertLessThan(game.gameClock,120)
    }
    func testPassingLaneMeasuresFiniteSegment() {
        let origin = Vec(0,0), target = Vec(100,0)
        XCTAssertEqual(Game.passingLaneClearance(from:origin,to:target,defenders:[Vec(50,12)]),12,accuracy:0.001)
        XCTAssertEqual(Game.passingLaneClearance(from:origin,to:target,defenders:[Vec(130,0)]),30,accuracy:0.001)
        XCTAssertEqual(Game.passingLaneClearance(from:origin,to:target,defenders:[]),100)
        XCTAssertEqual(Game.passingLaneClearance(from:origin,to:origin,defenders:[Vec(50,0)]),0)
    }
    func testPassLaneAvailability() {
        var game = Game()
        if let target = game.passTarget() {
            XCTAssertNotNil(game.passLaneClearance(to:target))
            game.beginShot()
            XCTAssertNil(game.passLaneClearance(to:target))
        } else { XCTFail("Expected opening pass target") }
        XCTAssertNil(game.passLaneClearance(to:99))
    }
    func testPassPreviewMatchesExecutionAndRespectsShotMeter() {
        var game = Game()
        let target = game.passTarget()
        XCTAssertNotNil(target)
        XCTAssertNotEqual(target,game.possession)
        XCTAssertEqual(game.passTarget(aim:Vec(.nan,0)),target)
        game.beginShot()
        XCTAssertNil(game.passTarget())
        game.cancelShot()
        XCTAssertEqual(game.passTarget(),target)
        game.pass()
        XCTAssertNil(game.possession)
        XCTAssertNil(game.passTarget())
        for _ in 0..<25 { game.step(0.05) }
        if let holder = game.possession, game.players[holder].team == .home { XCTAssertEqual(holder,target) }
    }
    func testShotPointPreviewUsesSharedCourtGeometry() {
        XCTAssertEqual(Game.fieldGoalPoints(at:Vec(850,250),for:.home),2)
        XCTAssertEqual(Game.fieldGoalPoints(at:Vec(600,250),for:.home),3)
        XCTAssertEqual(Game.fieldGoalPoints(at:Vec(890,460),for:.home),3)
        XCTAssertEqual(Game.fieldGoalPoints(at:Vec(90,250),for:.away),2)
        var game = Game()
        XCTAssertEqual(game.availableShotPoints,Game.fieldGoalPoints(at:game.players[0].position,for:.home))
        game.pass()
        XCTAssertNil(game.availableShotPoints)
        game.registerFoul(defender:5,shooter:0,shots:2)
        XCTAssertEqual(game.availableShotPoints,1)
    }
    func testStealRewardsPositionAndAssistedDefense() {
        let close = Game.stealChances(distance:12,defense:0.8,stamina:0.8,guarding:true)
        let reach = Game.stealChances(distance:47,defense:0.5,stamina:0.4,guarding:false)
        XCTAssertGreaterThan(close.steal,reach.steal)
        XCTAssertLessThan(close.foul,reach.foul)
        XCTAssertLessThanOrEqual(close.steal+close.foul,1)
        XCTAssertEqual(Game.stealChances(distance:48,defense:1,stamina:1,guarding:true).steal,0)
    }
    func testAttackingTeamPersistsDuringPassFlight() {
        var game = Game()
        game.pass()
        XCTAssertNil(game.possession)
        XCTAssertEqual(game.attackingTeam,.home)
    }
    func testShotOpennessFeedback() {
        var game = Game()
        XCTAssertTrue(["OPEN","LIGHT PRESSURE","CONTESTED"].contains(game.shotOpenness))
        game.pass()
        XCTAssertTrue(game.shotOpenness.isEmpty)
        game.registerFoul(defender:5,shooter:0,shots:2)
        XCTAssertEqual(game.shotOpenness,"FREE THROW")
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
        // Advance into the frontcourt first so the shot clock, not the
        // new backcourt clock, is responsible for this turnover.
        game.input = Vec(1,0)
        for _ in 0..<6 { game.step(0.05) }
        game.input = .zero
        for _ in 0..<610 {
            game.step(0.05)
            if game.status == "Shot clock violation" { break }
        }
        XCTAssertEqual(game.status,"Shot clock violation")
        XCTAssertGreaterThan(game.turnovers,0); XCTAssertEqual(game.attackingTeam,.away)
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
    func testDefenderSwitchOnlyDuringDefense() {
        var game = Game()
        XCTAssertFalse(game.canSwitchPlayer)
        XCTAssertNil(game.defensiveSwitchTarget())
        // Stop at the actual possession change, rather than an arbitrary
        // 30-second timestamp after the new 10-second violation may occur.
        for _ in 0..<610 {
            game.step(0.05)
            if game.canSwitchPlayer { break }
        }
        XCTAssertTrue(game.canSwitchPlayer)
        let before = game.selected
        let target = game.defensiveSwitchTarget()
        XCTAssertNotNil(target)
        XCTAssertNotEqual(before,target)
        game.switchPlayer()
        XCTAssertEqual(game.selected,target)
        XCTAssertFalse(game.guarding)
        let direction = Vec(0,1)
        let aimed = game.defensiveSwitchTarget(aim:direction)
        XCTAssertNotNil(aimed)
        game.switchPlayer(aim:direction)
        XCTAssertEqual(game.selected,aimed)
    }
    func testGuardDirectionShadesBasketAndStopsAtTarget() {
        let handler = Vec(200,250), hoop = Team.away.hoop
        let direction = Game.guardDirection(defender:Vec(250,250),handler:handler,hoop:hoop)
        XCTAssertLessThan(direction.x,0)
        XCTAssertEqual(direction.y,0,accuracy:0.001)
        XCTAssertLessThanOrEqual(direction.length,0.88)
        XCTAssertEqual(Game.guardDirection(defender:Vec(162,250),handler:handler,hoop:hoop),.zero)
    }
    func testGuardUnavailableOnOffenseAndDuringFreeThrows() {
        var game = Game()
        XCTAssertFalse(game.canGuard)
        game.setGuard(true)
        XCTAssertFalse(game.guarding)
        game.registerFoul(defender:0,shooter:5,shots:2)
        game.setGuard(true)
        XCTAssertFalse(game.guarding)
        XCTAssertFalse(game.canSteal)
    }
    func testPortraitControlLayoutKeepsTouchTargetsOnSmallAndLargePhones() {
        XCTAssertEqual(PhoneControlLayout.joystickDiameter(availableWidth:320),102)
        XCTAssertEqual(PhoneControlLayout.joystickDiameter(availableWidth:375),112)
        XCTAssertEqual(PhoneControlLayout.joystickDiameter(availableWidth:430),112)
        XCTAssertEqual(PhoneControlLayout.joystickDiameter(availableWidth:300),82)
        XCTAssertEqual(PhoneControlLayout.joystickDiameter(availableWidth:.nan),100)
        for width in [300.0,320,375,390,430] {
            XCTAssertLessThanOrEqual(PhoneControlLayout.joystickDiameter(availableWidth:width)+218,width)
        }
    }
    func testShotTimingCueAndQualityAgree() {
        XCTAssertEqual(ShotTiming.cue(0.2),"HOLD")
        XCTAssertEqual(ShotTiming.cue(0.68),"RELEASE!")
        XCTAssertEqual(ShotTiming.cue(0.9),"LATE")
        XCTAssertTrue(ShotTiming.isPerfect(0.65))
        XCTAssertFalse(ShotTiming.isPerfect(0.60))
        XCTAssertEqual(ShotTiming.quality(0.68),1,accuracy:0.0001)
        XCTAssertEqual(ShotTiming.quality(.nan),0)
        XCTAssertLessThan(ShotTiming.quality(0.9),ShotTiming.quality(0.68))
    }
    func testGuardToggleUnavailableOnOffense() {
        var game = Game()
        game.toggleGuard()
        XCTAssertFalse(game.guarding)
        game.registerFoul(defender:5,shooter:0,shots:2)
        game.toggleGuard()
        XCTAssertFalse(game.guarding)
    }
    func testThumbDeadZoneAndSprintHysteresis() {
        XCTAssertEqual(ThumbControl.movement(Vec(2,1),radius:32,wasSprinting:false).input,.zero)
        XCTAssertEqual(ThumbControl.movement(Vec(.nan,0),radius:32,wasSprinting:true).input,.zero)
        let walk = ThumbControl.movement(Vec(16,0),radius:32,wasSprinting:false)
        XCTAssertGreaterThan(walk.input.x,0)
        XCTAssertLessThan(walk.input.x,0.5)
        XCTAssertFalse(walk.sprint)
        XCTAssertTrue(ThumbControl.movement(Vec(36,0),radius:32,wasSprinting:false).sprint)
        XCTAssertTrue(ThumbControl.movement(Vec(30,0),radius:32,wasSprinting:true).sprint)
        XCTAssertFalse(ThumbControl.movement(Vec(30,0),radius:32,wasSprinting:false).sprint)
        XCTAssertFalse(ThumbControl.movement(.zero,radius:32,wasSprinting:true).sprint)
    }
    func testQuickTapShootsAndLegacyTapStillFakes() {
        var quick = Game(); quick.beginShot(); quick.releaseShot(quickTap:true)
        XCTAssertEqual(quick.attempts,1)
        XCTAssertNil(quick.shotMeter)
        var legacy = Game(); legacy.beginShot(); legacy.releaseShot()
        XCTAssertEqual(legacy.attempts,0)
        XCTAssertNil(legacy.shotMeter)
    }
    func testSprintConsumesEnergyAndRestRecovers() {
        var g = Game(); g.sprinting = true
        // Stay in the frontcourt while alternating short sprint segments.
        g.input = Vec(1,0)
        for _ in 0..<10 { g.step(0.05) }
        for tick in 0..<70 {
            g.input = Vec(0,(tick/10)%2 == 0 ? 1 : -1)
            g.step(0.05)
        }
        XCTAssertEqual(g.possession,0)
        XCTAssertLessThan(g.players[0].stamina,0.8)
        let energy = g.players[0].stamina; g.input = .zero; g.sprinting = false
        for _ in 0..<40 {g.step(0.05)}
        XCTAssertGreaterThan(g.players[0].stamina,energy)
    }
    func testCollegeBonusThresholds() {
        XCTAssertEqual(FoulBonus.forFouls(6),.none)
        XCTAssertEqual(FoulBonus.forFouls(7),.oneAndOne)
        XCTAssertEqual(FoulBonus.forFouls(9),.oneAndOne)
        XCTAssertEqual(FoulBonus.forFouls(10),.double)
    }
    func testOneAndOneEarnsSecondShotOnlyOnMake() {
        var sawMake = false, sawMiss = false
        for seed in 1...64 {
            var game = Game(seed:UInt64(seed) &* 0x9E3779B97F4A7C15)
            for i in 0..<7 { game.registerFoul(defender:5+i%5,shooter:0,shots:0) }
            XCTAssertEqual(game.freeThrowsRemaining,1)
            XCTAssertTrue(game.oneAndOnePending)
            game.shoot(timing:0.65)
            XCTAssertFalse(game.oneAndOnePending)
            if game.freeThrowsMade == 1 {
                sawMake = true; XCTAssertEqual(game.freeThrowsRemaining,1)
                game.shoot(timing:0.65)
                XCTAssertEqual(game.freeThrowsAttempted,2)
            } else {
                sawMiss = true; XCTAssertEqual(game.freeThrowsRemaining,0)
                XCTAssertEqual(game.possession,5)
            }
        }
        XCTAssertTrue(sawMake && sawMiss)
    }
    func testDoubleBonusAndShootingFoulRemainDistinct() {
        var game = Game()
        for i in 0..<10 { game.registerFoul(defender:5+i%5,shooter:0,shots:0) }
        XCTAssertEqual(game.freeThrowsRemaining,2)
        XCTAssertFalse(game.oneAndOnePending)
        game.registerFoul(defender:6,shooter:0,shots:3)
        XCTAssertEqual(game.freeThrowsRemaining,3)
    }
    func testBackcourtBothDirectionsAndTolerance() {
        for team in Team.allCases {
            var tracker = BackcourtTracker()
            let front = team == .home ? 490.0 : 450.0
            let back = 940-front
            XCTAssertNil(tracker.observe(team:team,x:back,dt:1))
            XCTAssertNil(tracker.observe(team:team,x:front,dt:1))
            XCTAssertTrue(tracker.established)
            XCTAssertNil(tracker.observe(team:team,x:470,dt:1))
            XCTAssertEqual(tracker.observe(team:team,x:back,dt:1),.overAndBack)
            tracker.reset()
            for _ in 0..<9 { XCTAssertNil(tracker.observe(team:team,x:back,dt:1)) }
            XCTAssertEqual(tracker.observe(team:team,x:back,dt:1),.tenSeconds)
        }
    }
    func testBackcourtViolationTransfersPossession() {
        var game = Game()
        game.input = Vec(1,0)
        for _ in 0..<5 { game.step(0.05) }
        game.input = Vec(-1,0)
        for _ in 0..<20 {
            game.step(0.05)
            if game.status == "Backcourt violation" { break }
        }
        XCTAssertEqual(game.status,"Backcourt violation")
        XCTAssertEqual(game.attackingTeam,.away)
        XCTAssertEqual(game.turnovers,1)
        XCTAssertEqual(game.playerStats[0].turnovers,1)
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
        for _ in 0..<10 { g.step(0.05) }
        for tick in 0..<110 {
            g.input = Vec(0,(tick/10)%2 == 0 ? 1 : -1)
            g.step(0.05)
        }
        XCTAssertEqual(g.possession,0)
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
        g.input = Vec(1,0); g.sprinting = true
        for _ in 0..<10 { g.step(0.05) }
        for tick in 0..<25 {
            g.input = Vec(0,(tick/10)%2 == 0 ? 1 : -1)
            g.step(0.05)
        }
        XCTAssertEqual(g.possession,0)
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

    func testCrossoverBurstAndCooldown() {
        var game = Game(seed:42)
        var normal = Game(seed:42)
        game.input = Vec(0,1); normal.input = Vec(0,1)
        let start = game.players[0].position
        XCTAssertTrue(game.canCrossover)
        XCTAssertTrue(game.crossover())
        XCTAssertFalse(game.crossover())
        XCTAssertLessThan(game.players[0].stamina,1)
        XCTAssertEqual(game.possession,0)
        game.step(0.05); normal.step(0.05)
        XCTAssertGreaterThan(game.players[0].position.distance(start),normal.players[0].position.distance(start))
        XCTAssertGreaterThan(game.crossoverTime,0)
        game.pass()
        XCTAssertEqual(game.crossoverTime,0)
        XCTAssertFalse(game.canCrossover)
    }
    func testCrossoverUnavailableDuringShotMeterAndFreeThrows() {
        var game = Game()
        game.beginShot()
        XCTAssertFalse(game.crossover())
        game.cancelShot()
        XCTAssertTrue(game.canCrossover)
        game.registerFoul(defender:5,shooter:0,shots:2)
        XCTAssertFalse(game.canCrossover)
        XCTAssertFalse(game.crossover())
    }

    func testArcadeFinishSelection() {
        XCTAssertEqual(ShotFinish.choose(distance:50,timing:0.9,stamina:0.8,contest:0.3),.dunk)
        XCTAssertEqual(ShotFinish.choose(distance:50,timing:0.9,stamina:0.2,contest:0.3),.layup)
        XCTAssertEqual(ShotFinish.choose(distance:50,timing:0.9,stamina:0.8,contest:0.9),.layup)
        XCTAssertEqual(ShotFinish.choose(distance:80,timing:1,stamina:1,contest:0),.layup)
        XCTAssertEqual(ShotFinish.choose(distance:220,timing:1,stamina:1,contest:0),.jumpShot)
        XCTAssertEqual(ShotFinish.choose(distance:.nan,timing:1,stamina:1,contest:0),.jumpShot)
    }
    func testOrdinaryShotDoesNotAwardDunk() {
        var game = Game(seed:42)
        XCTAssertFalse(game.closeRangeShot)
        game.shoot(timing:1)
        XCTAssertNil(game.dunkingPlayer)
        for _ in 0..<35 { game.step(0.05) }
        XCTAssertEqual(game.homeDunks,0)
        XCTAssertTrue([0,2,3].contains(game.homeScore))
    }

    func testAlleyOopUsesExistingPassAndRejectsInvalidActions() {
        var game = Game(seed:42)
        XCTAssertTrue(game.canAlleyOop)
        XCTAssertNotEqual(game.alleyOopTarget,game.possession)
        XCTAssertTrue(game.alleyOop())
        XCTAssertNil(game.possession)
        XCTAssertFalse(game.alleyOop())
        XCTAssertEqual(game.status,"Alley-oop lob!")
        var maxHeight = 0.0
        for _ in 0..<35 { game.step(0.025); maxHeight = max(maxHeight,game.ballHeight) }
        XCTAssertGreaterThan(maxHeight,20)
        XCTAssertTrue(game.players.allSatisfy { (20...920).contains($0.position.x) && (20...480).contains($0.position.y) })
        XCTAssertEqual(game.homeScore,game.teamTotals(for:.home).points)
        var career = Game(lockedPlayer:0)
        XCTAssertFalse(career.alleyOop())
        var shooting = Game()
        shooting.beginShot()
        XCTAssertFalse(shooting.alleyOop())
    }
    func testMadeAlleyOopCountsAsDunkAndAssist() {
        var made = false
        for seed in 1...48 {
            // Consecutive tiny xorshift seeds yield nearly identical first rolls.
            // Spread deterministic seeds over the full state space.
            var game = Game(seed:UInt64(seed) &* 0x9E3779B97F4A7C15)
            guard game.alleyOop() else { continue }
            // Allow the entire cut, lob and finish; stop immediately on a made basket.
            for _ in 0..<72 {
                game.step(0.025)
                if game.homeAlleyOops > 0 { break }
            }
            if game.homeAlleyOops > 0 {
                made = true
                XCTAssertEqual(game.homeAlleyOops,1)
                XCTAssertEqual(game.homeDunks,1)
                XCTAssertEqual(game.homeScore,2)
                XCTAssertEqual(game.teamTotals(for:.home).assists,1)
                XCTAssertEqual(game.teamTotals(for:.home).makes,1)
                break
            }
        }
        XCTAssertTrue(made,"At least one seeded alley-oop should succeed")
    }

    func testSpinMoveSharesCooldownAndCancelsOnPass() {
        var game = Game()
        game.input = Vec(0,1)
        XCTAssertTrue(game.prefersSpin)
        XCTAssertTrue(game.spinMove())
        XCTAssertTrue(game.spinning)
        XCTAssertFalse(game.crossover())
        XCTAssertLessThan(game.players[0].stamina,0.9)
        game.step(0.05)
        game.pass()
        XCTAssertFalse(game.spinning)
        XCTAssertEqual(game.crossoverTime,0)
    }
    func testQuickReleasePumpFakeAndFreeThrowException() {
        var game = Game()
        game.beginShot()
        game.releaseShot()
        XCTAssertEqual(game.attempts,0)
        XCTAssertEqual(game.possession,0)
        XCTAssertGreaterThan(game.fakeTime,0)
        XCTAssertFalse(game.pumpFake())
        game.pass()
        XCTAssertEqual(game.fakeTime,0)
        XCTAssertNil(game.fooledDefender)
        var freeThrow = Game()
        freeThrow.registerFoul(defender:5,shooter:0,shots:2)
        freeThrow.beginShot()
        freeThrow.releaseShot()
        XCTAssertEqual(freeThrow.freeThrowsAttempted,1)
    }

    func testExplicitPassAimDoesNotRequireMovement() {
        var game = Game(seed:42)
        XCTAssertEqual(game.input,.zero)
        game.pass(aim:Vec(0,1))
        XCTAssertNil(game.possession)
        XCTAssertEqual(game.input,.zero)
        XCTAssertEqual(game.status,"Pass")
        var fallback = Game(seed:42)
        fallback.pass(aim:Vec(.nan,0))
        XCTAssertNil(fallback.possession)
    }

    func testOneThumbDirectionalMovesWithoutJoystick() {
        var cross = Game()
        let initial = cross.players[0].position
        XCTAssertTrue(cross.crossover(aim:Vec(0,1)))
        XCTAssertEqual(cross.input,.zero)
        cross.step(0.05)
        XCTAssertGreaterThan(cross.players[0].position.y,initial.y)
        var spin = Game()
        let left = CourtOrientation.worldInput(Vec(-1,0),portrait:true)
        XCTAssertTrue(Game.spinDirection(left))
        XCTAssertTrue(spin.spinMove(aim:left))
        XCTAssertTrue(spin.spinning)
        XCTAssertEqual(spin.input,.zero)
        spin.step(0.05)
        XCTAssertGreaterThan(spin.players[0].position.y,initial.y)
        XCTAssertFalse(spin.crossover())
    }
}
