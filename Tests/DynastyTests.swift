import XCTest
@testable import CollegeBasketballCore
final class DynastyTests: XCTestCase {
    let league = League.generate()
    func testRecruitClassAndDeterminism() {
        let d = Dynasty(league:league,user:"NBR",seed:17)
        XCTAssertEqual(d,Dynasty(league:league,user:"NBR",seed:17))
        XCTAssertEqual(d.recruits.count,192); XCTAssertEqual(Set(d.recruits.map(\.id)).count,192)
        XCTAssertTrue(d.recruits.allSatisfy { (1...5).contains($0.stars) && $0.rival != d.school.id && $0.player.year == .freshman })
    }
    func testBudgetOffersAndInvalidActions() {
        var d = Dynasty(league:league,user:"NBR",seed:17); let id = d.recruits[0].id
        XCTAssertFalse(d.advanceYear()); XCTAssertFalse(d.scout("unknown")); XCTAssertFalse(d.contact("unknown")); XCTAssertFalse(d.offer("unknown"))
        XCTAssertTrue(d.scout(id)); XCTAssertFalse(d.scout(id)); XCTAssertEqual(d.points,90)
        let initial = d.interest(d.recruits[0]); for _ in 0..<4 { XCTAssertTrue(d.contact(id)) }
        XCTAssertFalse(d.contact(id)); XCTAssertEqual(d.points,10); XCTAssertGreaterThan(d.interest(d.recruits[0]),initial)
        let slots = d.availableOffers; XCTAssertGreaterThan(slots,0)
        for r in d.recruits.prefix(slots) { XCTAssertTrue(d.offer(r.id)) }
        XCTAssertEqual(d.availableOffers,0); XCTAssertFalse(d.offer(d.recruits[slots].id)); d.withdraw(id); XCTAssertEqual(d.availableOffers,1)
        d.advanceRound(); XCTAssertEqual(d.points,100); XCTAssertEqual(d.effort(id).contact,80)
    }
    func testSigningAndGraduation() {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let old = d.school, recruit = d.recruits.first { $0.stars == 1 }!
        XCTAssertTrue(d.offer(recruit.id)); for _ in 0..<2 { for _ in 0..<5 { XCTAssertTrue(d.contact(recruit.id)) }; d.advanceRound() }
        XCTAssertFalse(d.contact(recruit.id)); XCTAssertGreaterThanOrEqual(d.interest(recruit),recruit.difficulty)
        d.finishSeason(); let wins = d.careerWins; XCTAssertTrue(d.advanceYear()); XCTAssertEqual(d.year,2027); XCTAssertEqual(d.careerWins,wins)
        XCTAssertTrue(d.school.roster.contains{$0.id == recruit.id}); XCTAssertTrue(d.history[0].signed.contains(recruit.player.name))
        for p in old.roster { let next = d.school.roster.first{$0.id == p.id}; if p.year == .senior { XCTAssertNil(next) } else { XCTAssertEqual(next?.year,ClassYear.allCases[ClassYear.allCases.firstIndex(of:p.year)!+1]); XCTAssertGreaterThanOrEqual(next!.overall,p.overall); XCTAssertLessThanOrEqual(next!.overall,max(p.potential,p.overall)) } }
        XCTAssertTrue(d.board.isEmpty); XCTAssertEqual(d.points,100); XCTAssertEqual(d.season.round,1)
    }
    func testSaveResumeAndPlayedResult() throws {
        var d = Dynasty(league:league,user:"NBR",seed:20); let r = d.recruits[1]; _ = d.scout(r.id); _ = d.offer(r.id); _ = d.contact(r.id)
        let g = d.season.next!; XCTAssertTrue(d.record(id:g.id,userPoints:70,opponentPoints:65)); XCTAssertFalse(d.record(id:g.id,userPoints:1,opponentPoints:2))
        var copy = try JSONDecoder().decode(Dynasty.self,from:JSONEncoder().encode(d)); XCTAssertEqual(copy,d)
        d.finishSeason(); copy.finishSeason(); XCTAssertTrue(d.advanceYear()); XCTAssertTrue(copy.advanceYear()); XCTAssertEqual(d,copy)
    }
    func testTenYearRosterIntegrity() throws {
        var d = Dynasty(league:league,user:"NBR",seed:42); var allWins = 0
        for y in 0..<10 {
            if d.needsCoachingJob {
                let offer = try XCTUnwrap(d.availableCoachingOffers.first)
                XCTAssertTrue(d.acceptCoachingOffer(offer.id))
            }
            d.finishSeason(); allWins += d.season.records()[d.school.id]!.wins; XCTAssertTrue(d.advanceYear()); XCTAssertEqual(d.year,2027+y)
            let players = d.season.league.schools.flatMap(\.roster); XCTAssertEqual(Set(players.map(\.id)).count,players.count)
            for s in d.season.league.schools { XCTAssertTrue((12...13).contains(s.roster.count)); XCTAssertEqual(Set(s.roster.map(\.number)).count,s.roster.count); XCTAssertEqual(Set(s.starters.map(\.position)).count,5); XCTAssertTrue((1...5).contains(s.prestige)) }
        }
        XCTAssertEqual(d.history.count,10); XCTAssertEqual(d.careerWins,allWins)
    }

    func testExpandedRecruitingClassAndSave() throws {
        let league = League.generateExpanded()
        let d = Dynasty(league:league,user:"X001",seed:17)
        XCTAssertEqual(d.recruitingClassSize,2184)
        XCTAssertEqual(d.recruits.count,2184)
        XCTAssertEqual(Set(d.recruits.map(\.id)).count,2184)
        XCTAssertEqual(Set(d.recruits.map(\.player.name)).count,2184)
        XCTAssertEqual(Set(d.recruits.map(\.region)),Set(league.conferences))
        XCTAssertEqual(Set(d.recruits.map(\.player.position)),Set(Position.allCases))
        XCTAssertTrue(d.recruits.allSatisfy { $0.rival != d.school.id && league.school($0.rival) != nil })
        XCTAssertEqual(d,Dynasty(league:league,user:"X001",seed:17))
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }
    func testExpandedDynastyOffseasonAndPortal() throws {
        var d = Dynasty(league:League.generateExpanded(),user:"X001",seed:17)
        let schoolIDs = d.season.league.schools.map(\.id)
        let recruit = d.recruits.first { $0.stars == 1 }!
        XCTAssertTrue(d.offer(recruit.id))
        for _ in 0..<2 {
            for _ in 0..<5 { XCTAssertTrue(d.contact(recruit.id)) }
            d.advanceRound()
        }
        d.finishSeason()
        XCTAssertEqual(d.season.nationalSeeds.count,68)
        XCTAssertTrue(d.openPortal())
        let candidates = try XCTUnwrap(d.market?.candidates)
        XCTAssertFalse(candidates.isEmpty)
        XCTAssertLessThanOrEqual(candidates.count,363)
        XCTAssertEqual(Set(candidates.map(\.id)).count,candidates.count)
        XCTAssertTrue(candidates.allSatisfy { $0.source != d.school.id && $0.player.year != .senior })
        XCTAssertTrue(d.advanceYear())
        XCTAssertEqual(d.year,2027)
        XCTAssertEqual(d.season.league.schools.map(\.id),schoolIDs)
        XCTAssertEqual(d.recruits.count,2184)
        XCTAssertEqual(d.season.games.count,4732)
        XCTAssertEqual(d.history.count,1)
        XCTAssertTrue(d.school.roster.contains { $0.id == recruit.id })
        XCTAssertNil(d.market)
        let players = d.season.league.schools.flatMap(\.roster)
        XCTAssertEqual(Set(players.map(\.id)).count,players.count)
        for team in d.season.league.schools {
            XCTAssertTrue((12...13).contains(team.roster.count))
            XCTAssertEqual(Set(team.roster.map(\.number)).count,team.roster.count)
            XCTAssertEqual(team.starters.map(\.position),Position.allCases)
        }
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }

    func testCampusVisitRequiresScoutingOfferAndBudget() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let recruit = d.recruits[0]
        XCTAssertFalse(d.scheduleVisit(recruit.id))
        XCTAssertTrue(d.scout(recruit.id))
        XCTAssertFalse(d.scheduleVisit(recruit.id))
        XCTAssertTrue(d.offer(recruit.id))
        let initial = d.interest(recruit)
        let week = try XCTUnwrap(d.nextVisitRound(for:recruit.id))
        XCTAssertTrue(d.scheduleVisit(recruit.id))
        XCTAssertEqual(d.points,60)
        XCTAssertFalse(d.scheduleVisit(recruit.id))
        XCTAssertEqual(d.interest(recruit),initial)
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
        while d.season.round <= week { d.advanceRound() }
        let bonus = try XCTUnwrap(d.effort(recruit.id).visitBonus)
        XCTAssertTrue((6...24).contains(bonus))
        XCTAssertEqual(d.interest(recruit),min(100,initial+bonus))
        XCTAssertFalse(d.scheduleVisit(recruit.id))
    }
    func testCampusVisitWithdrawalClearsPendingVisitAndLegacyEffortDecodes() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let id = d.recruits[0].id
        XCTAssertTrue(d.scout(id)); XCTAssertTrue(d.offer(id))
        XCTAssertTrue(d.scheduleVisit(id))
        d.withdraw(id)
        XCTAssertNil(d.effort(id).visitRound)
        XCTAssertNil(d.effort(id).visitBonus)
        XCTAssertEqual(d.points,60)
        let legacy = Data("{\"scouted\":true,\"offered\":true,\"contact\":20}".utf8)
        let effort = try JSONDecoder().decode(RecruitingEffort.self,from:legacy)
        XCTAssertNil(effort.visitRound)
        XCTAssertNil(effort.visitBonus)
        XCTAssertEqual(effort.contact,20)
    }

    func testRecruitingCompetitionGrowsAndIsDeterministic() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let recruit = try XCTUnwrap(d.recruits.first { $0.stars == 1 })
        let starting = d.rivalInterest(recruit)
        XCTAssertGreaterThanOrEqual(d.signingTarget(recruit),recruit.difficulty)
        for _ in 0..<12 { d.advanceRound() }
        XCTAssertGreaterThan(d.rivalInterest(recruit),starting)
        XCTAssertLessThanOrEqual(d.rivalInterest(recruit),95)
        let loaded = try Dynasty.loadSave(JSONEncoder().encode(d))
        XCTAssertEqual(loaded.rivalInterest(recruit),d.rivalInterest(recruit))
    }
    func testEarlyCommitmentReservesScholarshipAndSigns() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let recruit = try XCTUnwrap(d.recruits.first { $0.stars == 1 })
        XCTAssertTrue(d.scout(recruit.id))
        XCTAssertTrue(d.offer(recruit.id))
        let available = d.availableOffers
        for _ in 0..<4 { XCTAssertTrue(d.contact(recruit.id)) }
        d.advanceRound()
        for _ in 0..<5 { XCTAssertTrue(d.contact(recruit.id)) }
        d.advanceRound()
        XCTAssertTrue(d.contact(recruit.id))
        while d.season.round <= 8 { d.advanceRound() }
        XCTAssertEqual(d.effort(recruit.id).committedRound,8)
        XCTAssertEqual(d.earlyCommitmentCount,1)
        XCTAssertEqual(d.availableOffers,available)
        d.withdraw(recruit.id)
        XCTAssertTrue(d.effort(recruit.id).offered)
        XCTAssertFalse(d.contact(recruit.id))
        XCTAssertFalse(d.scheduleVisit(recruit.id))
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
        d.finishSeason()
        XCTAssertTrue(d.advanceYear())
        XCTAssertTrue(d.school.roster.contains { $0.id == recruit.id })
        XCTAssertTrue(d.history.last?.signed.contains(recruit.player.name) == true)
        XCTAssertEqual(d.earlyCommitmentCount,0)
    }

    func testSigningClassRankingsAndPipelinePersistAcrossYears() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let recruit = try XCTUnwrap(d.recruits.first { $0.stars == 1 })
        XCTAssertEqual(d.pipelineBonus(for:recruit.region),0)
        XCTAssertNil(d.lastSigningClasses)
        XCTAssertTrue(d.offer(recruit.id))
        for _ in 0..<2 {
            for _ in 0..<5 { XCTAssertTrue(d.contact(recruit.id)) }
            d.advanceRound()
        }
        d.finishSeason()
        XCTAssertTrue(d.advanceYear())
        let classes = try XCTUnwrap(d.lastSigningClasses)
        XCTAssertEqual(classes.count,32)
        XCTAssertEqual(Set(classes.map(\.id)).count,32)
        XCTAssertEqual(classes.map(\.score),classes.map(\.score).sorted(by:>))
        let own = try XCTUnwrap(classes.first { $0.id == d.school.id })
        XCTAssertEqual(own.signings,1)
        XCTAssertEqual(own.totalStars,1)
        XCTAssertEqual(d.pipelineLevel(for:recruit.region),2)
        XCTAssertEqual(d.pipelineBonus(for:recruit.region),4)
        XCTAssertEqual(d.history.last?.recruitingRank,d.lastRecruitingRank)
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
        d.finishSeason()
        XCTAssertTrue(d.advanceYear())
        XCTAssertEqual(d.pipelineLevel(for:recruit.region),1)
    }
    func testExpandedSigningClassesCoverEverySchool() throws {
        var d = Dynasty(league:League.generateExpanded(),user:"X001",seed:17)
        d.finishSeason()
        XCTAssertTrue(d.advanceYear())
        let classes = try XCTUnwrap(d.lastSigningClasses)
        XCTAssertEqual(classes.count,364)
        XCTAssertEqual(Set(classes.map(\.id)),Set(d.season.league.schools.map(\.id)))
        XCTAssertEqual(classes.reduce(0) { $0+$1.signings },
            d.season.league.schools.flatMap(\.roster).filter { $0.id.hasPrefix("R-2026-") }.count)
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }

    func testMultipleRecruitingCompetitorsAreStable() throws {
        var d = Dynasty(league:League.generateExpanded(),user:"X001",seed:17)
        let recruit = d.recruits[0]
        let competitors = d.competitors(for:recruit)
        XCTAssertEqual(competitors.count,3)
        XCTAssertEqual(Set(competitors.map(\.id)).count,3)
        XCTAssertTrue(competitors.contains { $0.id == recruit.rival })
        XCTAssertTrue(competitors.allSatisfy { $0.id != d.school.id && (0...95).contains($0.interest) })
        XCTAssertEqual(competitors.map(\.interest),competitors.map(\.interest).sorted(by:>))
        XCTAssertGreaterThanOrEqual(d.signingTarget(recruit),competitors[0].interest)
        d.advanceRound()
        XCTAssertEqual(Set(d.competitors(for:recruit).map(\.id)),Set(competitors.map(\.id)))
        let restored = try Dynasty.loadSave(JSONEncoder().encode(d))
        XCTAssertEqual(restored.competitors(for:recruit),d.competitors(for:recruit))
    }
    func testScoutingEvaluationRevealsRatingsAndPersists() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let recruit = d.recruits[0]
        let rating = recruit.player.overall
        XCTAssertGreaterThan(recruit.highSchoolStats.points,0)
        XCTAssertEqual(recruit.highSchoolStats,recruit.highSchoolStats)
        XCTAssertNil(d.scoutingRange(for:recruit,rating:rating))
        XCTAssertFalse(d.evaluate(recruit.id))
        XCTAssertTrue(d.scout(recruit.id))
        let range = try XCTUnwrap(d.scoutingRange(for:recruit,rating:rating))
        XCTAssertTrue(range.contains(rating))
        XCTAssertGreaterThan(range.upperBound,range.lowerBound)
        XCTAssertTrue(d.evaluate(recruit.id))
        XCTAssertEqual(d.points,70)
        XCTAssertFalse(d.evaluate(recruit.id))
        XCTAssertEqual(d.scoutingRange(for:recruit,rating:rating),rating...rating)
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }

    func testCoachingContractAndAnnualReview() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let contract = d.contract
        XCTAssertEqual(contract.schoolID,d.school.id)
        XCTAssertEqual(contract.endYear-contract.startYear,2)
        XCTAssertEqual(d.reputation,40)
        for _ in 0..<26 {
            let game = try XCTUnwrap(d.season.next)
            XCTAssertTrue(d.record(id:game.id,userPoints:100,opponentPoints:40))
            d.advanceRound()
        }
        d.finishSeason()
        XCTAssertTrue(d.advanceYear())
        let review = try XCTUnwrap(d.history.last?.coachReview)
        XCTAssertEqual(review.regularWins,26)
        XCTAssertGreaterThan(review.reputation,40)
        XCTAssertEqual(d.contract,contract)
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }
    func testCoachingHotSeatDismissalAndRecovery() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        for _ in 0..<3 {
            for _ in 0..<26 {
                let game = try XCTUnwrap(d.season.next)
                XCTAssertTrue(d.record(id:game.id,userPoints:30,opponentPoints:100))
                d.advanceRound()
            }
            d.finishSeason()
            XCTAssertTrue(d.advanceYear())
        }
        XCTAssertEqual(d.jobStanding,.dismissed)
        XCTAssertTrue(d.needsCoachingJob)
        XCTAssertLessThanOrEqual(d.reputation,15)
        XCTAssertEqual(d.contract.endYear,d.year-1)
        XCTAssertFalse(d.history.last?.coachReview?.renewed ?? true)
        XCTAssertEqual(d.availableCoachingOffers.count,5)
        XCTAssertTrue(d.availableCoachingOffers.allSatisfy { $0.id != d.school.id })
        let old = d
        d.advanceRound()
        d.finishSeason()
        XCTAssertFalse(d.advanceYear())
        XCTAssertFalse(d.scout(d.recruits[0].id))
        XCTAssertFalse(d.offer(d.recruits[0].id))
        XCTAssertEqual(d,old)
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
        let offer = try XCTUnwrap(d.availableCoachingOffers.first)
        XCTAssertTrue(d.acceptCoachingOffer(offer.id))
        XCTAssertFalse(d.needsCoachingJob)
        XCTAssertEqual(d.school.id,offer.id)
        XCTAssertEqual(d.history,old.history)
        XCTAssertEqual(d.reputation,old.reputation)
        XCTAssertEqual(d.contract,offer.contract)
        d.advanceRound()
        XCTAssertEqual(d.season.round,2)
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }

    func testCoachingCarouselMovePreservesUniverseAndHistory() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        XCTAssertTrue(d.availableCoachingOffers.isEmpty)
        XCTAssertFalse(d.acceptCoachingOffer("RWS"))
        for _ in 0..<26 {
            let game = try XCTUnwrap(d.season.next)
            XCTAssertTrue(d.record(id:game.id,userPoints:100,opponentPoints:40))
            d.advanceRound()
        }
        d.finishSeason()
        XCTAssertTrue(d.advanceYear())
        let offers = d.availableCoachingOffers
        XCTAssertFalse(offers.isEmpty)
        XCTAssertLessThanOrEqual(offers.count,8)
        let offer = try XCTUnwrap(offers.first)
        let universe = d.season.league
        let history = d.history
        let reputation = d.reputation
        let old = d.school.id
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
        XCTAssertTrue(d.acceptCoachingOffer(offer.id))
        XCTAssertEqual(d.school.id,offer.id)
        XCTAssertEqual(d.season.league,universe)
        XCTAssertEqual(d.history,history)
        XCTAssertEqual(d.reputation,reputation)
        XCTAssertEqual(d.contract,offer.contract)
        XCTAssertEqual(d.coachingMoves?.last?.fromSchool,old)
        XCTAssertEqual(d.coachingMoves?.last?.toSchool,offer.id)
        XCTAssertTrue(d.recruits.allSatisfy { $0.rival != offer.id })
        XCTAssertTrue(d.availableCoachingOffers.isEmpty)
        XCTAssertFalse(d.acceptCoachingOffer(old))
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }
    func testCoachingOffersExpireWhenSeasonStarts() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        for _ in 0..<26 {
            let game = try XCTUnwrap(d.season.next)
            XCTAssertTrue(d.record(id:game.id,userPoints:100,opponentPoints:40))
            d.advanceRound()
        }
        d.finishSeason()
        XCTAssertTrue(d.advanceYear())
        let offer = try XCTUnwrap(d.availableCoachingOffers.first)
        d.advanceRound()
        XCTAssertTrue(d.availableCoachingOffers.isEmpty)
        XCTAssertFalse(d.acceptCoachingOffer(offer.id))
        XCTAssertEqual(d.school.id,"NBR")
    }

    func testAssistantHiringBudgetAndPreseasonRestrictions() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let recruit = d.recruits[0]
        let initial = d.interest(recruit)
        let recruiting = try XCTUnwrap(d.assistantCandidates(for:.recruiting).last)
        let development = try XCTUnwrap(d.assistantCandidates(for:.development).last)
        let scout = try XCTUnwrap(d.assistantCandidates(for:.scouting).first)
        XCTAssertTrue(d.hireAssistant(recruiting.id,role:.recruiting))
        XCTAssertEqual(d.interest(recruit),min(100,initial+d.recruitingStaffBonus))
        XCTAssertFalse(d.hireAssistant(recruiting.id,role:.recruiting))
        XCTAssertTrue(d.hireAssistant(development.id,role:.development))
        XCTAssertEqual(d.assistantFunds,20)
        XCTAssertFalse(d.hireAssistant(scout.id,role:.scouting))
        XCTAssertTrue(d.releaseAssistant(.development))
        XCTAssertTrue(d.hireAssistant(scout.id,role:.scouting))
        XCTAssertEqual(d.assistantSpending,200)
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
        d.advanceRound()
        XCTAssertFalse(d.releaseAssistant(.scouting))
        XCTAssertFalse(d.hireAssistant(development.id,role:.development))
    }
    func testAssistantDevelopmentBonusAndAnnualSkillGrowth() throws {
        var staffed = Dynasty(league:league,user:"NBR",seed:17)
        var baseline = staffed
        let candidate = try XCTUnwrap(staffed.assistantCandidates(for:.development).last)
        XCTAssertTrue(staffed.hireAssistant(candidate.id,role:.development))
        XCTAssertGreaterThan(staffed.developmentStaffBonus,0)
        staffed.finishSeason()
        baseline.finishSeason()
        XCTAssertTrue(staffed.advanceYear())
        XCTAssertTrue(baseline.advanceYear())
        let coach = try XCTUnwrap(staffed.assistant(for:.development))
        XCTAssertGreaterThan(coach.skill,candidate.skill)
        let other = Dictionary(uniqueKeysWithValues:baseline.school.roster.map { ($0.id,$0) })
        let pairs = staffed.school.roster.compactMap { player in other[player.id].map { (player,$0) } }
        XCTAssertTrue(pairs.contains { $0.0.overall > $0.1.overall })
        XCTAssertTrue(pairs.allSatisfy { $0.0.overall >= $0.1.overall })
        XCTAssertEqual(staffed,try Dynasty.loadSave(JSONEncoder().encode(staffed)))
    }

    func testRedshirtPreservesEligibilityAndScholarship() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17,injuriesEnabled:true)
        let player = try XCTUnwrap(d.school.roster.first { p in
            p.year != .senior && d.school.roster.filter { $0.position == p.position }.count > 1
        })
        let slots = d.availableOffers
        XCTAssertTrue(d.setRedshirt(player.id,enabled:true))
        XCTAssertTrue(d.isRedshirting(player.id))
        XCTAssertEqual(d.availableOffers,slots)
        XCTAssertFalse(d.season.availableSchool(d.school.id)!.roster.contains { $0.id == player.id })
        XCTAssertTrue(d.setRedshirt(player.id,enabled:false))
        XCTAssertTrue(d.setRedshirt(player.id,enabled:true))
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
        d.advanceRound()
        XCTAssertFalse(d.setRedshirt(player.id,enabled:false))
        d.finishSeason()
        XCTAssertFalse((d.season.injuryHistory ?? []).contains { $0.playerID == player.id })
        XCTAssertTrue(d.advanceYear())
        let returned = try XCTUnwrap(d.school.roster.first { $0.id == player.id })
        XCTAssertEqual(returned.year,player.year)
        XCTAssertGreaterThanOrEqual(returned.overall,player.overall)
        XCTAssertTrue(d.hasUsedRedshirt(player.id))
        XCTAssertTrue(d.season.redshirts.isEmpty)
        XCTAssertTrue(d.history.last?.redshirtedPlayers?.contains(player.name) == true)
        XCTAssertFalse(d.setRedshirt(player.id,enabled:true))
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }
    func testRedshirtsProtectPlayableRosterAndLockAfterGame() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        for player in d.school.roster {
            _ = d.setRedshirt(player.id,enabled:true)
        }
        let active = try XCTUnwrap(d.season.availableSchool(d.school.id))
        XCTAssertGreaterThanOrEqual(active.roster.count,8)
        XCTAssertTrue(Position.allCases.allSatisfy { pos in active.roster.contains { $0.position == pos } })
        XCTAssertFalse(d.season.redshirts.isEmpty)
        let id = try XCTUnwrap(d.season.redshirts.first)
        let game = try XCTUnwrap(d.season.next)
        XCTAssertTrue(d.record(id:game.id,userPoints:80,opponentPoints:60))
        XCTAssertFalse(d.setRedshirt(id,enabled:false))
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }

    func testMedicalRedshirtForEarlySeasonEndingInjury() throws {
        var match: Dynasty?
        var playerID: String?
        // Find a genuine deterministic injury, rather than fabricating a save.
        for seed in 1...160 {
            var d = Dynasty(league:league,user:"NBR",seed:UInt64(seed),injuriesEnabled:true)
            for _ in 0..<7 { d.advanceRound() }
            if let player = d.school.roster.first(where: { d.canMedicalRedshirt($0.id) }) {
                match = d; playerID = player.id; break
            }
        }
        var d = try XCTUnwrap(match)
        let id = try XCTUnwrap(playerID)
        let player = try XCTUnwrap(d.school.roster.first { $0.id == id })
        XCTAssertLessThanOrEqual(d.season.eligibleGames(for:id),7)
        XCTAssertEqual(d.season.injury(for:id)?.type,.majorKnee)
        let slots = d.availableOffers
        XCTAssertTrue(d.medicalRedshirt(id))
        XCTAssertFalse(d.medicalRedshirt(id))
        XCTAssertEqual(d.availableOffers,slots)
        XCTAssertFalse(d.season.availableSchool(d.school.id)!.roster.contains { $0.id == id })
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
        d.finishSeason()
        XCTAssertTrue(d.advanceYear())
        let returned = try XCTUnwrap(d.school.roster.first { $0.id == id })
        XCTAssertEqual(returned.year,player.year)
        XCTAssertTrue(d.hasUsedRedshirt(id))
        XCTAssertFalse(d.setRedshirt(id,enabled:true))
        XCTAssertTrue(d.history.last?.medicalRedshirtedPlayers?.contains(player.name) == true)
        XCTAssertTrue(d.season.medicalRedshirts.isEmpty)
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }
    func testMedicalRedshirtRejectsHealthyPlayers() {
        var d = Dynasty(league:league,user:"NBR",seed:17,injuriesEnabled:true)
        let player = d.school.roster[0]
        XCTAssertFalse(d.canMedicalRedshirt(player.id))
        XCTAssertFalse(d.medicalRedshirt(player.id))
        XCTAssertFalse(d.medicalRedshirt("unknown"))
        XCTAssertTrue(d.season.medicalRedshirts.isEmpty)
    }

    func testMedicalStaffHiringAndRehabilitation() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17,injuriesEnabled:true)
        let trainer = try XCTUnwrap(d.assistantCandidates(for:.medical).last)
        XCTAssertTrue(d.hireAssistant(trainer.id,role:.medical))
        XCTAssertEqual(d.assistantSpending,140)
        XCTAssertEqual(d.medicalTier,3)
        XCTAssertEqual(d.season.injuryRiskPercent,9)
        XCTAssertEqual(d.season.rehabilitationBonus,2)
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
        XCTAssertTrue(d.releaseAssistant(.medical))
        XCTAssertEqual(d.season.injuryRiskPercent,12)
        XCTAssertEqual(d.season.rehabilitationBonus,0)
        XCTAssertTrue(d.hireAssistant(trainer.id,role:.medical))
        d.advanceRound()
        XCTAssertFalse(d.releaseAssistant(.medical))
        d.finishSeason()
        XCTAssertTrue(d.advanceYear())
        XCTAssertEqual(d.season.medicalStaffTier,3)
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }
    func testMedicalStaffReducesOrdinaryInjuryBurden() throws {
        var normalCount = 0, trainedCount = 0, normalAbsence = 0, trainedAbsence = 0
        for seed in 1...8 {
            var baseline = Season(league:league,user:"NBR",seed:UInt64(seed),injuriesEnabled:true)
            var trained = baseline
            trained.configureMedicalStaff(tier:3)
            for _ in 0..<26 { baseline.simulateRound(); trained.simulateRound() }
            let ordinary = (baseline.injuryHistory ?? []).filter { $0.schoolID == baseline.user && $0.type != .majorKnee }
            let improved = (trained.injuryHistory ?? []).filter { $0.schoolID == trained.user && $0.type != .majorKnee }
            normalCount += ordinary.count
            trainedCount += improved.count
            normalAbsence += ordinary.reduce(0) { $0+$1.returnRound-$1.injuredRound-1 }
            trainedAbsence += improved.reduce(0) { $0+$1.returnRound-$1.injuredRound-1 }
            XCTAssertTrue((trained.injuryHistory ?? []).filter { $0.type == .majorKnee }.allSatisfy { $0.returnRound == 38 })
        }
        XCTAssertGreaterThan(normalCount,0)
        XCTAssertLessThanOrEqual(trainedCount,normalCount)
        XCTAssertLessThan(trainedAbsence,normalAbsence)
        let disabled = Dynasty(league:league,user:"NBR",seed:17)
        XCTAssertTrue(disabled.assistantCandidates(for:.medical).isEmpty)
    }

    func testDynastyHonorsSurviveOffseason() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        d.finishSeason()
        let honors = try XCTUnwrap(d.season.seasonHonors())
        XCTAssertTrue(d.advanceYear())
        XCTAssertEqual(d.history.last?.honors,honors)
        XCTAssertNil(d.season.seasonHonors())
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }

    func testRecordedCareerStatsSurviveGraduationAndSeasonRollover() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let senior = try XCTUnwrap(d.school.roster.first { $0.year == .senior })
        let game = try XCTUnwrap(d.season.next)
        let opponent = try XCTUnwrap(league.school(game.home == d.school.id ? game.away : game.home))
        func lines(_ school:School,scorer:String,score:Int) -> [RecordedPlayerLine] {
            school.roster.map { p in
                var stats = PlayerBox()
                if p.id == scorer { stats.points = score; stats.attempts = score/2; stats.makes = score/2; stats.rebounds = 4; stats.assists = 3; stats.steals = 2 }
                return RecordedPlayerLine(id:p.id,seconds:p.id == scorer ? 1200 : 0,stats:stats)
            }
        }
        let box = RecordedGameBox(home:lines(d.school,scorer:senior.id,score:80),
            away:lines(opponent,scorer:opponent.roster[0].id,score:60))
        XCTAssertTrue(d.record(id:game.id,userPoints:80,opponentPoints:60,userBox:box))
        XCTAssertEqual(d.careerRecords(schoolID:d.school.id).first?.stats.points,80)
        XCTAssertEqual(d.careerRecords().count,2)
        d.finishSeason()
        XCTAssertTrue(d.advanceYear())
        XCTAssertFalse(d.school.roster.contains { $0.id == senior.id })
        XCTAssertEqual(d.season.recordedBoxCount,0)
        XCTAssertEqual(d.history.last?.recordedStats?.count,2)
        let record = try XCTUnwrap(d.careerRecords(schoolID:"NBR",category:.rebounds).first)
        XCTAssertEqual(record.id,senior.id)
        XCTAssertEqual(record.stats.rebounds,4)
        XCTAssertEqual(record.stats.points,80)
        XCTAssertEqual(record.seasons,[2026])
        XCTAssertEqual(d.recordedCareerSeasons,1)
        let restored = try Dynasty.loadSave(JSONEncoder().encode(d))
        XCTAssertEqual(restored.careerRecords(),d.careerRecords())
    }
    func testRecordBookAggregatesAcrossSeasons() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let player = try XCTUnwrap(d.school.roster.first { $0.year == .freshman })
        for _ in 0..<2 {
            let game = try XCTUnwrap(d.season.next)
            let opponent = try XCTUnwrap(d.season.league.school(game.home == d.school.id ? game.away : game.home))
            func rows(_ school:School,id:String,score:Int) -> [RecordedPlayerLine] {
                school.roster.map { p in
                    var stats = PlayerBox()
                    if p.id == id { stats.points = score; stats.makes = score/2; stats.attempts = score/2 }
                    return RecordedPlayerLine(id:p.id,seconds:p.id == id ? 600 : 0,stats:stats)
                }
            }
            let box = RecordedGameBox(home:rows(d.school,id:player.id,score:80),away:rows(opponent,id:opponent.roster[0].id,score:60))
            XCTAssertTrue(d.record(id:game.id,userPoints:80,opponentPoints:60,userBox:box))
            d.finishSeason()
            XCTAssertTrue(d.advanceYear())
        }
        let line = try XCTUnwrap(d.careerRecords(schoolID:"NBR").first { $0.id == player.id })
        XCTAssertEqual(line.stats.points,160)
        XCTAssertEqual(line.games,2)
        XCTAssertEqual(line.seconds,1200)
        XCTAssertEqual(line.seasons.count,2)
        XCTAssertEqual(d.recordedCareerSeasons,2)
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
    }

    func testHallOfFameAndChampionshipCollections() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let senior = try XCTUnwrap(d.school.roster.first { $0.year == .senior })
        // A genuine recorded scoring milestone qualifies this graduating player.
        for _ in 0..<20 {
            let game = try XCTUnwrap(d.season.next)
            let opponent = try XCTUnwrap(d.season.league.school(game.home == d.school.id ? game.away : game.home))
            func lines(_ school:School,scorer:String,score:Int) -> [RecordedPlayerLine] {
                school.roster.map { p in
                    var stats = PlayerBox()
                    if p.id == scorer { stats.points = score; stats.makes = score/2; stats.attempts = score/2 }
                    return RecordedPlayerLine(id:p.id,seconds:p.id == scorer ? 1200 : 0,stats:stats)
                }
            }
            let box = RecordedGameBox(home:lines(d.school,scorer:senior.id,score:100),away:lines(opponent,scorer:opponent.roster[0].id,score:60))
            XCTAssertTrue(d.record(id:game.id,userPoints:100,opponentPoints:60,userBox:box))
            d.advanceRound()
        }
        d.finishSeason()
        let champion = try XCTUnwrap(d.season.champion)
        let conference = try XCTUnwrap(d.season.conferenceChampions.values.first)
        XCTAssertEqual(d.nationalTitleYears(schoolID:champion),[2026])
        XCTAssertEqual(d.conferenceTitleYears(schoolID:conference),[2026])
        XCTAssertTrue(d.advanceYear())
        let entry = try XCTUnwrap(d.hallOfFame?.first { $0.id == senior.id })
        XCTAssertEqual(entry.recordedPoints,2000)
        XCTAssertEqual(entry.number,senior.number)
        XCTAssertEqual(entry.schoolID,"NBR")
        XCTAssertEqual(d.nationalTitleYears(schoolID:champion),[2026])
        XCTAssertEqual(d.conferenceTitleYears(schoolID:conference),[2026])
        XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
        if d.canRetireJersey(senior.id) {
            XCTAssertTrue(d.retireJersey(senior.id))
            XCTAssertFalse(d.retireJersey(senior.id))
            XCTAssertTrue(d.retiredNumbers(schoolID:"NBR").contains(senior.number))
            d.finishSeason()
            XCTAssertTrue(d.advanceYear())
            XCTAssertFalse(d.season.league.school("NBR")!.roster.contains { $0.number == senior.number })
            XCTAssertEqual(d,try Dynasty.loadSave(JSONEncoder().encode(d)))
        } else {
            XCTAssertTrue(d.school.roster.contains { $0.number == senior.number })
            XCTAssertFalse(d.retireJersey(senior.id))
        }
    }
    func testLegacyRejectsUnknownJerseyRetirement() {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        XCTAssertFalse(d.retireJersey("unknown"))
        XCTAssertFalse(d.canRetireJersey("unknown"))
        XCTAssertTrue(d.retiredNumbers(schoolID:"NBR").isEmpty)
        XCTAssertTrue(d.nationalTitleYears(schoolID:"NBR").isEmpty)
    }

    func testSchoolReportCardsAndRecruitFit() throws {
        let expanded = League.generateExpanded()
        XCTAssertEqual(expanded.schools.count,364)
        for school in expanded.schools {
            XCTAssertEqual(school.reportCard.count,SchoolGradeCategory.allCases.count)
            XCTAssertTrue(school.reportCard.allSatisfy { (60...99).contains($0.score) && !$0.letter.isEmpty })
        }
        XCTAssertGreaterThan(Set(expanded.schools.map { $0.grade(.academics).score }).count,20)
        let d = Dynasty(league:league,user:"NBR",seed:17)
        let restored = try JSONDecoder().decode(Dynasty.self,from:JSONEncoder().encode(d))
        XCTAssertEqual(d.school.reportCard,restored.school.reportCard)
        XCTAssertEqual(Set(d.recruits.map { $0.campusPreference.rawValue }).count,10)
        for recruit in d.recruits {
            let grade = d.school.grade(recruit.campusPreference)
            let bonus = recruit.campusFitBonus(at:d.school)
            XCTAssertEqual(bonus,max(0,min(8,(grade.score-60)/4)))
            let base = 15 + d.school.prestige*7 + (recruit.region == d.school.conference ? 12 : 0) - recruit.stars*5
            XCTAssertEqual(d.interest(recruit),min(100,max(0,base+bonus)))
        }
        var improved = d.school
        improved.prestige = 5
        XCTAssertEqual(improved.grade(.academics),d.school.grade(.academics))
        XCTAssertGreaterThanOrEqual(improved.grade(.facilities).score,d.school.grade(.facilities).score)
    }

    func testPublicProspectRankingsAndRecruitingWire() {
        let d = Dynasty(league:league,user:"NBR",seed:17)
        let rows = d.prospectRankings()
        XCTAssertEqual(rows.count,d.recruits.count)
        XCTAssertEqual(rows.map(\.nationalRank),Array(1...rows.count))
        XCTAssertEqual(Set(rows.map(\.id)).count,rows.count)
        for position in Position.allCases {
            let group = rows.filter { $0.recruit.player.position == position }
            XCTAssertEqual(group.map(\.positionRank),Array(1..<(group.count+1)))
        }
        XCTAssertEqual(rows,d.prospectRankings())
        XCTAssertTrue(d.recruitingWire().isEmpty)
    }

    func testAIRecruitingCommitmentsAreReservedAndPersistent() throws {
        var d = Dynasty(league:league,user:"NBR",seed:17)
        let protected = d.recruits[0].id
        XCTAssertTrue(d.scout(protected))
        for _ in 0..<18 { d.advanceRound() }
        let commitments = try XCTUnwrap(d.aiCommitments)
        XCTAssertFalse(commitments.isEmpty)
        XCTAssertNil(commitments[protected])
        let recruitID = try XCTUnwrap(commitments.keys.sorted().first)
        XCTAssertFalse(d.offer(recruitID))
        XCTAssertFalse(d.contact(recruitID))
        XCTAssertTrue(d.recruitingWire().contains { $0.id == "ai-commit-"+recruitID })
        XCTAssertEqual(try Dynasty.loadSave(JSONEncoder().encode(d)).aiCommitments,commitments)
        d.finishSeason()
        let final = try XCTUnwrap(d.aiCommitments)
        XCTAssertTrue(d.advanceYear())
        XCTAssertNil(d.aiCommitments)
        for (id,commitment) in final {
            XCTAssertTrue(d.season.league.school(commitment.schoolID)?.roster.contains { $0.id == id } == true)
        }
    }
}
