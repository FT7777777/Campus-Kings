import Foundation

public enum TrainingSkill: String, CaseIterable, Codable { case shooting = "Shooting", speed = "Speed", defense = "Defense" }
public enum CareerRole: String, Equatable {
    case reserve = "Reserve", rotation = "Rotation player", starter = "Starter", featured = "Featured starter"
    public var simulatedMinutes: Int {
        switch self { case .reserve: return 12; case .rotation: return 22; case .starter: return 30; case .featured: return 36 }
    }
}
public struct CareerOffer: Identifiable, Equatable {
    public let id: String, prestige: Int, projectedStarter: Bool
}
public struct CareerResult: Codable, Equatable, Identifiable {
    public let id: String, year: Int, opponent: String, teamPoints: Int, opponentPoints: Int, simulated: Bool, stats: PlayerBox
}
public struct CareerSeasonSummary: Equatable, Identifiable {
    public let year: Int, games: Int, wins: Int, played: Int, stats: PlayerBox
    public var id: Int { year }
    public var pointsPerGame: Double { games == 0 ? 0 : Double(stats.points)/Double(games) }
    public var reboundsPerGame: Double { games == 0 ? 0 : Double(stats.rebounds)/Double(games) }
    public var assistsPerGame: Double { games == 0 ? 0 : Double(stats.assists)/Double(games) }
}
public enum CareerDraftProjection: String, Equatable {
    case unscouted = "Not yet evaluated"
    case undrafted = "Undrafted prospect"
    case secondRound = "Second-round prospect"
    case firstRound = "First-round prospect"
    case lottery = "Lottery prospect"
}
public struct CareerScoutingReport: Equatable {
    public let projection: CareerDraftProjection, grade: Int, strengths: [String], developmentNeeds: [String]
}
public struct CareerObjective: Equatable, Identifiable {
    public let id: String, title: String, progress: Int, target: Int
    public var completed: Bool { progress >= target }
}
public struct PlayerCareer: Codable, Equatable {
    public let name: String, position: Position, height: Int, seed: UInt64
    public private(set) var shooting: Int, speed: Int, defense: Int
    public private(set) var year = 0, workouts = 3, experience = 0
    // Optional for compatibility with existing career saves.
    public private(set) var spentExperience: Int? = nil
    public var availableExperience: Int { max(0,experience - (spentExperience ?? 0)) }
    public func rating(_ skill:TrainingSkill) -> Int {
        switch skill { case .shooting: return shooting; case .speed: return speed; case .defense: return defense }
    }
    public func upgradeCost(_ skill:TrainingSkill) -> Int {
        50 + max(0,rating(skill)-60)*3
    }
    @discardableResult public mutating func spendExperience(on skill:TrainingSkill) -> Bool {
        let cost = upgradeCost(skill)
        guard !graduated, year > 0, rating(skill) < 99, availableExperience >= cost else { return false }
        switch skill { case .shooting: shooting += 1; case .speed: speed += 1; case .defense: defense += 1 }
        spentExperience = (spentExperience ?? 0) + cost
        refreshAthlete()
        return true
    }
    /// Trust reflects positional competition and recent in-season production.
    /// Recomputed from saved results so older careers do not need migration.
    public var coachTrust: Int {
        guard let school else { return 0 }
        let rival = school.roster.filter { $0.position == position && $0.id != "CAREER-USER" }.map(\.overall).max() ?? overall
        let baseline = min(65,max(25,45+(overall-rival)*2))
        let form = results.filter { $0.year == year }.suffix(6).reduce(0) { sum,r in
            let s = r.stats
            let impact = s.points + 2*s.assists + s.rebounds + 2*s.steals - 2*s.turnovers
            return sum + min(9,max(-5,(impact-8)/2)) + (r.teamPoints > r.opponentPoints ? 1 : 0)
        }
        return min(100,max(0,baseline+form))
    }
    public var role: CareerRole {
        switch coachTrust { case 0..<35: return .reserve; case 35..<60: return .rotation; case 60..<85: return .starter; default: return .featured }
    }
    private mutating func refreshAthlete() {
        if let school = season?.league.school(schoolID ?? "") {
            let updated = careerSchool(school)
            season?.updateSchool(with:updated)
        }
    }
    public private(set) var season: Season? = nil, results: [CareerResult] = [], graduated = false
    public private(set) var schoolID: String? = nil
    public var overall: Int { (shooting+speed+defense)/3 }
    public var stars: Int { min(5,max(1,(overall-40)/8)) }
    public var total: PlayerBox { results.reduce(into:PlayerBox()) { $0.add($1.stats) } }
    public var seasonTotal: PlayerBox { results.filter { $0.year == year }.reduce(into:PlayerBox()) { $0.add($1.stats) } }
    /// Derived from the existing results ledger; no new save fields required.
    public var seasonHistory: [CareerSeasonSummary] {
        guard year > 0 else { return [] }
        return (1...year).map { y in
            let games = results.filter { $0.year == y }
            return CareerSeasonSummary(year:y,games:games.count,wins:games.filter { $0.teamPoints > $0.opponentPoints }.count,
                                       played:games.filter { !$0.simulated }.count,stats:games.reduce(into:PlayerBox()) { $0.add($1.stats) })
        }
    }
    /// Fictional professional scouting estimate, not an actual draft event.
    /// Current-season production and ratings drive the grade; require ten
    /// appearances before offering a projection.
    public var scoutingReport: CareerScoutingReport {
        let attributes = TrainingSkill.allCases
        let strengths = attributes.filter { rating($0) >= 80 }.map(\.rawValue)
        let needs = attributes.filter { rating($0) < 75 }.map(\.rawValue)
        guard let line = seasonHistory.last, line.games >= 10 else {
            return CareerScoutingReport(projection:.unscouted,grade:0,strengths:strengths,developmentNeeds:needs)
        }
        let n = Double(line.games)
        let production: Double
        switch position {
        case .pg: production = 1.3*line.assistsPerGame + 0.30*line.pointsPerGame + Double(line.stats.steals)/n
        case .sg: production = 0.65*line.pointsPerGame + 0.5*line.assistsPerGame
        case .sf: production = 0.4*line.pointsPerGame + 0.6*line.reboundsPerGame + 1.5*Double(line.stats.steals)/n
        case .pf,.c: production = 1.1*line.reboundsPerGame + 0.35*line.pointsPerGame
        }
        let efficiency = line.stats.attempts == 0 ? 0 : Double(line.stats.makes)/Double(line.stats.attempts)
        let grade = min(100,max(0,overall - 12 + Int(min(18,production)) + Int(efficiency*8) + coachTrust/15 - min(5,line.stats.turnovers/line.games)))
        let projection: CareerDraftProjection
        switch grade {
        case 90...100: projection = .lottery
        case 82..<90: projection = .firstRound
        case 73..<82: projection = .secondRound
        default: projection = .undrafted
        }
        return CareerScoutingReport(projection:projection,grade:grade,strengths:strengths,developmentNeeds:needs)
    }
    public var objectives: [CareerObjective] {
        guard let current = seasonHistory.last else { return [] }
        let primary: CareerObjective
        switch position {
        case .pg: primary = CareerObjective(id:"position",title:"Distribute the ball",progress:current.stats.assists,target:100)
        case .sg: primary = CareerObjective(id:"position",title:"Scoring threat",progress:current.stats.points,target:300)
        case .sf: primary = CareerObjective(id:"position",title:"Two-way contributor",progress:current.stats.steals,target:30)
        case .pf,.c: primary = CareerObjective(id:"position",title:"Own the glass",progress:current.stats.rebounds,target:150)
        }
        return [
            CareerObjective(id:"games",title:"Appear in 26 games",progress:current.games,target:26),
            CareerObjective(id:"wins",title:"Win 18 games",progress:current.wins,target:18),
            primary,
            CareerObjective(id:"trust",title:"Earn featured starter trust",progress:coachTrust,target:85)
        ]
    }
    public var achievements: [String] {
        var items = [String]()
        if !results.isEmpty { items.append("College debut") }
        if total.points >= 100 { items.append("100 career points") }
        if total.points >= 1000 { items.append("1,000 career points") }
        if results.contains(where: {$0.stats.points >= 20}) { items.append("20-point game") }
        if results.contains(where: { $0.stats.assists >= 10 }) { items.append("Double-digit assists") }
        if results.contains(where: { $0.stats.rebounds >= 10 }) { items.append("Double-digit rebounds") }
        if results.contains(where: { r in [r.stats.points,r.stats.rebounds,r.stats.assists,r.stats.steals].filter { $0 >= 10 }.count >= 2 }) { items.append("Double-double") }
        if results.contains(where: { r in [r.stats.points,r.stats.rebounds,r.stats.assists,r.stats.steals].filter { $0 >= 10 }.count >= 3 }) { items.append("Triple-double") }
        if total.assists >= 250 { items.append("250 career assists") }
        if total.rebounds >= 500 { items.append("500 career rebounds") }
        if graduated { items.append("College graduate") }
        return items
    }
    public init(name:String, position:Position, height:Int, focus:TrainingSkill, seed:UInt64 = 2027) {
        let trimmed = name.trimmingCharacters(in:.whitespacesAndNewlines)
        self.name = trimmed.isEmpty ? "Alex Morgan" : String(trimmed.prefix(40)); self.position = position; self.height = min(88,max(65,height)); self.seed = seed
        let i = Position.allCases.firstIndex(of:position)!
        shooting = [66,71,65,60,55][i] + (focus == .shooting ? 6 : 0)
        speed = [73,70,65,60,54][i] + (focus == .speed ? 6 : 0)
        defense = [59,61,67,71,74][i] + (focus == .defense ? 6 : 0)
    }
    public func offers(in league:League) -> [CareerOffer] {
        guard schoolID == nil else { return [] }
        if league.schools.count == 364 {
            // Calculate positional fit once per school, and provide options
            // from different prestige levels and conferences.
            var ranked: [(school: School, rating: Int)] = []
            ranked.reserveCapacity(league.schools.count)
            for school in league.schools {
                let lineup = school.starters
                let rating: Int = lineup.first(where: { $0.position == position })!.overall
                ranked.append((school:school, rating:rating))
            }
            ranked.sort { a, b in
                if a.rating == b.rating { return a.school.id < b.school.id }
                return a.rating < b.rating
            }
            let eligible = ranked.filter { $0.school.prestige <= max(2,stars) || $0.rating <= overall + 3 }
            let pool = eligible.isEmpty ? ranked : eligible
            var picked = Set<String>(), result:[CareerOffer] = []
            func append(_ school:School,_ rating:Int) {
                guard picked.insert(school.id).inserted else { return }
                result.append(CareerOffer(id:school.id,prestige:school.prestige,projectedStarter:overall >= rating))
            }
            // First preserve eight strong lineup fits, then diversify the list.
            for entry in pool.prefix(8) { append(entry.school,entry.rating) }
            var conferences = Set<String>()
            for prestige in (1...5).reversed() {
                if let entry = pool.first(where: { $0.school.prestige == prestige && !picked.contains($0.school.id) }) {
                    append(entry.school,entry.rating)
                }
            }
            for entry in pool where result.count < 24 {
                guard !picked.contains(entry.school.id), conferences.insert(entry.school.conference).inserted else { continue }
                append(entry.school,entry.rating)
            }
            for entry in pool where result.count < 24 { append(entry.school,entry.rating) }
            return result
        }
        let ranked = league.schools.sorted { a,b in
            let av = a.starters.first{$0.position == position}!.overall, bv = b.starters.first{$0.position == position}!.overall
            return av == bv ? a.id < b.id : av < bv
        }
        let eligible = ranked.filter { $0.prestige <= max(2,stars) || $0.starters.first{$0.position == position}!.overall <= overall + 3 }
        return Array((eligible.isEmpty ? ranked : eligible).prefix(12)).map { s in CareerOffer(id:s.id,prestige:s.prestige,projectedStarter:overall >= s.starters.first{$0.position == position}!.overall) }
    }
    @discardableResult public mutating func train(_ skill:TrainingSkill) -> Bool {
        guard !graduated, workouts > 0 else { return false }
        switch skill { case .shooting: guard shooting < 99 else { return false }; shooting += 1
        case .speed: guard speed < 99 else { return false }; speed += 1
        case .defense: guard defense < 99 else { return false }; defense += 1 }
        workouts -= 1
        refreshAthlete()
        return true
    }
    @discardableResult public mutating func commit(to id:String, in league:League) -> Bool {
        guard offers(in:league).contains(where:{$0.id == id}) else { return false }
        schoolID = id; year = 1; workouts = 1; startSeason(league); return true
    }
    public var school: School? { season?.league.school(schoolID ?? "") }
    public var athlete: Prospect? { school?.roster.first { $0.id == "CAREER-USER" } }
    public var settings: ExhibitionSettings {
        var s = ExhibitionSettings(); if let id = schoolID { s.homeID = id; s.depthCharts[id] = [position.rawValue:"CAREER-USER"] }; return s
    }
    private func careerSchool(_ school:School) -> School {
        var roster = school.roster
        let existing = roster.firstIndex{$0.id == "CAREER-USER"}
        let replacement = existing ?? roster.indices.filter {roster[$0].position == position}.min {roster[$0].overall < roster[$1].overall}!
        let number = roster[replacement].number
        roster[replacement] = Prospect(id:"CAREER-USER",name:name,number:number,position:position,year:ClassYear.allCases[max(0,min(3,year-1))],height:height,shooting:shooting,speed:speed,defense:defense,potential:99)
        return School(id:school.id,name:school.name,mascot:school.mascot,abbreviation:school.abbreviation,conference:school.conference,primary:school.primary,secondary:school.secondary,prestige:school.prestige,roster:roster)
    }
    private mutating func startSeason(_ league:League) {
        let id = schoolID!, updated = League(schools:league.schools.map { $0.id == id ? careerSchool($0) : $0 })
        season = Season(league:updated,user:id,seed:seed &+ UInt64(year)); workouts = 1
    }
    /// Validate before modifying either the schedule or XP ledger.
    private static func validStats(_ stats:PlayerBox,teamPoints:Int) -> Bool {
        guard (0...9999).contains(teamPoints),
              [stats.points,stats.rebounds,stats.assists,stats.steals,stats.turnovers,stats.fouls,stats.attempts,stats.makes,stats.freeThrowsAttempted,stats.freeThrowsMade].allSatisfy({ (0...9999).contains($0) }),
              stats.points <= teamPoints, stats.makes <= stats.attempts,
              stats.freeThrowsMade <= stats.freeThrowsAttempted else { return false }
        return true
    }
    @discardableResult public mutating func record(id:String,teamPoints:Int,opponentPoints:Int,stats:PlayerBox) -> Bool {
        guard !graduated, let g = season?.next, g.id == id,
              Self.validStats(stats,teamPoints:teamPoints),
              (0...9999).contains(opponentPoints), teamPoints != opponentPoints,
              season?.record(id:id,userPoints:teamPoints,opponentPoints:opponentPoints) == true else { return false }
        append(g,teamPoints,opponentPoints,stats,false); return true
    }
    private mutating func append(_ game:SeasonGame,_ points:Int,_ opponent:Int,_ stats:PlayerBox,_ simulated:Bool) {
        results.append(CareerResult(id:"\(year)-\(game.id)",year:year,opponent:game.home == schoolID ? game.away:game.home,teamPoints:points,opponentPoints:opponent,simulated:simulated,stats:stats)); experience += 10 + stats.points + stats.assists*2 + stats.rebounds + stats.steals*2
    }
    public mutating func advanceRound() {
        guard !graduated, let current = season, current.phase != .complete else { return }
        let next = current.next
        let charts = settings.depthCharts; season?.simulateRound(depthCharts:charts)
        if let next, let g = season?.games.first(where:{$0.id == next.id}), let h = g.homeScore, let a = g.awayScore {
            let pts = g.home == schoolID ? h:a, opp = g.home == schoolID ? a:h
            let roll = Int(g.id.utf8.reduce(seed &+ UInt64(year)) { ($0 ^ UInt64($1)) &* 1099511628211 } % 9)
            // Role determines simulated opportunities, not the manually locked-player match.
            let minutes = role.simulatedMinutes
            func scaled(_ value:Int) -> Int { max(0,(value*minutes+15)/30) }
            var box = PlayerBox(); box.makes = min(pts/2,scaled(max(0,(shooting-45)/6+roll-2))); box.points = box.makes*2
            box.attempts = box.makes+scaled(3+roll/2); box.rebounds = scaled((position == .c || position == .pf ? 5:2)+roll/3)
            box.assists = scaled((position == .pg ? 4:1)+roll/3); box.steals = scaled(roll/4); box.turnovers = scaled(roll/3)
            append(g,pts,opp,box,true)
        }
        workouts = min(3,workouts+1)
    }
    @discardableResult public mutating func advanceYear() -> Bool {
        guard !graduated, season?.phase == .complete else { return false }
        if year == 4 { graduated = true; return true }
        year += 1; shooting = min(99,shooting+2); speed = min(99,speed+2); defense = min(99,defense+2)
        let rosterSeed = seed &+ UInt64(year)*101
        let generated = season!.isExpanded ? League.generateExpanded(seed:rosterSeed) : League.generate(seed:rosterSeed)
        let byID = Dictionary(uniqueKeysWithValues:generated.schools.map { ($0.id,$0) })
        let next = League(schools: season!.league.schools.map { old in
            var school = old
            if let fresh = byID[old.id] { school.roster = fresh.roster }
            return school
        })
        startSeason(next); return true
    }
}

extension PlayerCareer {
    public func matchSettings(inheriting global: ExhibitionSettings) -> ExhibitionSettings {
        var result = global
        result.depthCharts = settings.depthCharts
        if let id = schoolID { result.homeID = id }
        return result
    }
    public static func loadSave(_ data: Data) throws -> PlayerCareer {
        let value = try JSONDecoder().decode(Self.self,from:data)
        guard (0...4).contains(value.year), (0...3).contains(value.workouts), (65...88).contains(value.height),
              [value.shooting,value.speed,value.defense].allSatisfy({ (35...99).contains($0) }),
              value.experience >= 0, value.experience <= 10_000_000,
              (0...value.experience).contains(value.spentExperience ?? 0),
              !value.graduated || value.year == 4,
              value.results.count <= (value.season?.isExpanded == true ? 148 : 132), Set(value.results.map(\.id)).count == value.results.count else { throw SaveValidationError.invalid }
        if value.year == 0 {
            guard value.season == nil, value.schoolID == nil, value.results.isEmpty else { throw SaveValidationError.invalid }
        } else {
            guard let season = value.season, value.schoolID == season.user,
                  let athlete = value.athlete, athlete.position == value.position,
                  athlete.shooting == value.shooting, athlete.speed == value.speed, athlete.defense == value.defense,
                  !value.graduated || season.phase == .complete else { throw SaveValidationError.invalid }
            try season.validateSave()
        }
        for r in value.results {
            let stats = r.stats
            guard (1...value.year).contains(r.year), (0...9999).contains(r.opponentPoints),
                  r.teamPoints != r.opponentPoints, Self.validStats(stats,teamPoints:r.teamPoints) else { throw SaveValidationError.invalid }
        }
        return value
    }
}
