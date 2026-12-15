import Foundation

public enum RecruitPriority: String, CaseIterable {
    case playingTime = "Playing time", prestige = "Program prestige", local = "Staying close to home", development = "Player development"
}
public struct HighSchoolStats: Equatable {
    public let points: Double, rebounds: Double, assists: Double, steals: Double
}
public struct RecruitingCompetitor: Identifiable, Equatable {
    public let id: String, interest: Int
}
public struct Recruit: Identifiable, Codable, Equatable {
    public let player: Prospect, stars: Int, region: String, rival: String
    public let difficulty: Int
    public var id: String { player.id }
    fileprivate var stableHash: UInt64 {
        id.utf8.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
    }
    public var priority: RecruitPriority {
        RecruitPriority.allCases[Int(stableHash % UInt64(RecruitPriority.allCases.count))]
    }
    /// Independent preference, preserving existing basketball priorities.
    public var campusPreference: SchoolGradeCategory {
        SchoolGradeCategory.allCases[Int((stableHash >> 16) % UInt64(SchoolGradeCategory.allCases.count))]
    }
    public func campusFitBonus(at school: School) -> Int {
        max(0,min(8,(school.grade(campusPreference).score - 60)/4))
    }
    /// Fictional high-school per-game averages, derived from ratings and position.
    public var highSchoolStats: HighSchoolStats {
        let h = stableHash
        let scoring = 80 + player.shooting * 2 + Int(h % 51)
        let boards = (player.position == .c || player.position == .pf ? 55 : 20) + player.defense/3 + Int((h >> 8) % 21)
        let assists = (player.position == .pg ? 42 : player.position == .sg ? 25 : 12) + player.speed/5 + Int((h >> 16) % 21)
        let steals = 5 + player.defense/8 + Int((h >> 24) % 9)
        return HighSchoolStats(points:Double(scoring)/10,rebounds:Double(boards)/10,
            assists:Double(assists)/10,steals:Double(steals)/10)
    }
}
public struct AIRecruitCommitment: Codable, Equatable {
    public let schoolID:String, round:Int
}
public struct RecruitingEffort: Codable, Equatable {
    public var scouted = false, offered = false, contact = 0
    public var visitRound: Int? = nil
    public var visitBonus: Int? = nil
    public var committedRound: Int? = nil
    public var fullyEvaluated: Bool? = nil
}
public struct PortalPlayer: Identifiable, Codable, Equatable {
    public let player: Prospect, source: String, targetInterest: Int
    public var id: String { player.id }
}
public struct OffseasonReport: Codable, Equatable {
    public var arrived: [String] = [], departed: [String] = [], missed: [String] = [], retained: [String] = []
    public var nilSpent = 0
}
public struct RosterMarket: Codable, Equatable {
    public var opened = false, candidates: [PortalPlayer] = [], offers: Set<String> = []
    public var pledges: [String:Int] = [:], meetings: Set<String> = []
}
public struct SigningClass: Identifiable, Codable, Equatable {
    public let id: String
    public let signings: Int, fiveStars: Int, fourStars: Int, threeStars: Int, totalStars: Int, score: Int
    public var averageStars: Double { signings == 0 ? 0 : Double(totalStars)/Double(signings) }
}
public enum CoachStanding: String, Codable, Equatable {
    case secure = "Secure", underReview = "Under review", hotSeat = "Hot seat", dismissed = "Dismissed"
}
public enum AssistantRole: String, CaseIterable, Codable {
    case recruiting = "Recruiting coordinator", development = "Player development", scouting = "Scouting coordinator"
    case medical = "Athletic trainer"
}
public struct AssistantCoach: Identifiable, Codable, Equatable {
    public let id: String, name: String, role: AssistantRole
    public let salaryThousands: Int, hiredYear: Int
    public var skill: Int
}
public struct CoachContract: Codable, Equatable {
    public let schoolID: String, startYear: Int, endYear: Int, salaryThousands: Int, targetWins: Int
    public let expectsNationalBid: Bool
    public static func initial(school:School,year:Int) -> CoachContract {
        let prestige = min(5,max(1,school.prestige))
        return CoachContract(schoolID:school.id,startYear:year,endYear:year+2,
            salaryThousands:100 + prestige*prestige*75,targetWins:8+prestige*3,
            expectsNationalBid:prestige >= 4)
    }
}
public struct CoachJobOffer: Identifiable, Codable, Equatable {
    public let contract: CoachContract
    public let previousWins: Int, previousLosses: Int, prestige: Int
    public var id: String { contract.schoolID }
}
public struct CoachMove: Codable, Equatable, Identifiable {
    public let year: Int, fromSchool: String, toSchool: String, salaryThousands: Int
    public var id: Int { year }
}
public struct CoachReview: Codable, Equatable {
    public let schoolID: String, year: Int, regularWins: Int, targetWins: Int
    public let nationalBid: Bool, expectsNationalBid: Bool
    public let reputation: Int, standing: CoachStanding, renewed: Bool
    public let salaryThousands: Int
    public var metExpectations: Bool { regularWins >= targetWins && (!expectsNationalBid || nationalBid) }
}
public enum CareerStatCategory: String, CaseIterable, Codable {
    case points = "Points", rebounds = "Rebounds", assists = "Assists", steals = "Steals", games = "Games played"
    public func value(_ row:CareerStatLine) -> Int {
        switch self {
        case .points: return row.stats.points
        case .rebounds: return row.stats.rebounds
        case .assists: return row.stats.assists
        case .steals: return row.stats.steals
        case .games: return row.games
        }
    }
}
public struct CareerStatLine: Identifiable, Equatable {
    public let id: String
    public var name: String
    public var schools: Set<String>, seasons: Set<Int>
    public var games: Int, seconds: Int, stats: PlayerBox
    public var ppg: Double { games == 0 ? 0 : Double(stats.points)/Double(games) }
}
public struct HallOfFameEntry: Codable, Equatable, Identifiable {
    public let id: String, name: String, schoolID: String
    public let number: Int, inductionYear: Int, nationalAwards: Int, allAmericanSeasons: Int
    public let recordedPoints: Int
}
public struct DynastyYear: Identifiable, Codable, Equatable {
    public let year: Int, wins: Int, losses: Int, champion: String, conferenceChampion: Bool, prestige: Int
    public let graduates: [String], signed: [String], missed: [String], walkOns: [String]
    public var marketReport: OffseasonReport? = nil
    public var recruitingRank: Int? = nil
    public var coachReview: CoachReview? = nil
    public var redshirtedPlayers: [String]? = nil
    public var medicalRedshirtedPlayers: [String]? = nil
    public var honors: SeasonHonors? = nil
    public var recordedStats: [RecordedSeasonLine]? = nil
    public var conferenceTitleSchools: [String]? = nil
    public var schoolArchives: [SchoolSeasonArchive]? = nil
    public var id: Int { year }
}
public struct Dynasty: Codable, Equatable {
    public private(set) var year = 2026, season: Season, recruits: [Recruit], board: [String:RecruitingEffort] = [:], points = 100, history: [DynastyYear] = []
    public private(set) var market: RosterMarket? = nil
    public private(set) var pipelines: [String:Int]? = nil
    public private(set) var lastSigningClasses: [SigningClass]? = nil
    public private(set) var aiCommitments: [String:AIRecruitCommitment]? = nil
    public private(set) var coachingContract: CoachContract? = nil
    public private(set) var coachingReputation: Int? = nil
    public private(set) var coachingStanding: CoachStanding? = nil
    public private(set) var coachingOffers: [CoachJobOffer]? = nil
    public private(set) var coachingMoves: [CoachMove]? = nil
    public private(set) var assistants: [AssistantCoach]? = nil
    public private(set) var usedRedshirts: Set<String>? = nil
    public private(set) var hallOfFame: [HallOfFameEntry]? = nil
    public private(set) var retiredJerseys: [String:[Int]]? = nil
    public func nationalTitleYears(schoolID:String) -> [Int] {
        history.filter { $0.champion == schoolID }.map(\.year) +
            (season.phase == .complete && season.champion == schoolID ? [year] : [])
    }
    public func conferenceTitleYears(schoolID:String) -> [Int] {
        history.filter { entry in
            if let ids = entry.conferenceTitleSchools { return ids.contains(schoolID) }
            return entry.conferenceChampion && entry.coachReview?.schoolID == schoolID
        }.map(\.year) + (season.phase == .complete && season.conferenceChampions.values.contains(schoolID) ? [year] : [])
    }
    public func retiredNumbers(schoolID:String) -> [Int] { retiredJerseys?[schoolID] ?? [] }
    public func canRetireJersey(_ playerID:String) -> Bool {
        guard !needsCoachingJob, season.canEditRedshirts,
              let entry = hallOfFame?.first(where: { $0.id == playerID && $0.schoolID == season.user }),
              !retiredNumbers(schoolID:season.user).contains(entry.number),
              retiredNumbers(schoolID:season.user).count < 8 else { return false }
        return !school.roster.contains { $0.number == entry.number }
    }
    @discardableResult public mutating func retireJersey(_ playerID:String) -> Bool {
        guard canRetireJersey(playerID), let entry = hallOfFame?.first(where: { $0.id == playerID }) else { return false }
        var numbers = retiredJerseys ?? [:]
        numbers[entry.schoolID,default:[]].append(entry.number)
        numbers[entry.schoolID]?.sort()
        retiredJerseys = numbers
        return true
    }
    private mutating func inductGraduates(honors:SeasonHonors?) {
        let seasons = history.compactMap(\.honors) + (honors.map { [$0] } ?? [])
        var national:[String:Int] = [:], allAmerican:[String:Int] = [:]
        for snapshot in seasons {
            for award in snapshot.awards where award.id == "national-poy" { national[award.player.id,default:0] += 1 }
            for id in Set(snapshot.awards.filter { $0.id.hasPrefix("all-american-") }.map { $0.player.id }) {
                allAmerican[id,default:0] += 1
            }
        }
        let points = Dictionary(uniqueKeysWithValues:careerRecords().map { ($0.id,$0.stats.points) })
        var entries = hallOfFame ?? []
        let existing = Set(entries.map(\.id))
        for team in season.league.schools {
            for player in team.roster where player.year == .senior && !existing.contains(player.id) {
                let n = national[player.id,default:0], aa = allAmerican[player.id,default:0], pts = points[player.id,default:0]
                guard n >= 1 || aa >= 2 || pts >= 2000 else { continue }
                entries.append(HallOfFameEntry(id:player.id,name:player.name,schoolID:team.id,number:player.number,
                    inductionYear:year,nationalAwards:n,allAmericanSeasons:aa,recordedPoints:pts))
            }
        }
        if !entries.isEmpty {
            hallOfFame = entries.sorted { a,b in a.inductionYear == b.inductionYear ? a.id < b.id : a.inductionYear < b.inductionYear }
        }
    }
    public func hasUsedRedshirt(_ id:String) -> Bool { usedRedshirts?.contains(id) == true }
    public func isRedshirting(_ id:String) -> Bool { season.allRedshirts.contains(id) }
    public func canMedicalRedshirt(_ id:String) -> Bool {
        !needsCoachingJob && !hasUsedRedshirt(id) && !season.medicalRedshirts.contains(id)
            && season.medicalRedshirtEligible(id)
    }
    @discardableResult public mutating func medicalRedshirt(_ id:String) -> Bool {
        guard canMedicalRedshirt(id) else { return false }
        return season.designateMedicalRedshirt(id)
    }
    public var canManageRedshirts: Bool { !needsCoachingJob && season.canEditRedshirts }
    @discardableResult public mutating func setRedshirt(_ id:String,enabled:Bool) -> Bool {
        guard canManageRedshirts, !enabled || !hasUsedRedshirt(id) else { return false }
        return season.setRedshirt(id,enabled:enabled)
    }
    public let seed: UInt64
    public var school: School { season.league.school(season.user)! }
    public var contract: CoachContract { coachingContract ?? .initial(school:school,year:year) }
    public var reputation: Int { coachingReputation ?? 40 }
    public var jobStanding: CoachStanding { coachingStanding ?? .secure }
    public var needsCoachingJob: Bool { jobStanding == .dismissed }
    public static let assistantBudget = 300
    public var assistantSpending: Int { (assistants ?? []).reduce(0) { $0+$1.salaryThousands } }
    public var assistantFunds: Int { Self.assistantBudget-assistantSpending }
    public var canManageStaff: Bool {
        !needsCoachingJob && season.round == 1 && season.phase == .regular
            && points == 100 && board.isEmpty && market == nil
            && season.current.allSatisfy { $0.winner == nil }
    }
    public func assistant(for role:AssistantRole) -> AssistantCoach? {
        assistants?.first { $0.role == role }
    }
    public var recruitingStaffBonus: Int {
        guard let staff = assistant(for:.recruiting) else { return 0 }
        return max(0,(staff.skill-35)/10)
    }
    public var developmentStaffBonus: Int {
        guard let staff = assistant(for:.development) else { return 0 }
        return max(1,(staff.skill-35)/20)
    }
    public var scoutingStaffRadius: Int {
        guard let staff = assistant(for:.scouting) else { return 5 }
        return max(2,5-max(1,(staff.skill-35)/20))
    }
    public var medicalTier: Int {
        guard season.injuriesAreEnabled, let trainer = assistant(for:.medical) else { return 0 }
        return trainer.skill >= 85 ? 3 : trainer.skill >= 65 ? 2 : 1
    }
    public func assistantCandidates(for role:AssistantRole) -> [AssistantCoach] {
        if role == .medical && !season.injuriesAreEnabled { return [] }
        let first = ["Jordan","Cameron","Morgan","Riley","Taylor","Avery","Parker","Casey","Quinn","Drew","Robin","Blair"]
        let last = ["Bennett","Hayes","Carter","Ellis","Grant","Brooks","Mills","Reed","Warren","Foster","Shaw","Lane"]
        let roleIndex = AssistantRole.allCases.firstIndex(of:role) ?? 0
        let code = season.user.utf8.reduce(seed &+ UInt64(year)) { ($0 ^ UInt64($1)) &* 1099511628211 }
        return (0..<3).map { tier in
            let index = roleIndex*3+tier
            let firstName = role == .medical ? first[9+tier] : first[(Int(code % 9)+index)%9]
            let lastName = role == .medical ? last[9+tier] : last[(Int((code >> 8) % 9)+index*2)%9]
            let skill = [48,68,85][tier] + Int((code >> (index*3))%5)
            return AssistantCoach(id:"A-\(year)-\(season.user)-\(roleIndex)-\(tier)",name:firstName+" "+lastName,
                role:role,salaryThousands:[60,100,140][tier],hiredYear:year,skill:skill)
        }
    }
    @discardableResult public mutating func hireAssistant(_ id:String,role:AssistantRole) -> Bool {
        guard canManageStaff, assistant(for:role) == nil,
              let candidate = assistantCandidates(for:role).first(where: { $0.id == id }),
              candidate.salaryThousands <= assistantFunds else { return false }
        if assistants == nil { assistants = [] }
        assistants?.append(candidate)
        if role == .medical { season.configureMedicalStaff(tier:medicalTier) }
        return true
    }
    @discardableResult public mutating func releaseAssistant(_ role:AssistantRole) -> Bool {
        guard canManageStaff, assistant(for:role) != nil else { return false }
        assistants?.removeAll { $0.role == role }
        if role == .medical { season.configureMedicalStaff(tier:0) }
        return true
    }
    public var regularSeasonWins: Int { season.records(regularOnly:true)[season.user]?.wins ?? 0 }
    public var availableCoachingOffers: [CoachJobOffer] {
        guard season.round == 1, season.phase == .regular, points == 100,
              board.isEmpty, market == nil, season.redshirts.isEmpty, season.current.allSatisfy({ $0.winner == nil }) else { return [] }
        return coachingOffers ?? []
    }
    private func makeCoachingOffers(in league:League,records:[String:TeamRecord],nextYear:Int) -> [CoachJobOffer] {
        // A simplified vacancy market: struggling programs seek a new coach.
        // Higher-prestige programs require stronger coaching reputations.
        if needsCoachingJob {
            // Guarantee a path back into coaching, even with zero reputation.
            let recovery = league.schools.filter { $0.id != season.user && records[$0.id] != nil }.sorted { a,b in
                if a.prestige != b.prestige { return a.prestige < b.prestige }
                let ap = records[a.id]?.pct ?? 0, bp = records[b.id]?.pct ?? 0
                return ap == bp ? a.id < b.id : ap < bp
            }
            return recovery.prefix(5).compactMap { team in
                guard let record = records[team.id] else { return nil }
                return CoachJobOffer(contract:.initial(school:team,year:nextYear),previousWins:record.wins,
                    previousLosses:record.losses,prestige:team.prestige)
            }
        }
        let candidates = league.schools.filter { team in
            guard team.id != season.user, let record = records[team.id] else { return false }
            let required = (team.prestige-1)*20
            return reputation >= required && record.pct <= (reputation >= 70 ? 0.60 : 0.50)
        }
        let ranked = candidates.sorted { a,b in
            if a.prestige != b.prestige { return a.prestige > b.prestige }
            let ap = records[a.id]?.pct ?? 0, bp = records[b.id]?.pct ?? 0
            return ap == bp ? a.id < b.id : ap < bp
        }
        return ranked.prefix(8).compactMap { team in
            guard let record = records[team.id] else { return nil }
            return CoachJobOffer(contract:.initial(school:team,year:nextYear),
                previousWins:record.wins,previousLosses:record.losses,prestige:team.prestige)
        }
    }
    @discardableResult public mutating func acceptCoachingOffer(_ schoolID:String) -> Bool {
        guard let offer = availableCoachingOffers.first(where: { $0.id == schoolID }),
              season.league.school(schoolID) != nil, schoolID != season.user else { return false }
        let previous = season.user
        let universe = season.league
        let scheduleSeed = season.seed
        season = Season(league:universe,user:schoolID,seed:scheduleSeed,injuriesEnabled:season.injuriesAreEnabled)
        recruits = Self.makeClass(league:universe,year:year,seed:seed,user:schoolID)
        aiCommitments = nil
        coachingContract = offer.contract
        coachingStanding = .secure
        if coachingMoves == nil { coachingMoves = [] }
        coachingMoves?.append(CoachMove(year:year,fromSchool:previous,toSchool:schoolID,
            salaryThousands:offer.contract.salaryThousands))
        coachingOffers = nil
        // Pipelines belong to the former program, not the new employer.
        pipelines = nil
        assistants = nil
        return true
    }
    public var recruitingClassSize: Int { season.league.schools.count * 6 }
    /// Only includes actual box scores saved during played matches.
    /// The school filter counts only games played for that school, even after a transfer.
    public func careerRecords(schoolID:String? = nil, category:CareerStatCategory = .points) -> [CareerStatLine] {
        var totals:[String:CareerStatLine] = [:]
        func merge(_ rows:[RecordedSeasonLine],year:Int) {
            for row in rows where schoolID == nil || row.schoolID == schoolID {
                var total = totals[row.id] ?? CareerStatLine(id:row.id,name:row.name,schools:[],seasons:[],games:0,seconds:0,stats:PlayerBox())
                total.name = row.name
                total.schools.insert(row.schoolID)
                total.seasons.insert(year)
                total.games += row.games
                total.seconds += row.seconds
                total.stats.add(row.stats)
                totals[row.id] = total
            }
        }
        for entry in history { merge(entry.recordedStats ?? [],year:entry.year) }
        merge(season.recordedPlayerStats(),year:year)
        return totals.values.sorted { a,b in
            let av = category.value(a), bv = category.value(b)
            return av == bv ? a.id < b.id : av > bv
        }
    }
    public var recordedCareerSeasons: Int {
        history.filter { !($0.recordedStats ?? []).isEmpty }.count + (season.recordedBoxCount > 0 ? 1 : 0)
    }
    public var returningCount: Int { school.roster.filter { $0.year != .senior }.count }
    public var availableOffers: Int { max(0,13-returningCount-board.values.filter(\.offered).count-(market?.offers.count ?? 0)) }
    public var careerWins: Int { history.map(\.wins).reduce(0,+) + (season.records()[season.user]?.wins ?? 0) }
    public var careerLosses: Int { history.map(\.losses).reduce(0,+) + (season.records()[season.user]?.losses ?? 0) }
    public init(league: League, user: String, seed: UInt64 = 2027, injuriesEnabled:Bool = false) {
        self.seed = seed; season = Season(league:league,user:user,seed:seed,injuriesEnabled:injuriesEnabled)
        recruits = Self.makeClass(league:league,year:2026,seed:seed,user:season.user)
        coachingContract = .initial(school:school,year:year)
        coachingReputation = 40
        coachingStanding = .secure
    }
    private mutating func reviewCoachingSeason(nextSchool:School) -> CoachReview {
        let current = contract
        let wins = regularSeasonWins
        let bid = season.nationalSeeds.contains(season.user)
        let difference = wins-current.targetWins
        let met = difference >= 0 && (!current.expectsNationalBid || bid)
        let championBonus = season.champion == season.user ? 12 : 0
        let conferenceBonus = season.conferenceChampions.values.contains(season.user) ? 5 : 0
        let adjustment = min(10,max(-12,difference*2)) + (bid ? 3 : current.expectsNationalBid ? -5 : 0)
        let newReputation = min(100,max(0,reputation+adjustment+championBonus+conferenceBonus))
        let expired = year >= current.endYear
        // Dismissal is reserved for repeated, severe underperformance at expiry.
        let dismissed = expired && jobStanding == .hotSeat && wins <= max(3,current.targetWins-10)
            && newReputation <= 15 && !met
        let standing: CoachStanding = dismissed ? .dismissed : (met ? .secure : (difference <= -5 || jobStanding != .secure ? .hotSeat : .underReview))
        if dismissed {
            coachingContract = current
        } else if expired {
            let term = standing == .secure ? 3 : 1
            let next = CoachContract.initial(school:nextSchool,year:year+1)
            coachingContract = CoachContract(schoolID:next.schoolID,startYear:year+1,endYear:year+term,
                salaryThousands:next.salaryThousands,targetWins:next.targetWins,expectsNationalBid:next.expectsNationalBid)
        } else { coachingContract = current }
        coachingReputation = newReputation
        coachingStanding = standing
        return CoachReview(schoolID:current.schoolID,year:year,regularWins:wins,targetWins:current.targetWins,
            nationalBid:bid,expectsNationalBid:current.expectsNationalBid,reputation:newReputation,
            standing:standing,renewed:expired && !dismissed,salaryThousands:current.salaryThousands)
    }
    public func effort(_ id: String) -> RecruitingEffort { board[id] ?? RecruitingEffort() }
    public func interest(_ recruit: Recruit) -> Int {
        let regionBonus = recruit.region == school.conference ? 12 : 0
        let contactBonus = effort(recruit.id).contact/2
        let visitBonus = effort(recruit.id).visitBonus ?? 0
        let base = 15 + school.prestige*7 + regionBonus - recruit.stars*5
        return min(100,max(0,base + contactBonus + nilPledge(recruit.id)/2 + visitBonus + pipelineBonus(for:recruit.region) + recruitingStaffBonus + recruit.campusFitBonus(at:school)))
    }
    public func pipelineLevel(for region:String) -> Int { pipelines?[region] ?? 0 }
    public func pipelineBonus(for region:String) -> Int { pipelineLevel(for:region)*2 }
    public var lastRecruitingRank: Int? {
        lastSigningClasses?.firstIndex(where: { $0.id == season.user }).map { $0+1 }
    }
    /// A deterministic competing program grows its recruiting effort over the season.
    public func rivalInterest(_ recruit: Recruit) -> Int {
        let regionalFit = season.league.school(recruit.rival)?.conference == recruit.region ? 4 : 0
        let elapsed = min(26,max(0,season.round-1))
        return min(95,max(0,recruit.difficulty-12+elapsed/2+regionalFit))
    }
    /// Primary rival plus two additional programs. Stable across save/load.
    public func competitors(for recruit:Recruit) -> [RecruitingCompetitor] {
        let primary = rivalInterest(recruit)
        var result = [RecruitingCompetitor(id:recruit.rival,interest:primary)]
        let schools = season.league.schools
        guard !schools.isEmpty else { return result }
        let start = Int(recruit.stableHash % UInt64(schools.count))
        let elapsed = min(26,max(0,season.round-1))
        for offset in 0..<schools.count {
            let team = schools[(start+offset)%schools.count]
            guard team.id != season.user, team.id != recruit.rival else { continue }
            let local = team.conference == recruit.region ? 4 : 0
            let pressure = primary - 10 + team.prestige + local + elapsed/4
            result.append(RecruitingCompetitor(id:team.id,interest:min(95,max(0,pressure))))
            if result.count == 3 { break }
        }
        return result.sorted { a,b in
            a.interest == b.interest ? a.id < b.id : a.interest > b.interest
        }
    }
    public func signingTarget(_ recruit: Recruit) -> Int {
        max(recruit.difficulty,competitors(for:recruit).first?.interest ?? 0)
    }
    public func scoutingRange(for recruit:Recruit, rating:Int) -> ClosedRange<Int>? {
        let e = effort(recruit.id)
        guard e.scouted else { return nil }
        if e.fullyEvaluated == true { return rating...rating }
        let radius = scoutingStaffRadius
        return max(35,rating-radius)...min(99,rating+radius)
    }
    @discardableResult public mutating func evaluate(_ id:String) -> Bool {
        guard !needsCoachingJob else { return false }
        let e = effort(id)
        guard points >= 20, e.scouted, e.fullyEvaluated != true,
              recruits.contains(where: { $0.id == id }) else { return false }
        points -= 20
        board[id]?.fullyEvaluated = true
        return true
    }
    public var earlyCommitmentCount: Int {
        board.values.filter { $0.committedRound != nil }.count
    }
    private mutating func resolveEarlyCommitments(round:Int) {
        guard (8...26).contains(round) else { return }
        let returning = school.roster.filter { $0.year != .senior }
        var projected = returning + recruits.filter { effort($0.id).committedRound != nil }.map(\.player)
        for recruit in recruits {
            let e = effort(recruit.id)
            guard e.offered, e.scouted, e.committedRound == nil,
                  e.visitRound == nil || e.visitBonus != nil,
                  interest(recruit) >= max(85,min(100,signingTarget(recruit)+8)) else { continue }
            let missing = Position.allCases.filter { pos in
                pos != recruit.player.position && !projected.contains(where: { $0.position == pos })
            }.count
            guard projected.count+1+missing <= 13 else { continue }
            board[recruit.id]?.committedRound = round
            projected.append(recruit.player)
        }
    }
    /// Reserve real future roster slots before announcing rival commitments.
    /// Existing user recruiting investments are protected from surprise lockouts.
    private mutating func resolveAICommitments(round:Int) {
        guard (8...26).contains(round) else { return }
        var commitments = aiCommitments ?? [:]
        let schools = season.league.schools.filter { $0.id != season.user }
        let byID = Dictionary(uniqueKeysWithValues:schools.map { ($0.id,$0) })
        let recruitByID = Dictionary(uniqueKeysWithValues:recruits.map { ($0.id,$0) })
        var projected = Dictionary(uniqueKeysWithValues:schools.map { ($0.id,$0.roster.filter { $0.year != .senior }) })
        for (id,c) in commitments {
            if let recruit = recruitByID[id] { projected[c.schoolID,default:[]].append(recruit.player) }
        }
        var weekly = Set<String>()
        for recruit in recruits where recruit.stars >= 4 && board[recruit.id] == nil && nilPledge(recruit.id) == 0 && commitments[recruit.id] == nil {
            guard recruit.stableHash % 19 == UInt64(round-8) else { continue }
            let candidates = competitors(for:recruit)
            for candidate in candidates {
                guard let team = byID[candidate.id], !weekly.contains(team.id), let roster = projected[team.id] else { continue }
                let missing = Position.allCases.filter { pos in pos != recruit.player.position && !roster.contains { $0.position == pos } }.count
                guard roster.count+1+missing <= 12 else { continue }
                commitments[recruit.id] = AIRecruitCommitment(schoolID:team.id,round:round)
                projected[team.id,default:[]].append(recruit.player)
                weekly.insert(team.id)
                break
            }
        }
        if !commitments.isEmpty { aiCommitments = commitments }
    }
    public func aiCommitment(_ id:String) -> AIRecruitCommitment? { aiCommitments?[id] }
    public static let campusVisitCost = 30
    public static let campusVisitCapacity = 3
    public func nextVisitRound(for id:String) -> Int? {
        let effort = effort(id)
        guard season.phase == .regular, effort.scouted, effort.offered,
              effort.committedRound == nil, effort.visitRound == nil, effort.visitBonus == nil, points >= Self.campusVisitCost else { return nil }
        let occupied = board.values.compactMap(\.visitRound).reduce(into:[Int:Int]()) { $0[$1,default:0] += 1 }
        return season.games.first { game in
            game.phase == .regular && game.round >= season.round && game.home == season.user
                && game.winner == nil && occupied[game.round,default:0] < Self.campusVisitCapacity
        }?.round
    }
    @discardableResult public mutating func scheduleVisit(_ id:String) -> Bool {
        guard !needsCoachingJob else { return false }
        guard recruits.contains(where:{$0.id == id}), let round = nextVisitRound(for:id) else { return false }
        points -= Self.campusVisitCost
        board[id,default:RecruitingEffort()].visitRound = round
        return true
    }
    private mutating func resolveVisits(round:Int) {
        let ids = board.keys.filter { board[$0]?.visitRound == round && board[$0]?.visitBonus == nil }
        guard !ids.isEmpty, let game = season.games.first(where: {
            $0.round == round && $0.phase == .regular && $0.home == season.user && $0.winner != nil
        }) else { return }
        let won = game.winner == season.user
        let team = school
        for id in ids {
            guard let recruit = recruits.first(where:{$0.id == id}), board[id]?.offered == true else { continue }
            var fit = 0
            switch recruit.priority {
            case .playingTime: fit = team.roster.filter { $0.year != .senior && $0.position == recruit.player.position }.count <= 1 ? 8 : 0
            case .prestige: fit = team.prestige * 2
            case .local: fit = recruit.region == team.conference ? 10 : 0
            case .development: fit = min(10,max(0,recruit.player.potential-recruit.player.overall)/2)
            }
            board[id]?.visitBonus = (won ? 14 : 6) + fit
        }
    }
    // All amounts are thousands of fictional dollars.
    public var nilBudget: Int { 80 + school.prestige*40 }
    public var nilSpent: Int { market?.pledges.values.reduce(0,+) ?? 0 }
    public var nilRemaining: Int { nilBudget-nilSpent }
    public func nilPledge(_ id:String) -> Int { market?.pledges[id] ?? 0 }
    @discardableResult public mutating func setNIL(_ id:String, amount:Int) -> Bool {
        guard !needsCoachingJob else { return false }
        guard aiCommitment(id) == nil, (0...60).contains(amount), amount % 10 == 0, amount <= nilRemaining + nilPledge(id),
              school.roster.contains(where:{$0.id == id && $0.year != .senior}) || recruits.contains(where:{$0.id == id}) || market?.candidates.contains(where:{$0.id == id}) == true else { return false }
        if market == nil { market = RosterMarket() }
        if amount == 0 { market?.pledges.removeValue(forKey:id) } else { market?.pledges[id] = amount }
        return true
    }
    private func baseHappiness(_ p:Prospect, team:School, starterIDs:Set<String>? = nil, winRate:Double? = nil) -> Int {
        let starter = starterIDs?.contains(p.id) ?? team.starters.contains(where:{$0.id == p.id})
        let winRate = winRate ?? season.records()[team.id]?.pct ?? 0.5
        let depthPenalty = starter ? 0 : (p.overall >= 70 ? 26 : 16)
        let ambition = max(0,p.potential-p.overall)/2 + max(0,p.overall-72)/2
        return min(100,max(0,72 + Int(winRate*20) - depthPenalty - ambition - (5-team.prestige)*3))
    }
    public func happiness(_ p:Prospect) -> Int {
        min(100,baseHappiness(p,team:school)+nilPledge(p.id)/2+(market?.meetings.contains(p.id) == true ? 15 : 0))
    }
    public func atRisk(_ p:Prospect) -> Bool { p.year != .senior && happiness(p) < 55 }
    @discardableResult public mutating func meetPlayer(_ id:String) -> Bool {
        guard !needsCoachingJob else { return false }
        guard points >= 10, school.roster.contains(where:{$0.id == id && $0.year != .senior}), market?.meetings.contains(id) != true else { return false }
        if market == nil { market = RosterMarket() }; points -= 10; market?.meetings.insert(id); return true
    }
    @discardableResult public mutating func openPortal() -> Bool {
        guard !needsCoachingJob else { return false }
        guard season.phase == .complete, market?.opened != true else { return false }
        if market == nil { market = RosterMarket() }
        var candidates:[PortalPlayer] = []
        let user = season.user
        let records = season.records()
        for team in season.league.schools where team.id != user {
            let returning = team.roster.filter { $0.year != .senior }
            let starters = Set(team.starters.map(\.id))
            let winRate = records[team.id]?.pct ?? 0.5
            let scored: [(Prospect, Int)] = returning.map { p in (p, baseHappiness(p,team:team,starterIDs:starters,winRate:winRate)) }
            let eligible = scored.sorted { a,b in
                if a.1 == b.1 { return a.0.id < b.0.id }; return a.1 < b.1
            }
            if let (p,h) = eligible.first, h < 72 {
                candidates.append(PortalPlayer(player:p,source:team.id,targetInterest:min(90,45+team.prestige*4+max(0,p.overall-65)/2)))
            }
        }
        market?.candidates = candidates.sorted { $0.player.overall == $1.player.overall ? $0.id < $1.id : $0.player.overall > $1.player.overall }
        market?.opened = true; return true
    }
    public func portalInterest(_ p:PortalPlayer) -> Int {
        let need = school.roster.filter{$0.year != .senior && $0.position == p.player.position}.count
        return min(100,25+school.prestige*7+(need == 0 ? 20 : need == 1 ? 10 : 0)+nilPledge(p.id)/2)
    }
    @discardableResult public mutating func offerTransfer(_ id:String) -> Bool {
        guard !needsCoachingJob else { return false }
        guard market?.opened == true, availableOffers > 0, market?.candidates.contains(where:{$0.id == id}) == true, market?.offers.contains(id) != true else { return false }
        market?.offers.insert(id); return true
    }
    public mutating func withdrawTransfer(_ id:String) { guard !needsCoachingJob else { return }; market?.offers.remove(id) }
    @discardableResult public mutating func scout(_ id: String) -> Bool {
        guard !needsCoachingJob else { return false }
        guard aiCommitment(id) == nil, points >= 10, !effort(id).scouted, recruits.contains(where: {$0.id == id}) else { return false }
        points -= 10; board[id,default:RecruitingEffort()].scouted = true; return true
    }
    @discardableResult public mutating func contact(_ id: String) -> Bool {
        guard !needsCoachingJob else { return false }
        guard aiCommitment(id) == nil, points >= 20, recruits.contains(where: {$0.id == id}), effort(id).committedRound == nil, effort(id).contact < 200 else { return false }
        points -= 20; board[id,default:RecruitingEffort()].contact += 20; return true
    }
    @discardableResult public mutating func offer(_ id: String) -> Bool {
        guard !needsCoachingJob else { return false }
        guard aiCommitment(id) == nil, availableOffers > 0, !effort(id).offered, recruits.contains(where: {$0.id == id}) else { return false }
        board[id,default:RecruitingEffort()].offered = true; return true
    }
    public mutating func withdraw(_ id: String) {
        guard !needsCoachingJob else { return }
        if board[id] != nil && effort(id).committedRound == nil {
            board[id]?.offered = false
            if board[id]?.visitBonus == nil { board[id]?.visitRound = nil }
        }
    }
    @discardableResult public mutating func record(id:String,userPoints:Int,opponentPoints:Int,userBox:RecordedGameBox? = nil) -> Bool { guard !needsCoachingJob else { return false }; return season.record(id:id,userPoints:userPoints,opponentPoints:opponentPoints,userBox:userBox) }
    public mutating func advanceRound(depthCharts: [String:[String:String]] = [:]) {
        guard !needsCoachingJob, season.phase != .complete else { return }
        let completedRound = season.round
        if completedRound == 1 { coachingOffers = nil }
        season.simulateRound(depthCharts:depthCharts)
        resolveVisits(round:completedRound)
        resolveEarlyCommitments(round:completedRound)
        resolveAICommitments(round:completedRound)
        points = 100
    }
    public mutating func finishSeason(depthCharts: [String:[String:String]] = [:]) { guard !needsCoachingJob else { return }; while season.phase != .complete { advanceRound(depthCharts:depthCharts) } }
    @discardableResult public mutating func advanceYear() -> Bool {
        guard !needsCoachingJob else { return false }
        guard season.phase == .complete, let champion = season.champion else { return false }
        let old = school, user = season.user, records = season.records(), conferenceChamps = Set(season.conferenceChampions.values)
        let honors = season.seasonHonors()
        let recordedStats = season.recordedPlayerStats()
        inductGraduates(honors:honors)
        var rng = DynastyRNG(state:seed &+ UInt64(year)), rosters: [String:[Prospect]] = [:]
        let developmentBonus = developmentStaffBonus
        let redshirted = season.allRedshirts
        for team in season.league.schools { rosters[team.id] = team.roster.filter { $0.year != .senior }.map { p in
            let gain = rng.int(1...5) + (team.id == user ? developmentBonus : 0)
            let headroom = max(0,p.potential-p.overall), growth = min(gain,headroom)
            let nextClass = redshirted.contains(p.id) ? p.year : ClassYear.allCases[ClassYear.allCases.firstIndex(of:p.year)!+1]
            return Self.copy(p,year:nextClass,number:p.number,growth:growth)
        } }
        var signed:[String] = [], missed:[String] = [], walkOns:[String] = [], claimed = Set<String>()
        // Reserve positional coverage before allowing an extra scholarship.
        func canAdd(_ p:Prospect,_ roster:[Prospect],limit:Int) -> Bool {
            let missing = Position.allCases.filter { pos in pos != p.position && !roster.contains(where: {$0.position == pos}) }.count
            return roster.count+1+missing <= limit
        }
        func add(_ p:Prospect,_ team:String,year:ClassYear = .freshman) {
            let used = Set(rosters[team,default:[]].map(\.number)).union(retiredNumbers(schoolID:team))
            let number = (0...55).first { !used.contains($0) && $0%10 <= 5 }!
            rosters[team,default:[]].append(Self.copy(p,year:year,number:number,growth:0))
        }
        // Honor early commitments before allocating remaining scholarships to transfers.
        for recruit in recruits where effort(recruit.id).committedRound != nil && effort(recruit.id).offered {
            if canAdd(recruit.player,rosters[user]!,limit:13) {
                add(recruit.player,user); signed.append(recruit.player.name); claimed.insert(recruit.id)
            } else { missed.append(recruit.player.name) }
        }
        // Reserved rival recruits sign before the transfer market or open recruiting.
        for recruit in recruits {
            guard let commitment = aiCommitment(recruit.id),
                  let roster = rosters[commitment.schoolID],
                  canAdd(recruit.player,roster,limit:12) else { continue }
            add(recruit.player,commitment.schoolID); claimed.insert(recruit.id)
        }
        var report = OffseasonReport(); report.nilSpent = nilSpent
        if let m = market, m.opened {
            for p in old.roster where p.year != .senior {
                if atRisk(p), let grown = rosters[user]?.first(where:{$0.id == p.id}) {
                    let destinations = season.league.schools.filter { $0.id != user && canAdd(grown,rosters[$0.id]!,limit:12) }.sorted { a,b in
                        let ac = rosters[a.id]!.filter{$0.position == p.position}.count, bc = rosters[b.id]!.filter{$0.position == p.position}.count
                        if ac != bc { return ac < bc }; if a.prestige != b.prestige { return a.prestige > b.prestige }; return a.id < b.id
                    }
                    if let dest = destinations.first { rosters[user]?.removeAll{$0.id == p.id}; add(grown,dest.id,year:grown.year); report.departed.append("\(p.name) → \(dest.name)") }
                } else if m.meetings.contains(p.id) || nilPledge(p.id) > 0 { report.retained.append(p.name) }
            }
            for candidate in m.candidates where m.offers.contains(candidate.id) {
                if portalInterest(candidate) >= candidate.targetInterest, let grown = rosters[candidate.source]?.first(where:{$0.id == candidate.id}), canAdd(grown,rosters[user]!,limit:13) {
                    rosters[candidate.source]?.removeAll{$0.id == grown.id}; add(grown,user,year:grown.year); report.arrived.append(grown.name)
                } else { report.missed.append(candidate.player.name) }
            }
        }
        for r in recruits where aiCommitment(r.id) == nil && effort(r.id).offered && effort(r.id).committedRound == nil {
            if interest(r) >= signingTarget(r) && canAdd(r.player,rosters[user]!,limit:13) {
                add(r.player,user); signed.append(r.player.name); claimed.insert(r.id)
            } else { missed.append(r.player.name) }
        }
        // AI programs compete for the remaining class; prioritize their region and roster holes.
        // Scan each eligible program once rather than sorting every program
        // for every recruit. The scoring and ID tie-break remain unchanged.
        let opponents = season.league.schools.filter { $0.id != user }
        for r in recruits where !claimed.contains(r.id) {
            var best: School? = nil
            var bestValue = Int.min
            for team in opponents {
                guard let roster = rosters[team.id], roster.count < 12, canAdd(r.player,roster,limit:12) else { continue }
                let count = roster.filter { $0.position == r.player.position }.count
                let value = (count == 0 ? 80 : -count*10) + team.prestige*5
                    + (team.conference == r.region ? 15 : 0) + (team.id == r.rival ? 20 : 0) - roster.count*4
                if value > bestValue || (value == bestValue && team.id < (best?.id ?? "")) {
                    best = team; bestValue = value
                }
            }
            if let best { add(r.player,best.id) }
        }
        // Rank actual incoming high-school signings; transfers and walk-ons
        // are deliberately excluded. Snapshot before resetting the class.
        let recruitByID = Dictionary(uniqueKeysWithValues:recruits.map { ($0.id,$0) })
        var classes:[SigningClass] = []
        var newPipelines = (pipelines ?? [:]).mapValues { max(0,$0-1) }.filter { $0.value > 0 }
        for team in season.league.schools {
            let incoming = (rosters[team.id] ?? []).compactMap { recruitByID[$0.id] }
            let totalStars = incoming.reduce(0) { $0+$1.stars }
            let score = incoming.reduce(0) { $0 + $1.stars*$1.stars*10 + $1.player.overall }
            classes.append(SigningClass(id:team.id,signings:incoming.count,
                fiveStars:incoming.filter { $0.stars == 5 }.count,
                fourStars:incoming.filter { $0.stars == 4 }.count,
                threeStars:incoming.filter { $0.stars == 3 }.count,
                totalStars:totalStars,score:score))
            if team.id == user {
                for recruit in incoming {
                    newPipelines[recruit.region] = min(5,newPipelines[recruit.region,default:0]+2)
                }
            }
        }
        classes.sort { a,b in
            if a.score != b.score { return a.score > b.score }
            if a.fiveStars != b.fiveStars { return a.fiveStars > b.fiveStars }
            if a.totalStars != b.totalStars { return a.totalStars > b.totalStars }
            return a.id < b.id
        }
        lastSigningClasses = classes
        pipelines = newPipelines
        for t in season.league.schools {
            while rosters[t.id]!.count < 12 || Position.allCases.contains(where: { pos in !rosters[t.id]!.contains(where: {$0.position == pos}) }) {
                let pos = Position.allCases.min { a,b in rosters[t.id]!.filter{$0.position == a}.count < rosters[t.id]!.filter{$0.position == b}.count }!
                let i = rosters[t.id]!.count, base = rng.int(45...60)
                let p = Prospect(id:"W-\(year)-\(t.id)-\(i)",name:"Walk-on \(t.id) \(i+1)",number:0,position:pos,year:.freshman,height:[73,76,79,81,84][Position.allCases.firstIndex(of:pos)!],shooting:base,speed:base,defense:base,potential:base+15)
                add(p,t.id); if t.id == user { walkOns.append(p.name) }
            }
        }
        let newLeague = League(schools:season.league.schools.map { t in
            let r = records[t.id]!, change = champion == t.id || conferenceChamps.contains(t.id) || r.pct >= 0.75 ? 1 : r.pct < 0.35 ? -1 : 0
            return School(id:t.id,name:t.name,mascot:t.mascot,abbreviation:t.abbreviation,conference:t.conference,primary:t.primary,secondary:t.secondary,prestige:min(5,max(1,t.prestige+change)),roster:rosters[t.id]!)
        })
        if !redshirted.isEmpty || usedRedshirts != nil {
            let currentIDs = Set(newLeague.schools.flatMap(\.roster).map(\.id))
            usedRedshirts = (usedRedshirts ?? []).union(redshirted).intersection(currentIDs)
        }
        let r = records[user]!
        let review = reviewCoachingSeason(nextSchool:newLeague.school(user)!)
        coachingOffers = makeCoachingOffers(in:newLeague,records:records,nextYear:year+1)
        if needsCoachingJob { assistants = nil }
        else if var staff = assistants {
            for i in staff.indices {
                staff[i].skill = min(95,staff[i].skill+(review.metExpectations ? 2 : 1))
            }
            assistants = staff
        }
        history.append(DynastyYear(year:year,wins:r.wins,losses:r.losses,champion:champion,conferenceChampion:conferenceChamps.contains(user),prestige:newLeague.school(user)!.prestige,graduates:old.roster.filter{$0.year == .senior}.map(\.name),signed:signed,missed:missed,walkOns:walkOns,marketReport:market == nil ? nil : report,recruitingRank:lastRecruitingRank,coachReview:review,redshirtedPlayers:redshirted.isEmpty ? nil : old.roster.filter { redshirted.contains($0.id) }.map(\.name),medicalRedshirtedPlayers:season.medicalRedshirts.isEmpty ? nil : old.roster.filter { season.medicalRedshirts.contains($0.id) }.map(\.name),honors:honors,recordedStats:recordedStats.isEmpty ? nil : recordedStats,conferenceTitleSchools:conferenceChamps.sorted(),schoolArchives:season.schoolSeasonArchives()))
        year += 1; season = Season(league:newLeague,user:user,seed:seed &+ UInt64(year),injuriesEnabled:season.injuriesAreEnabled); season.configureMedicalStaff(tier:medicalTier); recruits = Self.makeClass(league:newLeague,year:year,seed:seed,user:user); board = [:]; aiCommitments = nil; points = 100; market = nil; return true
    }
    private static func copy(_ p:Prospect,year:ClassYear,number:Int,growth:Int) -> Prospect {
        Prospect(id:p.id,name:p.name,number:number,position:p.position,year:year,height:p.height,shooting:min(99,p.shooting+growth),speed:min(99,p.speed+growth),defense:min(99,p.defense+growth),potential:p.potential)
    }
    private static func makeClass(league:League,year:Int,seed:UInt64,user:String) -> [Recruit] {
        var rng = DynastyRNG(state:seed &+ UInt64(year) &* 97), result:[Recruit] = []
        let expanded = league.schools.count == 364
        let sourceLeague = expanded ? League.generateExpanded(seed:seed &+ UInt64(year)) : League.generate(seed:seed &+ UInt64(year))
        let source = sourceLeague.schools.flatMap(\.roster)
        let opponents = league.schools.filter { $0.id != user }
        let regions = league.conferences
        for i in 0..<(league.schools.count * 6) {
            // Six prospects per source school, rotating the sampled roster slots
            // to include every position. Keep the legacy sampling exactly intact.
            let sourceIndex = expanded ? (i/6)*12 + (i%6 + (i/6)%12)%12 : i
            let p = source[sourceIndex], stars = rng.int(1...100), tier = stars <= 5 ? 5 : stars <= 20 ? 4 : stars <= 55 ? 3 : stars <= 85 ? 2 : 1
            let base = 45+tier*7+rng.int(-4...4), rival = opponents[rng.int(0...(opponents.count-1))]
            let player = Prospect(id:"R-\(year)-\(i)",name:p.name,number:0,position:p.position,year:.freshman,height:p.height,shooting:min(99,base+rng.int(-6...6)),speed:min(99,base+rng.int(-6...6)),defense:min(99,base+rng.int(-6...6)),potential:min(99,base+rng.int(8...20)))
            result.append(Recruit(player:player,stars:tier,region:regions[rng.int(0...(regions.count-1))],rival:rival.id,difficulty: min(95,25+tier*8+rival.prestige*4+rng.int(-5...5))))
        }
        return result.sorted {
            if $0.stars != $1.stars { return $0.stars > $1.stars }
            if $0.player.overall != $1.player.overall { return $0.player.overall > $1.player.overall }
            return expanded ? $0.id < $1.id : false
        }
    }
}
private struct DynastyRNG {
    var state:UInt64
    mutating func int(_ range:ClosedRange<Int>) -> Int { state &+= 0x9E3779B97F4A7C15; var z = state; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return range.lowerBound + Int((z ^ (z >> 31)) % UInt64(range.count)) }
}

extension Dynasty {
    public static func loadSave(_ data: Data) throws -> Dynasty {
        let value = try JSONDecoder().decode(Self.self,from:data)
        try value.season.validateSave()
        let schoolIDs = Set(value.season.league.schools.map(\.id))
        let regions = Set(value.season.league.conferences)
        let rosterIDs = Set(value.season.league.schools.flatMap(\.roster).map(\.id))
        let legends = value.hallOfFame ?? []
        guard Set(legends.map(\.id)).count == legends.count,
              legends.allSatisfy({ entry in
                  !entry.id.isEmpty && !entry.name.isEmpty && schoolIDs.contains(entry.schoolID)
                    && !rosterIDs.contains(entry.id) && (0...99).contains(entry.number)
                    && entry.inductionYear >= 2026 && entry.inductionYear < value.year
                    && (0...5).contains(entry.nationalAwards) && (0...5).contains(entry.allAmericanSeasons)
                    && entry.recordedPoints >= 0 && (entry.nationalAwards >= 1 || entry.allAmericanSeasons >= 2 || entry.recordedPoints >= 2000)
              }) else { throw SaveValidationError.invalid }
        for (schoolID,numbers) in value.retiredJerseys ?? [:] {
            guard let team = value.season.league.school(schoolID), numbers.count <= 8,
                  Set(numbers).count == numbers.count,
                  numbers.allSatisfy({ number in
                      (0...99).contains(number) && !team.roster.contains { $0.number == number }
                      && legends.contains { $0.schoolID == schoolID && $0.number == number }
                  }) else { throw SaveValidationError.invalid }
        }
        guard value.history.allSatisfy({ entry in
            guard let ids = entry.conferenceTitleSchools else { return true }
            return ids.count == value.season.league.conferences.count && Set(ids).count == ids.count
                && Set(ids).isSubset(of:schoolIDs)
        }) else { throw SaveValidationError.invalid }
        guard (value.usedRedshirts ?? []).isSubset(of:rosterIDs),
              value.season.allRedshirts.isDisjoint(with:value.usedRedshirts ?? []), (2026...1_000_000).contains(value.year), (0...100).contains(value.points),
              value.recruits.count == value.recruitingClassSize, Set(value.recruits.map(\.id)).count == value.recruitingClassSize,
              value.recruits.allSatisfy({ (1...5).contains($0.stars) && (0...100).contains($0.difficulty) && schoolIDs.contains($0.rival) && regions.contains($0.region) }),
              (value.aiCommitments ?? [:]).allSatisfy({ id, commitment in
                  value.recruits.contains { $0.id == id && $0.stars >= 4 } &&
                  schoolIDs.contains(commitment.schoolID) && commitment.schoolID != value.season.user &&
                  (8...26).contains(commitment.round) && commitment.round < value.season.round &&
                  value.board[id] == nil && value.nilPledge(id) == 0
              }),
              value.board.values.allSatisfy({ effort in
                  (0...200).contains(effort.contact)
                    && (effort.visitRound.map { (1...26).contains($0) } ?? true)
                    && (effort.visitBonus.map { (6...24).contains($0) && effort.visitRound != nil && effort.scouted } ?? true)
                    && (effort.committedRound.map { (8...26).contains($0) && $0 < value.season.round && effort.offered && effort.scouted } ?? true)
                    && (effort.fullyEvaluated != true || effort.scouted)
              }),
              value.market?.pledges.values.allSatisfy({ (0...60).contains($0) && $0 % 10 == 0 }) ?? true,
              value.pipelines?.allSatisfy({ regions.contains($0.key) && (1...5).contains($0.value) }) ?? true,
              value.lastSigningClasses.map({ classes in
                  classes.count == schoolIDs.count && Set(classes.map(\.id)) == schoolIDs
                  && classes.allSatisfy { row in
                      (0...13).contains(row.signings) && (0...row.signings).contains(row.fiveStars)
                      && (0...row.signings-row.fiveStars).contains(row.fourStars)
                      && (0...row.signings-row.fiveStars-row.fourStars).contains(row.threeStars)
                      && (row.signings...row.signings*5).contains(row.totalStars)
                      && row.score >= 0
                  }
              }) ?? true,
              value.coachingReputation.map({ (0...100).contains($0) }) ?? true,
              value.coachingContract.map({ contract in
                  contract.schoolID == value.season.user && (2026...value.year).contains(contract.startYear)
                  && (value.needsCoachingJob ? contract.endYear == value.year-1 : contract.endYear >= value.year)
                  && (0...2).contains(contract.endYear-contract.startYear)
                  && (100...3000).contains(contract.salaryThousands) && (0...26).contains(contract.targetWins)
              }) ?? true,
              value.coachingOffers.map({ offers in
                  offers.count <= 8 && Set(offers.map(\.id)).count == offers.count
                  && offers.allSatisfy { offer in
                      schoolIDs.contains(offer.id) && offer.id != value.season.user
                      && offer.contract.startYear == value.year && offer.contract.endYear == value.year+2
                      && (1...5).contains(offer.prestige) && (100...3000).contains(offer.contract.salaryThousands)
                      && (0...26).contains(offer.contract.targetWins)
                      && (0...37).contains(offer.previousWins) && (0...37).contains(offer.previousLosses)
                  }
              }) ?? true,
              value.coachingMoves.map({ moves in
                  Set(moves.map(\.year)).count == moves.count && moves.allSatisfy { move in
                      (2026...value.year).contains(move.year) && schoolIDs.contains(move.fromSchool)
                      && schoolIDs.contains(move.toSchool) && move.fromSchool != move.toSchool
                      && (100...3000).contains(move.salaryThousands)
                  }
              }) ?? true,
              (!value.needsCoachingJob || (value.season.round == 1 && value.season.phase == .regular && !value.availableCoachingOffers.isEmpty && value.history.last?.coachReview?.standing == .dismissed)),
              (value.season.medicalStaffTier ?? 0) == value.medicalTier,
              value.assistants.map({ staff in
                  staff.count <= AssistantRole.allCases.count && Set(staff.map(\.role)).count == staff.count
                  && Set(staff.map(\.id)).count == staff.count
                  && staff.allSatisfy { coach in
                      (35...95).contains(coach.skill) && [60,100,140].contains(coach.salaryThousands)
                      && (2026...value.year).contains(coach.hiredYear) && !coach.name.isEmpty && coach.name.count <= 60
                  } && value.assistantSpending <= Self.assistantBudget
                  && (!value.needsCoachingJob || staff.isEmpty)
              }) ?? true,
              value.history.allSatisfy({ entry in
                  guard let rows = entry.recordedStats else { return true }
                  return rows.count <= value.season.league.schools.count*13
                    && Set(rows.map(\.id)).count == rows.count
                    && rows.allSatisfy { row in
                        let numbers = [row.stats.points,row.stats.rebounds,row.stats.assists,row.stats.steals,
                            row.stats.turnovers,row.stats.fouls,row.stats.attempts,row.stats.makes,
                            row.stats.freeThrowsAttempted,row.stats.freeThrowsMade]
                        return !row.id.isEmpty && schoolIDs.contains(row.schoolID) && (1...37).contains(row.games)
                            && (0...3196800).contains(row.seconds) && numbers.allSatisfy { (0...369963).contains($0) }
                            && row.stats.makes <= row.stats.attempts && row.stats.freeThrowsMade <= row.stats.freeThrowsAttempted
                            && row.stats.points >= row.stats.makes*2+row.stats.freeThrowsMade
                            && row.stats.points <= row.stats.makes*3+row.stats.freeThrowsMade
                    }
              }),
              value.history.allSatisfy({ entry in
                  guard let honors = entry.honors else { return true }
                  let lines = honors.awards.map(\.player) + honors.scoringLeaders
                  return honors.champion == entry.champion && schoolIDs.contains(honors.champion)
                    && schoolIDs.contains(honors.runnerUp) && honors.runnerUp != honors.champion
                    && honors.awards.count <= value.season.league.conferences.count+7
                    && Set(honors.awards.map(\.id)).count == honors.awards.count
                    && honors.scoringLeaders.count <= 25
                    && lines.allSatisfy { schoolIDs.contains($0.schoolID) && (13...37).contains($0.games) && $0.points >= 0 && $0.points <= 369963 }
              }),
              value.nilSpent <= value.nilBudget else { throw SaveValidationError.invalid }
        return value
    }
}


public struct ProspectRanking: Identifiable, Equatable {
    public let recruit:Recruit
    public let nationalRank:Int, positionRank:Int, regionalRank:Int
    public var id:String { recruit.id }
}
extension Dynasty {
    /// Public scouting-board rankings. Exact ratings still require scouting.
    public func prospectRankings() -> [ProspectRanking] {
        var positions:[Position:Int] = [:], regions:[String:Int] = [:]
        let ranked = recruits.sorted {
            if $0.stars != $1.stars { return $0.stars > $1.stars }
            if $0.player.overall != $1.player.overall { return $0.player.overall > $1.player.overall }
            return $0.id < $1.id
        }
        return ranked.enumerated().map { entry in
            let r = entry.element
            positions[r.player.position,default:0] += 1
            regions[r.region,default:0] += 1
            return ProspectRanking(recruit:r,nationalRank:entry.offset+1,positionRank:positions[r.player.position]!,regionalRank:regions[r.region]!)
        }
    }
    public func recruitingWire() -> [LeagueNewsStory] {
        var stories:[LeagueNewsStory] = []
        let rankings = prospectRankings()
        for entry in rankings {
            let r = entry.recruit
            if let commitment = aiCommitment(r.id) {
                let destination = season.league.school(commitment.schoolID)?.name ?? commitment.schoolID
                stories.append(LeagueNewsStory(id:"ai-commit-"+r.id,round:commitment.round,category:"Recruiting battle",
                    headline:"\(destination) lands \(r.player.name)",
                    detail:"National No. \(entry.nationalRank) • \(r.stars)-star \(r.player.position.rawValue)"))
            } else if let week = board[r.id]?.committedRound {
                stories.append(LeagueNewsStory(id:"commit-"+r.id,round:week,category:"Commitment",
                    headline:"\(school.name) lands \(r.player.name)",
                    detail:"National No. \(entry.nationalRank) • \(r.stars)-star \(r.player.position.rawValue) • \(r.region)"))
            }
        }
        if let classes = lastSigningClasses, let winner = classes.first {
            let name = season.league.school(winner.id)?.name ?? winner.id
            stories.append(LeagueNewsStory(id:"class-winner-\(year-1)",round:0,category:"Signing day",
                headline:"\(name) signs the nation's top recruiting class",
                detail:"Previous offseason • \(winner.signings) recruits • \(winner.fiveStars) five-stars"))
            if let rank = lastRecruitingRank, let row = classes.first(where:{$0.id == season.user}) {
                stories.append(LeagueNewsStory(id:"class-user-\(year-1)",round:0,category:"Signing day",
                    headline:"\(school.name) finishes No. \(rank) in signing-class rankings",
                    detail:"Previous offseason • \(row.signings) recruits • \(row.fiveStars) five-stars"))
            }
        }
        return stories.sorted { $0.round == $1.round ? $0.id < $1.id : $0.round > $1.round }
    }
}
