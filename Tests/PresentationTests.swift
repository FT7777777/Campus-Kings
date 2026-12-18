import XCTest
@testable import CollegeBasketballCore
final class PresentationTests: XCTestCase {
    func testScoreboardSpeechSeparatesGameAndPossessionClocks() {
        XCTAssertEqual(ScoreboardSpeech.gameClock(period:1,seconds:121), "First half, 2 minutes, 1 second remaining")
        XCTAssertEqual(ScoreboardSpeech.gameClock(period:2,seconds:60), "Second half, 1 minute remaining")
        XCTAssertEqual(ScoreboardSpeech.gameClock(period:4,seconds:0), "Overtime 2, 0 seconds remaining")
        XCTAssertEqual(ScoreboardSpeech.possessionClock(seconds:1,freeThrows:0), "Shot clock, 1 second remaining")
        XCTAssertEqual(ScoreboardSpeech.possessionClock(seconds:9,freeThrows:1), "1 free throw remaining")
        XCTAssertEqual(ScoreboardSpeech.possessionClock(seconds:9,freeThrows:2), "2 free throws remaining")
    }
    func testInterruptionDropsHeldShotAndMovementWithoutAnAttempt() {
        var game = Game(seed:42)
        game.input = Vec(1,0)
        game.sprinting = true
        game.beginShot()
        XCTAssertNotNil(game.shotMeter)
        let originalAttempts = game.attempts

        game.releaseControlInputs()
        XCTAssertEqual(game.input,.zero)
        XCTAssertFalse(game.sprinting)
        XCTAssertFalse(game.guarding)
        XCTAssertNil(game.shotMeter)
        game.releaseShot(quickTap:true)
        XCTAssertEqual(game.attempts,originalAttempts)
        game.beginShot()
        XCTAssertNotNil(game.shotMeter)
    }

    func testInterruptionDisengagesGuardWithoutChangingPossession() {
        var game = Game(seed:42)
        XCTAssertTrue(game.registerOutOfBounds(handler:0))
        for _ in 0..<120 where game.inboundActive { game.step(0.025) }
        XCTAssertTrue(game.canGuard)
        game.setGuard(true)
        XCTAssertTrue(game.guarding)
        let possession = game.possession
        let clock = game.gameClock

        game.releaseControlInputs()
        XCTAssertFalse(game.guarding)
        XCTAssertEqual(game.possession,possession)
        XCTAssertEqual(game.gameClock,clock)
    }

    func testControlResetDoesNotEndOrChargeAnOpponentTimeout() {
        var game = Game(seed: 42)
        XCTAssertTrue(game.registerOutOfBounds(handler: 0))
        for _ in 0..<120 where game.inboundActive { game.step(0.025) }
        XCTAssertTrue(game.callOpponentTimeout())
        let possession = game.possession
        let remaining = game.awayTimeoutsRemaining
        let clock = game.gameClock
        let shotClock = game.shotClock

        game.releaseControlInputs()
        game.releaseControlInputs()
        XCTAssertTrue(game.timeoutActive)
        XCTAssertEqual(game.timeoutTeam, .away)
        XCTAssertEqual(game.awayTimeoutsRemaining, remaining)
        XCTAssertEqual(game.possession, possession)
        XCTAssertEqual(game.gameClock, clock)
        XCTAssertEqual(game.shotClock, shotClock)
    }

    func testResumePreservesOpponentTimeoutUntilCountdownFinishes() {
        var game = Game(seed: 42)
        XCTAssertTrue(game.registerOutOfBounds(handler:0))
        for _ in 0..<120 where game.inboundActive { game.step(0.025) }
        XCTAssertTrue(game.callOpponentTimeout())
        XCTAssertEqual(game.opponentTimeoutSecondsRemaining,2)
        for _ in 0..<20 { game.step(0.025) }
        let clock = game.gameClock
        let shotClock = game.shotClock
        let remaining = game.awayTimeoutsRemaining

        game.resumeAfterPause()
        XCTAssertEqual(game.timeoutTeam,.away)
        for _ in 0..<40 { game.step(0.025) }
        XCTAssertTrue(game.timeoutActive)
        XCTAssertEqual(game.opponentTimeoutSecondsRemaining,1)
        for _ in 0..<20 where game.timeoutActive { game.step(0.025) }
        XCTAssertFalse(game.timeoutActive)
        XCTAssertNil(game.opponentTimeoutSecondsRemaining)
        XCTAssertEqual(game.awayTimeoutsRemaining,remaining)
        XCTAssertEqual(game.gameClock,clock)
        XCTAssertEqual(game.shotClock,shotClock)
    }

    func testResumeEndsHomeTimeoutWithoutChargingAnother() {
        var game = Game(seed: 42)
        XCTAssertTrue(game.callTimeout())
        XCTAssertEqual(game.timeoutTeam,.home)
        XCTAssertNil(game.opponentTimeoutSecondsRemaining)
        let remaining = game.homeTimeoutsRemaining
        let clock = game.gameClock

        game.resumeAfterPause()
        XCTAssertFalse(game.timeoutActive)
        XCTAssertNil(game.timeoutTeam)
        XCTAssertEqual(game.homeTimeoutsRemaining,remaining)
        XCTAssertEqual(game.gameClock,clock)
    }

    func testMovePreviewUsesTheSameSwipeAndStaminaAsTheActualMove() throws {
        XCTAssertNil(PhoneControlLayout.swipeAim(Vec(12,0)))
        XCTAssertNil(PhoneControlLayout.swipeAim(Vec(.infinity,0)))
        let sideways = try XCTUnwrap(PhoneControlLayout.swipeAim(Vec(21,20)))
        let forward = try XCTUnwrap(PhoneControlLayout.swipeAim(Vec(20,21)))
        let spin = CourtOrientation.worldInput(sideways,portrait:true)
        let cross = CourtOrientation.worldInput(forward,portrait:true)
        var game = Game(seed:42)
        XCTAssertTrue(game.willSpin(aim:spin))
        XCTAssertFalse(game.willSpin(aim:cross))
        game.input = spin
        XCTAssertTrue(game.willSpin(), "A tap follows current movement")
        XCTAssertTrue(game.performDribbleMove(aim:spin))
        XCTAssertTrue(game.spinning)
        XCTAssertFalse(game.willSpin(aim:spin), "A move on cooldown cannot preview a spin")
        XCTAssertFalse(game.performDribbleMove(aim:spin))

        var straight = Game(seed:42)
        XCTAssertFalse(straight.willSpin(aim:cross))
        XCTAssertTrue(straight.performDribbleMove(aim:cross))
        XCTAssertFalse(straight.spinning)
        XCTAssertGreaterThan(straight.crossoverTime,0)
    }

    func testRefereeWhistleUsesEventSequence() {
        let old = MatchPresentation()
        let foul = MatchPresentation(fouls:1,refereeCallSequence:1)
        XCTAssertEqual(foul.cues(since:old),[.whistle])
        XCTAssertTrue(foul.cues(since:foul).isEmpty)
        let violation = MatchPresentation(fouls:1,refereeCallSequence:2)
        XCTAssertEqual(violation.cues(since:foul),[.whistle])
    }
    func testRefereeEventsPersistAcrossPossessionReset() {
        var game = Game()
        game.registerFoul(defender:5,shooter:0,shots:2)
        XCTAssertEqual(game.refereeCall,.shootingFoul)
        XCTAssertEqual(game.refereeCallSequence,1)
        game.shoot(timing:1); game.shoot(timing:1)
        XCTAssertEqual(game.refereeCallSequence,1)
        XCTAssertTrue(game.registerOutOfBounds(handler:5))
        XCTAssertEqual(game.refereeCall,.outOfBounds)
        XCTAssertEqual(game.refereeCallSequence,2)
    }
    func testCueEdges() {
        let start = MatchPresentation()
        let scored = MatchPresentation(score: 2, fouls: 1, turnovers: 1)
        XCTAssertEqual(scored.cues(since: start), [.score,.whistle,.turnover])
        XCTAssertTrue(scored.cues(since: scored).isEmpty)
    }
    func testPeriodAndFinalHorn() {
        let old = MatchPresentation(score: 10, fouls: 4)
        let half = MatchPresentation(score: 10, half: 2)
        XCTAssertEqual(half.cues(since: old), [.horn])
        let final = MatchPresentation(score: 10, half: 2, finished: true)
        XCTAssertEqual(final.cues(since: half), [.horn])
        XCTAssertTrue(final.cues(since: final).isEmpty)
    }
    func testShotHeightIsBoundedAndReturnsToFloor() {
        var g = Game(seed: 42)
        XCTAssertEqual(g.ballHeight, 0)
        g.shoot(); var highest = 0.0
        for _ in 0..<30 { g.step(0.025); highest = max(highest, g.ballHeight); XCTAssertTrue((0...50).contains(g.ballHeight)) }
        XCTAssertGreaterThan(highest, 20)
        for _ in 0..<60 { g.step(0.025) }
        XCTAssertEqual(g.ballHeight, 0)
    }
    func testLegacyPresentationSettings() throws {
        let old = Data("{\"homeID\":\"NBR\",\"awayID\":\"RWS\",\"depthCharts\":{}}".utf8)
        let settings = try JSONDecoder().decode(ExhibitionSettings.self, from: old)
        XCTAssertNil(settings.soundEffects); XCTAssertNil(settings.leftHanded); XCTAssertNil(settings.reducedMotion)
        XCTAssertNil(settings.thumbSensitivity); XCTAssertNil(settings.strongerControlContrast); XCTAssertNil(settings.quickTapShooting)
    }
    func testPresentationSettingsRoundTrip() throws {
        var s = ExhibitionSettings(); s.soundEffects = false; s.crowdAudio = false; s.haptics = false; s.leftHanded = true; s.reducedMotion = true
        XCTAssertEqual(try JSONDecoder().decode(ExhibitionSettings.self, from: JSONEncoder().encode(s)), s)
    }
    func testCustomThumbSettingsPersistAndScaleTravel() throws {
        var s = ExhibitionSettings()
        s.thumbSensitivity = .responsive; s.strongerControlContrast = true; s.quickTapShooting = false
        XCTAssertEqual(try JSONDecoder().decode(ExhibitionSettings.self,from:JSONEncoder().encode(s)),s)
        let drag = Vec(20,0)
        let precise = ThumbControl.movement(drag,radius:32*ThumbSensitivity.precision.travelMultiplier,wasSprinting:false)
        let balanced = ThumbControl.movement(drag,radius:32*ThumbSensitivity.balanced.travelMultiplier,wasSprinting:false)
        let responsive = ThumbControl.movement(drag,radius:32*ThumbSensitivity.responsive.travelMultiplier,wasSprinting:false)
        XCTAssertLessThan(precise.input.length,balanced.input.length)
        XCTAssertLessThan(balanced.input.length,responsive.input.length)
    }
    func testBroadcastTotalsIncludeEveryRosterRow() {
        let league = League.generate()
        var g = Game(seed:12,home:league.schools[0],away:league.schools[1])
        for _ in 0..<120 { if g.canShoot { g.shoot() }; g.step(0.05) }
        for team in Team.allCases {
            let rows = g.boxScore(for:team)
            let total = g.teamTotals(for:team)
            XCTAssertEqual(total.points,team == .home ? g.homeScore : g.awayScore)
            XCTAssertEqual(total.attempts,rows.reduce(0) { $0 + $1.stats.attempts })
            XCTAssertEqual(total.rebounds,rows.reduce(0) { $0 + $1.stats.rebounds })
            XCTAssertEqual(total.assists,rows.reduce(0) { $0 + $1.stats.assists })
        }
    }

    func testPlayerOfGameRequiresFinalAndBelongsToWinner() {
        var g = Game(seed:42,halfLength:8)
        XCTAssertNil(g.playerOfGame())
        for _ in 0..<20000 {
            if g.finished { break }
            if g.canShoot { g.shoot() }
            g.step(0.05)
        }
        XCTAssertTrue(g.finished)
        guard let award = g.playerOfGame() else { return XCTFail("Missing final award") }
        let winningTeam:Team = g.homeScore > g.awayScore ? .home : .away
        XCTAssertTrue(g.boxScore(for:winningTeam).contains(award))
        XCTAssertEqual(award,g.playerOfGame())
    }

    func testArcadeRewardRequiresAccurateOpenRelease() {
        XCTAssertEqual(Game.arcadeReleaseBonus(timing:0.65,contest:0),0)
        XCTAssertEqual(Game.arcadeReleaseBonus(timing:1,contest:0.7),0)
        XCTAssertEqual(Game.arcadeReleaseBonus(timing:1,contest:0),0.12,accuracy:0.00001)
        XCTAssertGreaterThan(Game.arcadeReleaseBonus(timing:0.97,contest:0.1),0)
        XCTAssertEqual(Game.arcadeReleaseBonus(timing:.nan,contest:0),0)
    }
    func testArcadeScoringRunsAndClutchMoments() {
        var scoring = ArcadeScoring()
        XCTAssertNil(scoring.update(home:0,away:0,half:1,seconds:100))
        XCTAssertEqual(scoring.update(home:3,away:0,half:1,seconds:90),"THREE POINTER!")
        XCTAssertEqual(scoring.update(home:6,away:0,half:1,seconds:80),"6–0 RUN!")
        XCTAssertNil(scoring.update(home:6,away:0,half:1,seconds:79))
        XCTAssertEqual(scoring.update(home:6,away:3,half:1,seconds:70),"OPPONENT THREE POINTER!")
        XCTAssertEqual(scoring.homeRun,0)
        XCTAssertEqual(scoring.update(home:6,away:6,half:2,seconds:20),"TIE GAME!")
        XCTAssertEqual(scoring.update(home:8,away:6,half:2,seconds:10),"CLUTCH LEAD!")
    }

    func testShootingHeatEarnedAndLostOnMiss() {
        var heat = ShootingHeat()
        XCTAssertFalse(heat.onFire)
        heat.record(made:true); heat.record(made:true)
        XCTAssertEqual(heat.streak,2)
        XCTAssertEqual(heat.bonus(timing:1,contest:0),0)
        heat.record(made:true)
        XCTAssertTrue(heat.onFire)
        XCTAssertEqual(heat.bonus(timing:1,contest:0),0.08,accuracy:0.00001)
        XCTAssertEqual(heat.bonus(timing:0.3,contest:0),0)
        XCTAssertEqual(heat.bonus(timing:1,contest:0.8),0)
        heat.record(made:true)
        XCTAssertEqual(heat.streak,3)
        heat.record(made:false)
        XCTAssertFalse(heat.onFire)
        XCTAssertEqual(heat.streak,0)
    }
    func testBuzzerBeaterRequiresMadeShotAtExpiredClock() {
        var found = false
        for seed in 1...64 {
            var game = Game(seed:UInt64(seed),halfLength:1)
            for _ in 0..<18 { game.step(0.05) }
            if game.canShoot { game.shoot(timing:1) }
            for _ in 0..<24 {
                game.step(0.05)
                if game.buzzerBeaters > 0 { break }
            }
            if game.buzzerBeaters > 0 {
                found = true
                XCTAssertEqual(game.lastBuzzerTeam,.home)
                XCTAssertEqual(game.lastBuzzerPeriod,1)
                XCTAssertGreaterThan(game.homeScore,0)
                break
            }
        }
        XCTAssertTrue(found)
    }

    func testPostseasonVenueProfiles() {
        for stage in [MatchStage.exhibition,.regular] {
            XCTAssertFalse(stage.isNeutralVenue)
            XCTAssertTrue(stage.venueTitle.isEmpty)
        }
        let stages: [MatchStage] = [.conference,.conferenceFinal,.playIn,.round64,.round32,.sweet16,.elite8,.final4,.nationalFinal]
        for stage in stages {
            XCTAssertTrue(stage.isNeutralVenue)
            XCTAssertFalse(stage.venueTitle.isEmpty)
            XCTAssertNotEqual(stage.venuePrimary,stage.venueSecondary)
            XCTAssertLessThanOrEqual(stage.venuePrimary,0xFFFFFF)
            XCTAssertLessThanOrEqual(stage.venueSecondary,0xFFFFFF)
        }
        XCTAssertEqual(Set(stages.map(\.venueTitle)).count,5)
        XCTAssertEqual(MatchStage.final4.venueTitle,MatchStage.nationalFinal.venueTitle)
    }

    func testChampionshipCelebrationTitles() {
        XCTAssertEqual(MatchStage.nationalFinal.celebrationTitle,"NATIONAL CHAMPIONS!")
        XCTAssertEqual(MatchStage.conferenceFinal.celebrationTitle,"CONFERENCE CHAMPIONS!")
        for stage in [MatchStage.exhibition,.regular,.conference,.playIn,.round64,.round32,.sweet16,.elite8,.final4] {
            XCTAssertFalse(stage.isChampionship)
            XCTAssertNil(stage.celebrationTitle)
        }
    }

    func testArcadeChallengeObjectivesAndWinRequirement() {
        var stats = PlayerBox()
        stats.points = 7; stats.makes = 2; stats.freeThrowsMade = 1
        stats.freeThrowsAttempted = 1; stats.attempts = 3
        stats.assists = 2; stats.steals = 1
        let box = RecordedGameBox(home:[RecordedPlayerLine(id:"p",seconds:45,stats:stats)],away:[])
        XCTAssertTrue(ArcadeChallenge.sharpshooter.completed(home:7,away:4,box:box))
        XCTAssertTrue(ArcadeChallenge.playmaker.completed(home:7,away:4,box:box))
        XCTAssertFalse(ArcadeChallenge.lockdown.completed(home:7,away:4,box:box))
        XCTAssertFalse(ArcadeChallenge.sharpshooter.completed(home:7,away:9,box:box))
        XCTAssertEqual(ArcadeChallenge.sharpshooter.progress(home:7,away:4,box:box),"2/2 threes")
        XCTAssertEqual(ArcadeChallenge.championship.stage,.nationalFinal)
        XCTAssertEqual(Set(ArcadeChallenge.allCases.map(\.id)).count,11)
    }

    func testArcadeScenarioStartsAtRegulationDeficit() {
        for scenario in ArcadeScenario.allCases {
            let game = Game(scenario:scenario)
            XCTAssertEqual(game.half,2)
            XCTAssertEqual(game.homeScore,scenario.homeScore)
            XCTAssertEqual(game.awayScore,scenario.awayScore)
            XCTAssertEqual(game.gameClock,scenario.seconds)
            XCTAssertEqual(game.possession,0)
            XCTAssertEqual(game.teamTotals(for:.home).points,0)
            var presentation = ArcadeScoring(home:game.homeScore,away:game.awayScore)
            XCTAssertNil(presentation.update(home:game.homeScore,away:game.awayScore,half:2,seconds:game.gameClock))
        }
        XCTAssertEqual(Game().homeScore,0)
        XCTAssertNil(Game(lockedPlayer:0,scenario:.lastShot).scenario)
    }
    func testLastShotScenarioEndsWithoutOvertime() {
        var game = Game(scenario:.lastShot)
        for _ in 0..<200 { game.step(0.05) }
        XCTAssertTrue(game.finished)
        XCTAssertEqual(game.half,2)
        XCTAssertLessThan(game.homeScore,game.awayScore)
        let empty = RecordedGameBox(home:[RecordedPlayerLine](),away:[])
        XCTAssertFalse(ArcadeChallenge.lastShot.completed(home:70,away:70,box:empty))
        XCTAssertTrue(ArcadeChallenge.lastShot.completed(home:71,away:70,box:empty))
    }

    func testMedalUpgradesAndLegacyMigration() throws {
        let empty = RecordedGameBox(home:[RecordedPlayerLine](),away:[])
        var book = ArcadeMedalBook()
        book.importLegacy(["quickWin","unknown"])
        XCTAssertEqual(book.best["quickWin"],.bronze)
        XCTAssertNil(book.best["unknown"])
        XCTAssertNil(book.award(.quickWin,difficulty:.rookie,home:2,away:0,box:empty))
        XCTAssertNil(book.award(.quickWin,difficulty:.expert,home:0,away:2,box:empty))
        XCTAssertEqual(book.award(.quickWin,difficulty:.expert,home:2,away:0,box:empty),.gold)
        XCTAssertNil(book.award(.quickWin,difficulty:.standard,home:2,away:0,box:empty))
        XCTAssertEqual(book.medalPoints,3)
        XCTAssertEqual(try JSONDecoder().decode(ArcadeMedalBook.self,from:JSONEncoder().encode(book)),book)
    }
    func testAdditionalArcadeObjectives() {
        var stats = PlayerBox()
        stats.rebounds = 3
        let box = RecordedGameBox(home:[RecordedPlayerLine(id:"p",seconds:60,stats:stats)],away:[])
        XCTAssertTrue(ArcadeChallenge.glassCleaner.completed(home:8,away:4,box:box))
        XCTAssertTrue(ArcadeChallenge.cleanGame.completed(home:8,away:4,box:box))
        XCTAssertFalse(ArcadeChallenge.scoringMachine.completed(home:8,away:4,box:box))
        XCTAssertTrue(ArcadeChallenge.scoringMachine.completed(home:12,away:4,box:box))
        XCTAssertFalse(ArcadeChallenge.cleanGame.completed(home:4,away:8,box:box))
    }

    func testGameplayAchievementsPersistAndDoNotRepeat() throws {
        var book = GameplayAchievementBook()
        var stats = PlayerBox(); stats.points = 6; stats.makes = 2
        let snapshot = MatchAchievementSnapshot(stats:stats)
        let notices = book.observe(snapshot)
        XCTAssertTrue(notices.contains("Unlocked • First Bucket"))
        XCTAssertTrue(notices.contains("Unlocked • Downtown"))
        XCTAssertEqual(book.progress(.scoringTen),6)
        XCTAssertTrue(book.observe(snapshot).isEmpty)
        XCTAssertTrue(book.observe(MatchAchievementSnapshot()).isEmpty)
        XCTAssertEqual(book.progress(.scoringTen),6)
        XCTAssertEqual(try JSONDecoder().decode(GameplayAchievementBook.self,from:JSONEncoder().encode(book)),book)
        XCTAssertEqual(GameplayAchievement.allCases.count,23)
    }
    func testScenarioStartingPointsNotCountedForAchievements() {
        let game = Game(scenario:.comeback)
        var book = GameplayAchievementBook()
        XCTAssertTrue(book.observe(game.achievementSnapshot).isEmpty)
        XCTAssertEqual(book.unlockedCount,0)
        XCTAssertEqual(book.progress(.scoringFifty),0)
    }

    func testCampaignAchievementPersistenceAndProgress() throws {
        var book = CampaignAchievementBook()
        XCTAssertEqual(CampaignAchievement.allCases.count,24)
        XCTAssertTrue(book.observe([.careerHundred:50]).contains("Progress • Century Scorer 50/100"))
        XCTAssertTrue(book.observe([.careerHundred:100,.collegeCommit:1]).contains("Unlocked • Century Scorer"))
        XCTAssertEqual(book.unlockedCount,2)
        XCTAssertTrue(book.observe([.careerHundred:5,.collegeCommit:1]).isEmpty)
        XCTAssertEqual(try JSONDecoder().decode(CampaignAchievementBook.self,from:JSONEncoder().encode(book)),book)
    }
    func testNewCampaignsDoNotGrantCompletedMilestones() {
        let league = League.generate()
        let season = Season(league:league,user:league.schools[0].id)
        let dynasty = Dynasty(league:league,user:league.schools[0].id)
        let career = PlayerCareer(name:"Test",position:.pg,height:74,focus:.shooting)
        var book = CampaignAchievementBook()
        XCTAssertTrue(book.observe(CampaignAchievementBook.seasonValues(season)).isEmpty)
        XCTAssertTrue(book.observe(CampaignAchievementBook.dynastyValues(dynasty)).isEmpty)
        XCTAssertTrue(book.observe(CampaignAchievementBook.careerValues(career)).isEmpty)
        XCTAssertEqual(book.unlockedCount,0)
    }

    func testCosmeticUnlocksAndSettingsValidation() throws {
        var gameplay = GameplayAchievementBook()
        var campaign = CampaignAchievementBook()
        let medals = ArcadeMedalBook()
        var settings = ExhibitionSettings()
        settings.ballReward = .goldBall; settings.courtReward = .iceUniform
        settings.validateCosmetics(gameplay:gameplay,campaign:campaign,medals:medals)
        XCTAssertNil(settings.ballReward); XCTAssertNil(settings.courtReward)
        campaign.observe([.nationalTitle:1])
        settings.ballReward = .goldBall
        settings.validateCosmetics(gameplay:gameplay,campaign:campaign,medals:medals)
        XCTAssertEqual(settings.ballReward,.goldBall)
        var stats = PlayerBox(); stats.points = 20; stats.makes = 8
        gameplay.observe(MatchAchievementSnapshot(stats:stats))
        XCTAssertTrue(CosmeticReward.iceBall.unlocked(gameplay:gameplay,campaign:campaign,medals:medals))
        XCTAssertEqual(try JSONDecoder().decode(ExhibitionSettings.self,from:JSONEncoder().encode(settings)),settings)
        XCTAssertEqual(CosmeticReward.allCases.count,11)
    }

    func testLifetimeMatchRecordCountsActualStatsOnly() throws {
        var lifetime = LifetimeMatchRecord()
        var stats = PlayerBox(); stats.points = 3; stats.makes = 1; stats.attempts = 1
        lifetime.record(MatchAchievementSnapshot(stats:stats,buzzers:1,victory:true),home:71,away:70)
        lifetime.record(MatchAchievementSnapshot(),home:52,away:60)
        lifetime.record(MatchAchievementSnapshot(),home:70,away:70)
        XCTAssertEqual(lifetime.games,3)
        XCTAssertEqual(lifetime.wins,1)
        XCTAssertEqual(lifetime.losses,1)
        XCTAssertEqual(lifetime.ties,1)
        XCTAssertEqual(lifetime.stats.points,3)
        XCTAssertEqual(lifetime.bestPoints,3)
        XCTAssertEqual(lifetime.buzzers,1)
        XCTAssertEqual(try JSONDecoder().decode(LifetimeMatchRecord.self,from:JSONEncoder().encode(lifetime)),lifetime)
    }
    func testCompletionCosmeticsRequireFullCollections() {
        var medals = ArcadeMedalBook()
        let gameplay = GameplayAchievementBook(), campaign = CampaignAchievementBook()
        XCTAssertFalse(CosmeticReward.platinumCourt.unlocked(gameplay:gameplay,campaign:campaign,medals:medals))
        medals.importLegacy(Set(ArcadeChallenge.allCases.map(\.id)))
        XCTAssertFalse(CosmeticReward.platinumCourt.unlocked(gameplay:gameplay,campaign:campaign,medals:medals))
    }

    func testLeagueCenterUsesActualSeasonResults() {
        let league = League.generate()
        var season = Season(league:league,user:league.schools[0].id)
        XCTAssertTrue(season.leagueNews().isEmpty)
        XCTAssertTrue(season.recordedLeaders(.assists).isEmpty)
        guard let game = season.next else { return XCTFail("Missing game") }
        XCTAssertTrue(season.record(id:game.id,userPoints:71,opponentPoints:69))
        let summary = season.teamSummaries().first { $0.id == season.user }
        XCTAssertEqual(summary?.record.wins,1)
        XCTAssertEqual(summary?.lastTenWins,1)
        XCTAssertEqual(summary?.streak,1)
        XCTAssertEqual(summary?.margin,2)
        let story = season.leagueNews().first { $0.id == "game-"+game.id }
        XCTAssertNotNil(story)
        // A rivalry or upset can take editorial precedence over the close-finish label.
        XCTAssertTrue(["Close finish","Rivalry","Upset alert"].contains(story?.category ?? ""))
        XCTAssertTrue(story?.detail.contains("71 – 69") == true)
        XCTAssertTrue(story?.detail.contains("Played") == true)
        XCTAssertTrue(season.leagueNews(limit:0).isEmpty)
        XCTAssertTrue(season.recordedLeaders(.scoring).isEmpty)
    }

    func testRankingMovementAndBracketProjection() {
        for league in [League.generate(),League.generateExpanded()] {
            var season = Season(league:league,user:league.schools[0].id)
            let fieldSize = season.isExpanded ? 68 : 16
            let projections = season.tournamentProjection()
            XCTAssertEqual(projections.count,fieldSize+4)
            XCTAssertEqual(Set(projections.map(\.id)).count,projections.count)
            XCTAssertEqual(projections.filter { $0.status == "Projected automatic bid" }.count,league.conferences.count)
            XCTAssertTrue(season.rankingMovement().allSatisfy { $0.change == 0 })
            season.simulateRound()
            XCTAssertEqual(season.rankingMovement().count,25)
            XCTAssertEqual(season.records(throughRound:0).values.reduce(0) { $0+$1.count },0)
            XCTAssertFalse(season.scoringRace().isEmpty)
        }
    }

    func testSchoolArchivesAndPollHistoryUseSavedResults() {
        let league = League.generate()
        var season = Season(league:league,user:league.schools[0].id)
        XCTAssertEqual(season.schoolPollHistory(season.user).map(\.round),[0])
        XCTAssertTrue(season.schoolGameRecords(season.user).isEmpty)
        guard let game = season.next else { return XCTFail("Missing game") }
        XCTAssertTrue(season.record(id:game.id,userPoints:88,opponentPoints:65))
        let archive = season.schoolSeasonArchives().first { $0.id == season.user }
        XCTAssertEqual(archive?.wins,1)
        XCTAssertEqual(archive?.mostPoints?.scored,88)
        XCTAssertEqual(archive?.biggestWin?.margin,23)
        XCTAssertEqual(season.schoolPollHistory(season.user).map(\.round),[0,game.round])
        XCTAssertEqual(season.schoolSeasonArchives().count,league.schools.count)
    }

    func testPortraitCourtInputMatchesScreenDirections() {
        XCTAssertEqual(CourtOrientation.worldInput(Vec(0,1),portrait:true),Vec(1,0))
        XCTAssertEqual(CourtOrientation.worldInput(Vec(1,0),portrait:true),Vec(0,-1))
        XCTAssertEqual(CourtOrientation.worldInput(Vec(-1,0),portrait:true),Vec(0,1))
        XCTAssertEqual(CourtOrientation.worldInput(Vec(0,-1),portrait:true),Vec(-1,0))
        let diagonal = Vec(0.6,0.8)
        XCTAssertEqual(CourtOrientation.worldInput(diagonal,portrait:false),diagonal)
        XCTAssertEqual(CourtOrientation.worldInput(diagonal,portrait:true).length,diagonal.length,accuracy:0.000001)
    }
}
