import Foundation

public struct Vec: Equatable {
    public var x: Double, y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    public static let zero = Vec(0,0)
    public static func + (a: Vec,b: Vec)->Vec { Vec(a.x+b.x,a.y+b.y) }
    public static func - (a: Vec,b: Vec)->Vec { Vec(a.x-b.x,a.y-b.y) }
    public static func * (a: Vec,b: Double)->Vec { Vec(a.x*b,a.y*b) }
    public var length: Double { hypot(x,y) }
    public var unit: Vec { length > 0.0001 ? self * (1/length) : .zero }
    public func distance(_ b: Vec)->Double { (self-b).length }
    public func bounded()->Vec { Vec(min(920,max(20,x)),min(480,max(20,y))) }
}
public enum Team: Int, CaseIterable { case home, away
    public var other: Team { self == .home ? .away : .home }
    public var hoop: Vec { Vec(self == .home ? 888 : 52,250) }
    public var name: String { self == .home ? "Northbridge" : "Redwood State" }
}
public struct Player {
    public let id: Int, team: Team, number: Int
    public var position: Vec
    public var shooting: Double, speed: Double
    public var name: String = ""
    public var defense: Double = 0.65
    public var stamina = 1.0, fouls = 0
    public var rosterID: String? = nil
}
public struct PlayerBox: Codable, Equatable {
    public var points = 0, rebounds = 0, assists = 0, steals = 0, turnovers = 0, fouls = 0
    public var attempts = 0, makes = 0, freeThrowsAttempted = 0, freeThrowsMade = 0
    public init() {}
    public mutating func add(_ other: PlayerBox) {
        points += other.points; rebounds += other.rebounds; assists += other.assists; steals += other.steals; turnovers += other.turnovers; fouls += other.fouls
        attempts += other.attempts; makes += other.makes; freeThrowsAttempted += other.freeThrowsAttempted; freeThrowsMade += other.freeThrowsMade
    }
}
public enum AchievementMetric: String, Codable, CaseIterable {
    case games, wins, points, assists, rebounds, steals, dunks, threes, freeThrows, makes, conferenceTitles, nationalTitles
    public var live: Bool { ![Self.games,.wins,.conferenceTitles,.nationalTitles].contains(self) }
}
public enum AchievementCategory: String, CaseIterable { case match = "In-game challenges", lifetime = "Lifetime milestones", completion = "Mode completion" }
public struct AchievementTotals: Codable, Equatable {
    private var counts: [String:Int] = [:]
    public init() {}
    public subscript(_ metric:AchievementMetric) -> Int { min(1_000_000_000,max(0,counts[metric.rawValue] ?? 0)) }
    public mutating func add(_ other:Self) {
        for metric in AchievementMetric.allCases { counts[metric.rawValue] = min(1_000_000_000,self[metric]+other[metric]) }
    }
    public static func match(finished:Bool,home:Int,away:Int,stats:PlayerBox,dunks:Int,stage:MatchStage) -> Self {
        var value = Self()
        let win = finished && home > away
        let threes = max(0,stats.points-2*stats.makes-stats.freeThrowsMade)
        value.counts = ["games":finished ? 1 : 0,"wins":win ? 1 : 0,"points":max(0,home),"assists":stats.assists,
            "rebounds":stats.rebounds,"steals":stats.steals,"dunks":dunks,"threes":threes,"freeThrows":stats.freeThrowsMade,"makes":stats.makes,
            "conferenceTitles":win && stage == .conferenceFinal ? 1 : 0,"nationalTitles":win && stage == .nationalFinal ? 1 : 0]
        return value
    }
}
public enum MatchAchievement: String, CaseIterable, Codable, Identifiable {
    case firstFinish, firstWin, blowout, thriller, sharpShooter, ballMovement, glassCleaner, pickpocket, slamTime, conferenceChampion, nationalChampion, cleanWin, points30, points50, points80, lifepoints500, lifepoints2000, lifepoints5000, threes3, threes5, threes10, lifethrees50, lifethrees250, dunks2, dunks5, lifedunks10, lifedunks50, assists15, lifeassists100, lifeassists500, rebounds25, liferebounds250, liferebounds1000, steals10, lifesteals50, lifesteals250, freeThrows10, lifefreeThrows100, makes10, makes20, lifemakes250, lifemakes1000, lifegames5, lifegames10, lifegames25, lifegames50, lifegames100, lifewins5, lifewins10, lifewins25, lifewins50, lifeconferenceTitles3, lifenationalTitles3, seasonComplete, dynastyComplete, dynastyFive, careerGraduate, careerSeason, seasonNational, dynastyNational, careerNational
    public var id: String { rawValue }
    private var definition: (String,String,AchievementMetric?,Int,AchievementCategory) {
        switch self {
        case .firstFinish: return ("Tip-Off Complete","Complete a played game.",.games,1,.match)
        case .firstWin: return ("First of Many","Win a played game.",.wins,1,.match)
        case .blowout: return ("No Contest","Win by 20 or more points.",nil,0,.match)
        case .thriller: return ("Heart Stopper","Win by 3 points or fewer.",nil,0,.match)
        case .sharpShooter: return ("Nothing But Net","Make 5 field goals and shoot 70% or better.",nil,0,.match)
        case .ballMovement: return ("Dimes for Days","Record 10 team assists.",.assists,10,.match)
        case .glassCleaner: return ("Glass Cleaner","Record 15 team rebounds.",.rebounds,15,.match)
        case .pickpocket: return ("Pickpocket","Record 5 team steals.",.steals,5,.match)
        case .slamTime: return ("Above the Rim","Make a dunk in a completed game.",.dunks,1,.match)
        case .conferenceChampion: return ("Conference Kings","Win a played conference final.",.conferenceTitles,1,.match)
        case .nationalChampion: return ("Campus Kings","Win a played national final.",.nationalTitles,1,.match)
        case .cleanWin: return ("Clean Machine","Win without a team turnover.",nil,0,.match)
        case .points30: return ("Thirty Ball","Score 30 points in one game.",.points,30,.match)
        case .points50: return ("Half Century","Score 50 points in one game.",.points,50,.match)
        case .points80: return ("Scoreboard Inferno","Score 80 points in one game.",.points,80,.match)
        case .lifepoints500: return ("Five Hundred Club","Score 500 points across completed played games.",.points,500,.lifetime)
        case .lifepoints2000: return ("Scoring Legend","Score 2000 points across completed played games.",.points,2000,.lifetime)
        case .lifepoints5000: return ("King of Buckets","Score 5000 points across completed played games.",.points,5000,.lifetime)
        case .threes3: return ("Downtown Delivery","Make 3 three-pointers in one game.",.threes,3,.match)
        case .threes5: return ("Rainmaker","Make 5 three-pointers in one game.",.threes,5,.match)
        case .threes10: return ("Three-Point Storm","Make 10 three-pointers in one game.",.threes,10,.match)
        case .lifethrees50: return ("Downtown Regular","Make 50 three-pointers across completed played games.",.threes,50,.lifetime)
        case .lifethrees250: return ("Long Range Legend","Make 250 three-pointers across completed played games.",.threes,250,.lifetime)
        case .dunks2: return ("Double Slam","Make 2 dunks in one game.",.dunks,2,.match)
        case .dunks5: return ("Rim Wrecker","Make 5 dunks in one game.",.dunks,5,.match)
        case .lifedunks10: return ("Flight School","Make 10 dunks across completed played games.",.dunks,10,.lifetime)
        case .lifedunks50: return ("Air Royalty","Make 50 dunks across completed played games.",.dunks,50,.lifetime)
        case .assists15: return ("Passing Clinic","Record 15 assists in one game.",.assists,15,.match)
        case .lifeassists100: return ("Floor General","Record 100 assists across completed played games.",.assists,100,.lifetime)
        case .lifeassists500: return ("Maestro","Record 500 assists across completed played games.",.assists,500,.lifetime)
        case .rebounds25: return ("Board Meeting","Record 25 rebounds in one game.",.rebounds,25,.match)
        case .liferebounds250: return ("Rebound Royalty","Record 250 rebounds across completed played games.",.rebounds,250,.lifetime)
        case .liferebounds1000: return ("Board Emperor","Record 1000 rebounds across completed played games.",.rebounds,1000,.lifetime)
        case .steals10: return ("Grand Theft Basketball","Record 10 steals in one game.",.steals,10,.match)
        case .lifesteals50: return ("Ball Hawk","Record 50 steals across completed played games.",.steals,50,.lifetime)
        case .lifesteals250: return ("Defensive Dynasty","Record 250 steals across completed played games.",.steals,250,.lifetime)
        case .freeThrows10: return ("Charity Stripe","Make 10 free throws in one game.",.freeThrows,10,.match)
        case .lifefreeThrows100: return ("Free Throw Master","Make 100 free throws across completed played games.",.freeThrows,100,.lifetime)
        case .makes10: return ("Bucket Factory","Make 10 field goals in one game.",.makes,10,.match)
        case .makes20: return ("Automatic","Make 20 field goals in one game.",.makes,20,.match)
        case .lifemakes250: return ("Bucket Collector","Make 250 field goals across completed played games.",.makes,250,.lifetime)
        case .lifemakes1000: return ("Net Destroyer","Make 1000 field goals across completed played games.",.makes,1000,.lifetime)
        case .lifegames5: return ("Getting Warm","Complete 5 games across completed played games.",.games,5,.lifetime)
        case .lifegames10: return ("Gym Regular","Complete 10 games across completed played games.",.games,10,.lifetime)
        case .lifegames25: return ("Court Veteran","Complete 25 games across completed played games.",.games,25,.lifetime)
        case .lifegames50: return ("Iron Hooper","Complete 50 games across completed played games.",.games,50,.lifetime)
        case .lifegames100: return ("Century Club","Complete 100 games across completed played games.",.games,100,.lifetime)
        case .lifewins5: return ("Winning Habit","Win 5 games across completed played games.",.wins,5,.lifetime)
        case .lifewins10: return ("Ten Down","Win 10 games across completed played games.",.wins,10,.lifetime)
        case .lifewins25: return ("Powerhouse","Win 25 games across completed played games.",.wins,25,.lifetime)
        case .lifewins50: return ("Win Machine","Win 50 games across completed played games.",.wins,50,.lifetime)
        case .lifeconferenceTitles3: return ("Conference Empire","Win 3 conference finals across completed played games.",.conferenceTitles,3,.lifetime)
        case .lifenationalTitles3: return ("Three Crowns","Win 3 national finals across completed played games.",.nationalTitles,3,.lifetime)
        case .seasonComplete: return ("Season Survivor","Complete a season-mode campaign.",nil,0,.completion)
        case .dynastyComplete: return ("Building a Dynasty","Complete a dynasty season.",nil,0,.completion)
        case .dynastyFive: return ("Five-Year Plan","Complete five seasons in one dynasty.",nil,0,.completion)
        case .careerGraduate: return ("Cap and Gown","Graduate in player career mode.",nil,0,.completion)
        case .careerSeason: return ("Fresh Start","Complete a career season.",nil,0,.completion)
        case .seasonNational: return ("Season Supreme","Win the national title in season mode.",nil,0,.completion)
        case .dynastyNational: return ("Dynasty Crown","Win a national title in dynasty mode.",nil,0,.completion)
        case .careerNational: return ("College Royalty","Win a national title in career mode.",nil,0,.completion)
        }
    }
    public var title: String { definition.0 }
    public var requirement: String { definition.1 }
    public var metric: AchievementMetric? { definition.2 }
    public var target: Int { definition.3 }
    public var category: AchievementCategory { definition.4 }
    public static func earned(finished:Bool,home:Int,away:Int,stats:PlayerBox,dunks:Int,stage:MatchStage) -> Set<Self> {
        guard finished else { return [] }
        let values = AchievementTotals.match(finished:true,home:home,away:away,stats:stats,dunks:dunks,stage:stage)
        var result = Set(allCases.filter { goal in
            guard goal.category == .match, let metric = goal.metric else { return false }
            return values[metric] >= goal.target
        })
        if home > away {
            if home-away >= 20 { result.insert(.blowout) }
            if home-away <= 3 { result.insert(.thriller) }
            if stats.turnovers == 0 { result.insert(.cleanWin) }
        }
        if stats.makes >= 5 && stats.attempts > 0 && Double(stats.makes)/Double(stats.attempts) >= 0.70 { result.insert(.sharpShooter) }
        return result
    }
}
public enum BadgeTier: String, CaseIterable { case bronze = "Bronze", silver = "Silver", gold = "Gold", platinum = "Platinum" }
public enum SkillBadge: String, CaseIterable, Identifiable {
    case scorer = "Scorer", playmaker = "Playmaker", rebounder = "Rebounder", defender = "Defender", dunker = "Dunker", sniper = "Sniper", veteran = "Veteran", winner = "Winner"
    public var id: String { rawValue }
    public var metric: AchievementMetric {
        switch self {
        case .scorer: return .points; case .playmaker: return .assists; case .rebounder: return .rebounds; case .defender: return .steals
        case .dunker: return .dunks; case .sniper: return .threes; case .veteran: return .games; case .winner: return .wins
        }
    }
    public var thresholds: [Int] {
        switch self {
        case .scorer: return [100,500,2000,5000]
        case .playmaker: return [25,100,250,500]
        case .rebounder: return [50,250,500,1000]
        case .defender: return [10,50,100,250]
        case .dunker: return [5,10,25,50]
        case .sniper: return [10,50,100,250]
        case .veteran: return [5,10,50,100]
        case .winner: return [5,10,25,50]
        }
    }
    public func tier(in totals:AchievementTotals) -> BadgeTier? {
        zip(BadgeTier.allCases,thresholds).filter { totals[metric] >= $0.1 }.last?.0
    }
    public func nextTarget(in totals:AchievementTotals) -> Int? { thresholds.first { totals[metric] < $0 } }
}
public struct AchievementCabinet: Codable, Equatable {
    public private(set) var unlocked: Set<MatchAchievement> = []
    // Optional so the original 11-trophy saves decode without migration.
    private var savedTotals: AchievementTotals? = nil
    private var lastMatchID: UUID? = nil
    public var totals: AchievementTotals { savedTotals ?? AchievementTotals() }
    public init() {}
    @discardableResult public mutating func unlock(_ earned:Set<MatchAchievement>) -> Set<MatchAchievement> {
        let new = earned.subtracting(unlocked)
        unlocked.formUnion(earned)
        return new
    }
    @discardableResult public mutating func recordMatch(id:UUID,finished:Bool,home:Int,away:Int,stats:PlayerBox,dunks:Int,stage:MatchStage) -> Set<MatchAchievement> {
        guard finished, lastMatchID != id else { return [] }
        var sum = totals
        sum.add(.match(finished:true,home:home,away:away,stats:stats,dunks:dunks,stage:stage))
        savedTotals = sum; lastMatchID = id
        var earned = MatchAchievement.earned(finished:true,home:home,away:away,stats:stats,dunks:dunks,stage:stage)
        earned.formUnion(MatchAchievement.allCases.filter { goal in
            guard goal.category == .lifetime, let metric = goal.metric else { return false }
            return sum[metric] >= goal.target
        })
        return unlock(earned)
    }
    public func progressNotices(previous:AchievementTotals,current:AchievementTotals) -> [String] {
        var notices:[String] = []
        for goal in MatchAchievement.allCases where !unlocked.contains(goal) {
            guard let metric = goal.metric, metric.live else { continue }
            let saved = goal.category == .lifetime ? totals[metric] : 0
            let old = saved+previous[metric], now = saved+current[metric]
            if old < goal.target && now >= goal.target { notices.append(goal.title + " • target reached! Finish game to unlock") }
            else if goal.target >= 2 && old < (goal.target+1)/2 && now >= (goal.target+1)/2 && now < goal.target {
                notices.append(goal.title + " • \(now)/\(goal.target)")
            }
        }
        for badge in SkillBadge.allCases where badge.metric.live {
            var old = totals; old.add(previous)
            var new = totals; new.add(current)
            if let tier = badge.tier(in:new), tier != badge.tier(in:old) { notices.append(badge.rawValue + " • " + tier.rawValue + " badge pending") }
        }
        return notices
    }
}
public enum OffensivePlaybook: String, CaseIterable, Codable {
    case balanced = "Balanced", spread = "Five-out spacing", highLow = "High-low offense"
}
public enum DefensivePlaybook: String, CaseIterable, Codable {
    case man = "Man-to-man", zone = "2-3 zone", pressure = "Ball pressure", fullCourtPress = "Full-court press"
}
public enum ScreenPhase: String, Equatable {
    case approaching = "Setting screen", planted = "Screen set", rolling = "Rolling to basket"
}
public struct Game {
    public static let width = 940.0, height = 500.0
    public private(set) var players: [Player] = []
    public private(set) var possession: Int? = 0
    public private(set) var ball = Vec.zero
    public private(set) var selected = 0
    public let lockedPlayer: Int?
    public private(set) var playerStats = Array(repeating: PlayerBox(), count: 10)
    /// The ten player indices are court slots, not permanent athlete identities.
    public struct Reserve {
        public var player: Player
        public var stats: PlayerBox
        public var seconds: Double
    }
    public private(set) var reserves: [Int:[Reserve]] = [:]
    public private(set) var playingSeconds = Array(repeating: 0.0, count: 10)
    public private(set) var substitutionCount = 0
    private var originalStarters: [Int:String] = [:]
    public var automaticHomeRotations = true
    public private(set) var homeTimeoutsRemaining = 4
    public private(set) var timeoutActive = false
    public var canCallTimeout: Bool {
        guard !finished, !timeoutActive, lockedPlayer == nil, homeTimeoutsRemaining > 0,
              gameClock > 0, shotClock > 0, flight == nil, freeThrowShooter == nil,
              shotMeter == nil, let p = possession else { return false }
        return players[p].team == .home
    }
    /// A charged coaching stoppage, not the ordinary pause menu.
    @discardableResult public mutating func callTimeout() -> Bool {
        guard canCallTimeout else { return false }
        homeTimeoutsRemaining -= 1
        timeoutActive = true
        screen = nil; trapTimer = 0
        input = .zero; sprinting = false
        for i in players.indices {
            players[i].stamina = min(1,players[i].stamina+0.22)
        }
        for slot in Array(reserves.keys) {
            if var depth = reserves[slot] {
                for i in depth.indices { depth[i].player.stamina = min(1,depth[i].player.stamina+0.22) }
                reserves[slot] = depth
            }
        }
        substitutionWindow = true
        let changed = applyQueuedSubstitutions()
        rotateAtStoppage(excluding:changed)
        status = "Timeout • " + homeName
        return true
    }
    @discardableResult public mutating func endTimeout() -> Bool {
        guard timeoutActive else { return false }
        timeoutActive = false
        substitutionWindow = true
        status = homeName + " ball"
        return true
    }
    public private(set) var homeOffense: OffensivePlaybook = .balanced
    public private(set) var homeDefense: DefensivePlaybook = .man
    private struct ScreenAction {
        let handler: Int, screener: Int, target: Vec
        var phase: ScreenPhase = .approaching
        var elapsed = 0.0
    }
    private var screen: ScreenAction?
    private var trapTimer = 0.0
    /// Primary defender and sideline-side helper; the other three keep their marks.
    func pressTrapSlots(handler:Int,position:Vec) -> [Int] {
        guard homeDefense == .fullCourtPress, (5..<10).contains(handler),
              position.x > 500, abs(position.y-250) > 125 else { return [] }
        let primary = handler % 5
        let preferred = position.y < 250 ? 1 : 2
        let helper = primary == preferred ? 0 : preferred
        return [primary,helper]
    }
    public var pressTrapActive: Bool {
        guard let p = possession, freeThrowShooter == nil else { return false }
        let location = players[p].position
        let slots = pressTrapSlots(handler:p,position:location)
        return slots.count == 2 && slots.allSatisfy { players[$0].position.distance(location) < 62 }
    }
    public var pressureDefense: Bool { homeDefense == .pressure || homeDefense == .fullCourtPress }
    public var screenPhase: ScreenPhase? { screen?.phase }
    public var screeningPlayer: Int? { screen?.screener }
    public var canCallScreen: Bool {
        guard lockedPlayer == nil, screen == nil, canPass, shotClock > 4, gameClock > 4,
              let p = possession else { return false }
        return players[p].team == .home && players[p].position.x < 810
    }
    public var canRollPass: Bool {
        guard canPass, let screen, screen.phase == .rolling else { return false }
        return possession == screen.handler
    }
    @discardableResult public mutating func callScreen() -> Bool {
        guard canCallScreen, let handler = possession else { return false }
        let point = players[handler].position
        let bigs = [3,4].filter { $0 != handler && players[$0].fouls < 5 }
        guard let screener = bigs.min(by: {
            players[$0].position.distance(point) < players[$1].position.distance(point)
        }) else { return false }
        let side = players[screener].position.y >= point.y ? 1.0 : -1.0
        screen = ScreenAction(handler:handler,screener:screener,target:(point+Vec(52,side*26)).bounded())
        substitutionWindow = false
        status = ScreenPhase.approaching.rawValue
        return true
    }
    @discardableResult public mutating func passToRoller() -> Bool {
        guard canRollPass, let screen else { return false }
        startPass(screen.handler,screen.screener)
        return true
    }
    private mutating func advanceScreen(_ dt:Double) {
        guard var action = screen else { return }
        guard offenseTeam == .home, freeThrowShooter == nil, !finished,
              possession == action.handler || (action.phase == .rolling && pendingPasser == action.handler && flight != nil) else {
            screen = nil; return
        }
        action.elapsed += dt
        switch action.phase {
        case .approaching:
            if players[action.screener].position.distance(action.target) < 24 {
                action.phase = .planted; action.elapsed = 0; status = action.phase.rawValue
            } else if action.elapsed > 3.5 { screen = nil; status = "Screen expired"; return }
        case .planted:
            if action.elapsed >= 0.8 {
                action.phase = .rolling; action.elapsed = 0; status = action.phase.rawValue
            }
        case .rolling:
            if action.elapsed >= 3 { screen = nil; return }
        }
        screen = action
    }
    @discardableResult public mutating func setPlaybook(offense:OffensivePlaybook,defense:DefensivePlaybook) -> Bool {
        guard !finished, lockedPlayer == nil else { return false }
        homeOffense = offense; homeDefense = defense
        return true
    }
    public private(set) var pendingSubstitutions: [Int:String] = [:]
    /// Read-only snapshot for the match box score. IDs are unique even in a mirror match.
    public struct BoxScoreRow: Identifiable, Equatable {
        public let id: String, rosterID: String?
        public let slot: Int, name: String, number: Int, active: Bool, started: Bool
        public let energy: Int, seconds: Int
        public let stats: PlayerBox
    }
    public func boxScore(for team: Team) -> [BoxScoreRow] {
        let slots = players.indices.filter { players[$0].team == team }
        return slots.flatMap { slot -> [BoxScoreRow] in
            func row(_ p:Player,_ stats:PlayerBox,_ seconds:Double,_ active:Bool) -> BoxScoreRow {
                BoxScoreRow(id:"\(slot):\(p.rosterID ?? "default")",rosterID:p.rosterID,slot:slot,
                    name:p.name.isEmpty ? "Player \(p.number)" : p.name,number:p.number,active:active,
                    started:originalStarters[slot] == p.rosterID,
                    energy:Int(p.stamina*100),seconds:Int(seconds),stats:stats)
            }
            return [row(players[slot],playerStats[slot],playingSeconds[slot],true)] +
                (reserves[slot] ?? []).map { row($0.player,$0.stats,$0.seconds,false) }
        }
    }
    /// Aggregate all athletes, including those substituted out earlier in the match.
    /// Recognize the winning team's best recorded performance, including reserves.
    /// Deterministic tie breaks: impact, points, assists, then roster-row ID.
    public func playerOfGame() -> BoxScoreRow? {
        guard finished, homeScore != awayScore else { return nil }
        let winner:Team = homeScore > awayScore ? .home : .away
        func impact(_ row:BoxScoreRow) -> Int {
            let s = row.stats
            return 2*s.points + 3*s.rebounds + 4*s.assists + 4*s.steals - 3*s.turnovers - s.fouls - (s.attempts-s.makes)
        }
        return boxScore(for:winner).filter { $0.seconds > 0 || $0.stats != PlayerBox() }.sorted { a,b in
            if impact(a) != impact(b) { return impact(a) > impact(b) }
            if a.stats.points != b.stats.points { return a.stats.points > b.stats.points }
            if a.stats.assists != b.stats.assists { return a.stats.assists > b.stats.assists }
            return a.id < b.id
        }.first
    }
    public func teamTotals(for team:Team) -> PlayerBox {
        boxScore(for:team).reduce(into:PlayerBox()) { $0.add($1.stats) }
    }
    public func benchPoints(for team:Team) -> Int {
        boxScore(for:team).filter { !$0.started }.reduce(0) { $0 + $1.stats.points }
    }
    public func starterPoints(for team:Team) -> Int {
        boxScore(for:team).filter { $0.started }.reduce(0) { $0 + $1.stats.points }
    }
    /// Queue a home-team reserve for the next possession reset. A new request
    /// replaces the previous one at that position; live play is never interrupted.
    @discardableResult
    public mutating func requestSubstitution(slot:Int, rosterID:String) -> Bool {
        guard !finished, lockedPlayer == nil, (0..<5).contains(slot),
              reserves[slot]?.contains(where: { $0.player.rosterID == rosterID && $0.player.fouls < 5 }) == true else { return false }
        if canSubstitute {
            pendingSubstitutions.removeValue(forKey:slot)
            return substitute(slot:slot,rosterID:rosterID)
        }
        pendingSubstitutions[slot] = rosterID
        return true
    }
    public mutating func cancelSubstitution(slot:Int) {
        pendingSubstitutions.removeValue(forKey:slot)
    }
    private mutating func applyQueuedSubstitutions() -> Set<Int> {
        var changed = Set<Int>()
        for slot in pendingSubstitutions.keys.sorted() {
            if let id = pendingSubstitutions[slot], substitute(slot:slot,rosterID:id) { changed.insert(slot) }
        }
        pendingSubstitutions.removeAll()
        return changed
    }
    private var substitutionWindow = false
    public var automaticRotations = true
    public var canSubstitute: Bool {
        lockedPlayer == nil && !finished && substitutionWindow && flight == nil && freeThrowShooter == nil && shotMeter == nil
    }
    private var lastPasser: Int? = nil, assistReceiver: Int? = nil
    private var assistTime = 0.0
    private var pendingPasser: Int? = nil
    public var canShoot: Bool { !finished && !timeoutActive && (isHomeFreeThrow || (freeThrowShooter == nil && flight == nil && possession.map { players[$0].team == .home && (lockedPlayer == nil || $0 == lockedPlayer) } == true)) }
    public var canPass: Bool { !finished && !timeoutActive && freeThrowShooter == nil && shotMeter == nil && flight == nil && possession.map { players[$0].team == .home } == true }
    public var isPlayerLocked: Bool { lockedPlayer != nil }
    public private(set) var homeScore = 0, awayScore = 0
    public private(set) var half = 1
    public private(set) var gameClock: Double
    public private(set) var shotClock = 30.0
    public private(set) var status = "Northbridge ball"
    public private(set) var finished = false
    public private(set) var attempts = 0, makes = 0, turnovers = 0
    public private(set) var homeDunks = 0
    public var input = Vec.zero
    public var sprinting = false
    /// The app uses arcade controls; the original engine remains available for
    /// reproducible simulation and legacy test scenarios.
    public let arcade: Bool
    public let difficulty: Difficulty
    public var shotMeterDuration: Double { arcade ? 0.68 : 0.85 }
    public var greenWindow: Double {
        guard arcade else { return 0.054 }
        switch difficulty { case .rookie: return 0.18; case .standard: return 0.13; case .expert: return 0.085 }
    }
    public func releaseQuality(at meter:Double) -> Double {
        guard meter.isFinite else { return 0 }
        let m = min(1,max(0,meter))
        if !arcade { return max(0,1-abs(m-0.68)/0.45) }
        // Quick taps remain viable; deliberately timing the green zone pays off.
        if m < 0.12 { return difficulty == .rookie ? 0.78 : difficulty == .expert ? 0.64 : 0.72 }
        let error = abs(m-0.68)
        if error <= greenWindow { return 1 }
        return max(0.25,1-(error-greenWindow)/0.40)
    }
    public private(set) var shotMeter: Double? = nil
    public private(set) var homeFouls = 0, awayFouls = 0, freeThrowsMade = 0, freeThrowsAttempted = 0, steals = 0
    public private(set) var lastShotFeedback = ""
    public private(set) var freeThrowsRemaining = 0
    public private(set) var freeThrowShooter: Int? = nil
    public var isHomeFreeThrow: Bool { freeThrowShooter.map { players[$0].team == .home && (lockedPlayer == nil || $0 == lockedPlayer) } ?? false }
    private var freeThrowTimer = 0.0
    private var passCooldown = 0.0
    private var offenseTeam: Team = .home
    private let halfLength: Double
    public let homeName: String, awayName: String
    private func teamName(_ team: Team) -> String { team == .home ? homeName : awayName }
    private var rng: UInt64
    private var aiTimer = 0.0, stealCooldown = 0.0
    public private(set) var crossoverCooldown = 0.0
    private var crossoverTime = 0.0, crossoverDirection = Vec.zero
    private var crossoverDefender: Int? = nil
    public private(set) var homeHotStreak = 0
    public var onFire: Bool { arcade && homeHotStreak >= 3 }
    public var crossingOver: Bool { crossoverTime > 0 && possession == selected }
    public var canCrossover: Bool {
        arcade && canPass && possession == selected && crossoverCooldown <= 0 &&
            players[selected].stamina >= 0.30 && gameClock > 0 && shotClock > 0
    }
    /// A short directional burst that also works when the thumb is not on the stick.
    @discardableResult public mutating func crossover() -> Bool {
        guard canCrossover else { return false }
        let origin = players[selected].position
        let nearest = nearestOpponent(to:selected)
        let side: Double
        if abs(input.y) > 0.2 { side = input.y > 0 ? 1 : -1 }
        else if origin.y < 85 { side = 1 }
        else if origin.y > 415 { side = -1 }
        else if let nearest { side = players[nearest].position.y >= origin.y ? -1 : 1 }
        else { side = origin.y < 250 ? 1 : -1 }
        crossoverDirection = Vec(0.85,side*0.85).unit
        crossoverTime = 0.32; crossoverCooldown = 1.6
        crossoverDefender = nearest.flatMap { players[$0].position.distance(origin) < 90 ? $0 : nil }
        players[selected].stamina = max(0.15,players[selected].stamina-0.055)
        substitutionWindow = false
        status = crossoverDefender == nil ? "CROSSOVER BURST!" : "ANKLE BREAKER!"
        return true
    }
    public mutating func cancelCrossover() {
        crossoverTime = 0; crossoverDefender = nil; crossoverDirection = .zero
    }
    /// Cosmetic height only; does not change collisions or shot outcomes.
    public var ballHeight: Double {
        guard let flight else { return 0 }
        let t = min(1, max(0, flight.elapsed / flight.duration))
        let arc = 4 * t * (1-t)
        switch flight.kind {
        case .shot: return (flight.isDunk ? 30 : 50) * arc
        case .pass: return 9 * arc
        case .rebound: return 15 * arc
        }
    }
    private var flight: Flight?
    private struct Flight { var start: Vec, end: Vec, elapsed: Double, duration: Double; var kind: Kind; var isDunk = false }
    private enum Kind { case pass(Int), shot(Int, Int, Bool), rebound(Team) }
    public init(seed: UInt64 = 42, halfLength: Double = 120, home: School? = nil, away: School? = nil, homeLineup: [String:String] = [:], awayLineup: [String:String] = [:], lockedPlayer: Int? = nil, difficulty: Difficulty = .standard, arcade: Bool = false) {
        self.arcade = arcade; self.difficulty = difficulty
        self.lockedPlayer = lockedPlayer.flatMap { (0..<5).contains($0) ? $0 : nil }
        homeName = home?.name ?? Team.home.name; awayName = away?.name ?? Team.away.name
        self.rng = seed == 0 ? 42 : seed; self.halfLength = max(1,halfLength); self.gameClock = max(1,halfLength)
        for team in Team.allCases { for i in 0..<5 {
            let school = team == .home ? home : away
            let athlete = school?.lineup(overrides: team == .home ? homeLineup : awayLineup)[i]
            players.append(Player(id: players.count, team: team, number: athlete?.number ?? [3,11,21,32,44][i], position: .zero, shooting: athlete.map { Double($0.shooting)/100 } ?? [0.75,0.83,0.69,0.60,0.53][i], speed: athlete.map { 100 + Double($0.speed)*1.35 } ?? [205,195,185,175,165][i], name: athlete?.name ?? "", defense: athlete.map { Double($0.defense)/100 } ?? 0.65))
        }}
        for i in players.indices where players[i].team == .away {
            let offset = difficulty.opponentRatingOffset
            players[i].shooting = min(0.99,max(0.35,players[i].shooting + offset))
            players[i].defense = min(0.99,max(0.35,players[i].defense + offset))
            players[i].speed *= 1 + offset
        }
        for team in Team.allCases {
            guard let school = team == .home ? home : away else { continue }
            let chart = school.depthChart(overrides: team == .home ? homeLineup : awayLineup)
            for (i, pos) in Position.allCases.enumerated() {
                let slot = team.rawValue * 5 + i
                guard let depth = chart[pos], let starter = depth.first else { continue }
                players[slot].rosterID = starter.id
                originalStarters[slot] = starter.id
                reserves[slot] = depth.dropFirst().map { athlete in
                    let offset = team == .away ? difficulty.opponentRatingOffset : 0
                    let player = Player(id:slot, team:team, number:athlete.number, position:.zero,
                        shooting:min(0.99,max(0.35,Double(athlete.shooting)/100 + offset)),
                        speed:(100 + Double(athlete.speed)*1.35)*(1+offset), name:athlete.name,
                        defense:min(0.99,max(0.35,Double(athlete.defense)/100 + offset)), rosterID:athlete.id)
                    return Reserve(player:player,stats:PlayerBox(),seconds:0)
                }
            }
        }
        restartPossession(.home)
    }
    /// Swap a same-position reserve into a court slot only during a possession reset.
    /// A career-locked match deliberately keeps its original lineup.
    @discardableResult
    public mutating func substitute(slot:Int, rosterID:String) -> Bool {
        guard canSubstitute, players.indices.contains(slot), var depth = reserves[slot],
              let index = depth.firstIndex(where: { $0.player.rosterID == rosterID && $0.player.fouls < 5 }) else { return false }
        let outgoing = Reserve(player:players[slot],stats:playerStats[slot],seconds:playingSeconds[slot])
        var incoming = depth[index]
        incoming.player.position = outgoing.player.position
        depth[index] = outgoing
        reserves[slot] = depth
        players[slot] = incoming.player
        playerStats[slot] = incoming.stats
        playingSeconds[slot] = incoming.seconds
        substitutionCount += 1
        return true
    }
    private mutating func rotateAtStoppage(excluding manualSlots:Set<Int> = []) {
        guard canSubstitute else { return }
        for slot in players.indices where !manualSlots.contains(slot) {
            let outgoing = players[slot]
            let eligible = (reserves[slot] ?? []).filter { $0.player.fouls < 5 }
            // Mandatory replacement when a same-position reserve is eligible.
            // An exhausted position is retained until cross-position rotations exist.
            if outgoing.fouls >= 5 {
                if let id = eligible.max(by: { $0.player.stamina < $1.player.stamina })?.player.rosterID {
                    substitute(slot:slot,rosterID:id)
                }
                continue
            }
            guard automaticRotations, outgoing.team == .away || automaticHomeRotations else { continue }
            let foulTrouble = outgoing.fouls >= (half == 1 ? 2 : 4)
            let options = eligible.filter {
                if foulTrouble && $0.player.fouls < outgoing.fouls && $0.player.stamina >= 0.45 { return true }
                return outgoing.stamina < 0.58 && $0.player.stamina >= outgoing.stamina + 0.20
            }
            if let id = options.max(by: { a,b in
                if foulTrouble && a.player.fouls != b.player.fouls { return a.player.fouls > b.player.fouls }
                return a.player.stamina < b.player.stamina
            })?.player.rosterID {
                substitute(slot:slot,rosterID:id)
            }
        }
    }
    public func statistics(for rosterID:String) -> PlayerBox? {
        if let index = players.firstIndex(where: { $0.rosterID == rosterID }) { return playerStats[index] }
        return reserves.values.flatMap { $0 }.first(where: { $0.player.rosterID == rosterID })?.stats
    }
    public func secondsPlayed(for rosterID:String) -> Double? {
        if let index = players.firstIndex(where: { $0.rosterID == rosterID }) { return playingSeconds[index] }
        return reserves.values.flatMap { $0 }.first(where: { $0.player.rosterID == rosterID })?.seconds
    }
    private mutating func random()->Double {
        rng ^= rng << 13; rng ^= rng >> 7; rng ^= rng << 17
        return Double(rng >> 11) / 9007199254740992.0
    }
    /// Reference positions in court coordinates; home attacks right, away left.
    public func formation(_ team: Team, attacking: Bool)->[Vec] {
        let base: [Vec]
        if attacking {
            switch team == .home ? homeOffense : .balanced {
            case .balanced: base = [Vec(455,250),Vec(630,105),Vec(630,395),Vec(760,170),Vec(760,330)]
            case .spread: base = [Vec(455,250),Vec(650,65),Vec(650,435),Vec(820,45),Vec(820,455)]
            case .highLow: base = [Vec(455,250),Vec(645,90),Vec(645,410),Vec(735,250),Vec(835,290)]
            }
        } else if team == .home && homeDefense == .zone {
            base = [Vec(670,170),Vec(670,330),Vec(800,110),Vec(805,250),Vec(800,390)]
        } else {
            base = [Vec(570,250),Vec(680,130),Vec(680,370),Vec(795,190),Vec(795,310)]
        }
        let right = attacking ? team == .home : team == .away
        return base.map { right ? $0 : Vec(940-$0.x,$0.y) }
    }
    /// Defensive targets depend on the selected scheme, not just a menu label.
    public func defensiveTarget(for id:Int) -> Vec? {
        guard players.indices.contains(id) else { return nil }
        let team = players[id].team
        let mark = players[team.other.rawValue*5+id%5].position
        let towardHoop = (team.other.hoop-mark).unit
        if team == .home && homeDefense == .zone {
            let anchor = formation(team,attacking:false)[id%5]
            let ballLocation = possession.map { players[$0].position } ?? ball
            let shift = Vec(min(70,max(-70,(ballLocation.x-180)*0.18)),min(70,max(-70,(ballLocation.y-250)*0.28)))
            let shifted = (anchor+shift).bounded()
            // The nearest zone player shades the ball, while the others keep their areas.
            let zones = formation(team,attacking:false)
            let nearest = zones.indices.min { zones[$0].distance(ballLocation) < zones[$1].distance(ballLocation) }
            if nearest == id%5 && shifted.distance(ballLocation) < 145 {
                return (shifted*0.45+(ballLocation+(team.other.hoop-ballLocation).unit*42)*0.55).bounded()
            }
            return shifted
        }
        if team == .home && homeDefense == .fullCourtPress, let p = possession, players[p].team == .away {
            let location = players[p].position
            let trap = pressTrapSlots(handler:p,position:location)
            if trap.count == 2 {
                if id == trap[0] { return (location+Vec(-28,0)).bounded() }
                if id == trap[1] { return (location+Vec(0,location.y < 250 ? 30 : -30)).bounded() }
            }
        }
        let spacing = team == .home && pressureDefense ? 24.0 : 48.0
        return (mark+towardHoop*spacing).bounded()
    }
    private mutating func restartPossession(_ team: Team) {
        cancelCrossover(); screen = nil; trapTimer = 0
        let start = team.rawValue*5
        for t in Team.allCases { let f = formation(t,attacking:t == team); for i in 0..<5 { players[t.rawValue*5+i].position = f[i] } }
        if team == .away && homeDefense == .fullCourtPress {
            let inbound = [Vec(820,100),Vec(730,60),Vec(730,365),Vec(570,175),Vec(570,390)]
            for i in 0..<5 {
                players[5+i].position = inbound[i]
                players[i].position = (inbound[i]+Vec(-48,0)).bounded()
            }
        }
        offenseTeam = team; shotMeter = nil; freeThrowShooter = nil; freeThrowsRemaining = 0; sprinting = false; passCooldown = 0; possession = start; ball = players[start].position; selected = lockedPlayer ?? 0; flight = nil; lastPasser = nil; assistReceiver = nil; pendingPasser = nil; assistTime = 0; shotClock = 30; aiTimer = 0; input = .zero
        substitutionWindow = true
        let manuallyChanged = applyQueuedSubstitutions()
        rotateAtStoppage(excluding:manuallyChanged)
        status = "\(teamName(team)) ball"
    }
    private mutating func changePossession(_ id: Int, message: String) {
        cancelCrossover(); screen = nil
        substitutionWindow = false
        let oldTeam = offenseTeam
        trapTimer = 0
        offenseTeam = players[id].team
        shotMeter = nil
        possession = id; ball = players[id].position; flight = nil
        if oldTeam != players[id].team { shotClock = 30 }
        if oldTeam != players[id].team { lastPasser = nil; assistReceiver = nil; assistTime = 0 }
        if players[id].team == .home && lockedPlayer == nil { selected = id }
        aiTimer = 0; status = message
    }
    public mutating func switchPlayer() {
        guard lockedPlayer == nil, !finished, !timeoutActive, freeThrowShooter == nil, offenseTeam == .away else { return }
        if let p = possession {
            let choices = players.filter { $0.team == .home && $0.id != selected }
            selected = choices.min { $0.position.distance(players[p].position) < $1.position.distance(players[p].position) }?.id ?? selected
        } else { selected = (selected+1)%5 }
    }
    public mutating func pass() {
        guard !finished, !timeoutActive, freeThrowShooter == nil, shotMeter == nil, let p = possession, players[p].team == .home, flight == nil else { return }
        if let lockedPlayer, p != lockedPlayer { startPass(p,lockedPlayer); return }
        let candidates = players.filter { $0.team == .home && $0.id != p }
        let direction = input.length > 0.15 ? input.unit : (Team.home.hoop-players[p].position).unit
        let target = candidates.max { a,b in
            let av = (a.position-players[p].position).unit, bv = (b.position-players[p].position).unit
            return av.x*direction.x+av.y*direction.y < bv.x*direction.x+bv.y*direction.y
        }!
        startPass(p,target.id)
    }
    private mutating func startPass(_ from:Int,_ to:Int) {
        cancelCrossover()
        if screen?.phase != .rolling || screen?.screener != to { screen = nil }
        substitutionWindow = false
        pendingPasser = from; lastPasser = nil; assistReceiver = nil; assistTime = 0
        let a = players[from].position, b = players[to].position
        flight = Flight(start:a,end:b,elapsed:0,duration:max(arcade ? 0.11 : 0.16,a.distance(b)/(arcade ? 900 : 650)),kind:.pass(to)); possession = nil; status = "Pass"
    }
    public mutating func beginShot() {
        guard shotMeter == nil, canShoot else { return }
        substitutionWindow = false
        shotMeter = 0
    }
    public mutating func cancelShot() { shotMeter = nil }
    public mutating func releaseShot() {
        guard let meter = shotMeter else { return }; shotMeter = nil
        shoot(timing:releaseQuality(at:meter))
    }
    public mutating func shoot(timing: Double = 0.65) {
        guard !finished else { return }
        let quality = timing.isFinite ? min(1,max(0,timing)) : 0
        if isHomeFreeThrow { takeFreeThrow(timing: quality); return }
        guard canShoot, let p = possession else { return }
        startShot(p,timing:quality)
    }
    private func pressure(_ p: Int)->Double {
        let player = players[p]
        return players.filter {$0.team != player.team}.map { max(0,1-$0.position.distance(player.position)/80) * (0.65 + $0.defense*0.35/0.65) }.max().map { min(1,$0) } ?? 0
    }
    public static func dunkEligible(distance:Double,stamina:Double,contest:Double,sprinting:Bool) -> Bool {
        sprinting && distance <= 70 && stamina >= 0.35 && contest < 0.8
    }
    public var canDunk: Bool {
        guard arcade, canShoot, freeThrowShooter == nil, let p = possession else { return false }
        return Self.dunkEligible(distance:players[p].position.distance(Team.home.hoop),stamina:players[p].stamina,contest:pressure(p),sprinting:sprinting)
    }
    private mutating func startShot(_ p:Int,timing:Double = 0.65) {
        screen = nil
        substitutionWindow = false
        let player = players[p], hoop = player.team.hoop, distance = player.position.distance(hoop)
        let contest = pressure(p)
        let moveBonus = crossingOver && player.team == .home ? 0.06 : 0.0
        cancelCrossover()
        let three = distance >= 213 || (abs(player.position.y-250) >= 205 && abs(player.position.x-hoop.x) <= 58)
        let base = player.shooting + 0.28 - distance/530 - contest*0.38 + (timing-0.65)*0.35 - (1-player.stamina)*0.20
        let boost = arcade && distance < 310 ? 0.07 + (timing >= 0.99 ? 0.07 : 0) : 0
        let dunk = arcade && player.team == .home && Self.dunkEligible(distance:distance,stamina:player.stamina,contest:contest,sprinting:sprinting)
        let heatBonus = onFire && player.team == .home && distance < 310 ? 0.08 : 0.0
        let chance = dunk ? min(0.98,0.97-contest*0.20) : min(0.97,max(0.02,base+boost+moveBonus+heatBonus))
        lastShotFeedback = timing > 0.88 ? "Excellent release" : timing > 0.55 ? "Good release" : "Poor release"
        if dunk { lastShotFeedback = "Rim attack!" }
        if contest > 0.55 { lastShotFeedback += " • contested" }
        if contest > 0.55 && random() < 0.075, let defender = nearestOpponent(to:p) {
            registerFoul(defender: defender, shooter:p, shots:three ? 3 : 2); return
        }
        let made = random() < chance
        if player.team == .home { attempts += 1 }; playerStats[p].attempts += 1
        players[p].stamina = max(0.15,player.stamina-(dunk ? 0.06 : 0.025))
        flight = Flight(start:player.position,end:hoop,elapsed:0,duration:dunk ? 0.28 : (arcade ? max(0.29,min(0.78,distance/480)) : max(0.42,min(1.05,distance/360))),kind:.shot(p,three ? 3 : 2,made),isDunk:dunk); possession = nil; status = dunk ? "DUNK ATTEMPT!" : (three ? "Three-point attempt" : "Shot attempt")
    }
    private func nearestOpponent(to id:Int)->Int? {
        players.filter {$0.team != players[id].team}.min { $0.position.distance(players[id].position) < $1.position.distance(players[id].position) }?.id
    }
    mutating func registerFoul(defender:Int,shooter:Int,shots:Int) {
        cancelCrossover(); screen = nil
        substitutionWindow = false
        players[defender].fouls += 1; playerStats[defender].fouls += 1
        if players[defender].team == .home { homeFouls += 1 } else { awayFouls += 1 }
        shotMeter = nil; flight = nil; input = .zero
        if shots > 0 {
            freeThrowShooter = shooter; freeThrowsRemaining = shots; freeThrowTimer = 0
            possession = shooter; offenseTeam = players[shooter].team
            let hoop = players[shooter].team.hoop
            players[shooter].position = Vec(hoop.x + (players[shooter].team == .home ? -153 : 153),250)
            ball = players[shooter].position
            if isHomeFreeThrow { selected = shooter }
            status = "Shooting foul • \(shots) free throws"
        } else { status = "Reach-in foul"; shotClock = max(20,shotClock); aiTimer = 0 }
    }
    private mutating func takeFreeThrow(timing:Double) {
        guard let p = freeThrowShooter, freeThrowsRemaining > 0 else { return }
        let team = players[p].team
        let made = random() < min(0.98,max(0.15,0.40+players[p].shooting*0.47+(timing-0.65)*0.33))
        playerStats[p].freeThrowsAttempted += 1; if made { playerStats[p].freeThrowsMade += 1; playerStats[p].points += 1 }
        if team == .home { freeThrowsAttempted += 1; if made { freeThrowsMade += 1 } }
        if made { if team == .home { homeScore += 1 } else { awayScore += 1 } }
        freeThrowsRemaining -= 1; freeThrowTimer = 0; shotMeter = nil
        if freeThrowsRemaining == 0 { restartPossession(team.other) }
        status = made ? "Free throw made" : "Free throw missed"
    }
    public mutating func defend() {
        guard !finished, !timeoutActive, freeThrowShooter == nil, stealCooldown <= 0, let p = possession, players[p].team == .away else { return }
        stealCooldown = arcade ? 0.65 : 0.9
        if players[selected].position.distance(players[p].position) < (arcade ? 55 : 48) {
            let roll = random()
            if roll < (arcade ? 0.49 : 0.40) { steals += 1; playerStats[selected].steals += 1; playerStats[p].turnovers += 1; changePossession(selected,message:"Steal!") }
            else if roll < (arcade ? 0.63 : 0.65) { registerFoul(defender:selected,shooter:p,shots:homeFouls >= 6 ? 2 : 0) }
            else { status = "Steal attempt" }
        } else { status = "Too far to steal" }
    }
    private mutating func move(_ id:Int,toward target:Vec,dt:Double,scale:Double=1) {
        let delta = target-players[id].position, step = min(delta.length,players[id].speed*dt*scale*(0.72+0.28*players[id].stamina))
        players[id].position = (players[id].position+delta.unit*step).bounded()
    }
    public mutating func step(_ raw:Double) {
        guard !finished, !timeoutActive, raw.isFinite, raw > 0 else { return }
        let dt = min(0.05,raw)
        crossoverCooldown = max(0,crossoverCooldown-dt)
        crossoverTime = max(0,crossoverTime-dt)
        if crossoverTime <= 0 { cancelCrossover() }
        substitutionWindow = false
        if let meter = shotMeter { shotMeter = min(1,meter + dt/shotMeterDuration) }
        if freeThrowShooter != nil {
            freeThrowTimer += dt
            if !isHomeFreeThrow && freeThrowTimer >= 1.1 { takeFreeThrow(timing:0.65) }
            return
        }
        if flight == nil { assistTime = max(0,assistTime-dt) }; let elapsed = min(gameClock,dt); gameClock = max(0,gameClock-dt);
        for slot in players.indices { playingSeconds[slot] += elapsed }
        for slot in Array(reserves.keys) { if var depth = reserves[slot] { for i in depth.indices { depth[i].player.stamina = min(1,depth[i].player.stamina+elapsed*0.035) }; reserves[slot] = depth } }; stealCooldown = max(0,stealCooldown-dt); passCooldown = max(0,passCooldown-dt); aiTimer += dt
        if gameClock <= 0 && flight == nil {
            if half == 1 { half = 2; homeFouls = 0; awayFouls = 0; for i in players.indices { players[i].stamina = min(1,players[i].stamina+0.35) }; gameClock = halfLength; restartPossession(.away); status = "Second half" }
            else if homeScore == awayScore { half += 1; gameClock = min(60,halfLength); restartPossession(half%2 == 0 ? .away : .home); status = "Overtime" }
            else { screen = nil; finished = true; status = homeScore > awayScore ? "\(homeName) wins!" : "\(awayName) wins!" }; return
        }
        let offense = offenseTeam
        shotClock = max(0,shotClock-dt)
        if shotClock <= 0 && flight == nil { if offense == .home {turnovers += 1}; if let p = possession { playerStats[p].turnovers += 1 }; restartPossession(offense.other); status = "Shot clock violation"; return }
        advanceScreen(dt)
        let direction = crossingOver ? crossoverDirection : (input.length > 1 ? input.unit : input)
        let running = sprinting && direction.length > 0.2 && players[selected].stamina > 0.25
        let movementBoost = arcade ? 1.12 : 1.0
        let sprintBoost = crossingOver ? 1.85 : (running ? (arcade ? 1.52 : 1.32) : 1)
        players[selected].position = (players[selected].position+direction*players[selected].speed*dt*movementBoost*(0.72+0.28*players[selected].stamina)*sprintBoost).bounded()
        for i in players.indices {
            let drain = i == selected && running ? (arcade ? 0.068 : 0.095) : (i == selected && direction.length > 0.2 ? 0.009 : (arcade ? -0.024 : -0.014))
            let pressureDrain = players[i].team == .home && offense == .away && pressureDefense ? (homeDefense == .fullCourtPress ? 0.052 : 0.032) : 0.0
            players[i].stamina = min(1,max(0.15,players[i].stamina-(drain+pressureDrain)*dt))
        }
        for id in players.indices where id != selected {
            let team = players[id].team
            if let f = flight, case .rebound = f.kind { move(id,toward:f.end,dt:dt,scale:0.82) }
            else if id == possession {
                let hoop = team.hoop, target = Vec(hoop.x+(team == .away ? 1 : -1)*(110+Double(id%5)*8), 250 + sin(aiTimer*1.4)*90)
                move(id,toward:target,dt:dt,scale:0.72)
            } else if team == offense {
                if let action = screen, id == action.screener {
                    switch action.phase {
                    case .approaching: move(id,toward:action.target,dt:dt,scale:0.95)
                    case .planted: move(id,toward:action.target,dt:dt,scale:0.35)
                    case .rolling:
                        let lane = Vec(Team.home.hoop.x-56,250+(action.target.y > 250 ? 42 : -42))
                        move(id,toward:lane,dt:dt,scale:0.95)
                    }
                    continue
                }
                let f = formation(team,attacking:true)[id%5]
                let shift = possession.map { (players[$0].position.x - (team == .home ? 455 : 485))*0.20 } ?? 0
                move(id,toward:Vec(f.x+shift,f.y+sin(aiTimer+Double(id))*16),dt:dt,scale:0.57)
            } else {
                if let target = defensiveTarget(for:id) {
                    var scale = team == .home && pressureDefense ? (homeDefense == .fullCourtPress ? 0.92 : 0.83) : 0.67
                    if let action = screen, action.phase == .planted, team == .away,
                       id%5 == action.handler%5,
                       players[id].position.distance(players[action.screener].position) < 65 {
                        scale *= 0.35
                    }
                    if crossingOver && id == crossoverDefender { scale *= 0.25 }
                    move(id,toward:target,dt:dt,scale:scale)
                }
            }
        }
        // Resolve overlapping player bodies without moving anyone outside the court.
        for i in players.indices { for j in (i+1)..<players.count {
            let delta = players[j].position-players[i].position, d = delta.length
            if d < 32 {
                let normal = d > 0.001 ? delta.unit : Vec(1,0)
                let correction = normal*((32-d)*0.5)
                players[i].position = (players[i].position-correction).bounded()
                players[j].position = (players[j].position+correction).bounded()
            }
        }}
        if var f = flight {
            f.elapsed += dt; let progress = min(1,f.elapsed/f.duration)
            if case .pass(let receiver) = f.kind {
                f.end = players[receiver].position
            }
            ball = f.start+(f.end-f.start)*progress
            if case .pass(let receiver) = f.kind, progress > 0.18, progress < 0.94,
               let interceptor = players.filter({$0.team != players[receiver].team && $0.position.distance(ball) < 20}).min(by:{$0.position.distance(ball) < $1.position.distance(ball)}), random() < dt*3.5 {
                if offense == .home { turnovers += 1 } else { steals += 1 }; if let passer = pendingPasser { playerStats[passer].turnovers += 1 }; playerStats[interceptor.id].steals += 1; pendingPasser = nil
                changePossession(interceptor.id,message:"Pass intercepted!"); return
            }
            if progress >= 1 {
                flight = nil
                switch f.kind {
                case .pass(let id): changePossession(id,message:"Pass complete"); lastPasser = pendingPasser; assistReceiver = id; assistTime = 4; pendingPasser = nil
                case .rebound(let shootingTeam):
                    let id = players.min { $0.position.distance(ball) < $1.position.distance(ball) }!.id
                    playerStats[id].rebounds += 1; lastPasser = nil; assistReceiver = nil; assistTime = 0
                    changePossession(id,message:players[id].team == shootingTeam ? "Offensive rebound" : "Defensive rebound")
                    shotClock = players[id].team == shootingTeam ? 20 : 30
                case .shot(let shooter,let points,let made):
                    let team = players[shooter].team
                    if made {
                        playerStats[shooter].points += points; playerStats[shooter].makes += 1
                        if assistTime > 0, assistReceiver == shooter, let passer = lastPasser, passer != shooter { playerStats[passer].assists += 1 }
                        if team == .home {homeScore += points; makes += 1; if f.isDunk { homeDunks += 1 }; if arcade { homeHotStreak += 1 }} else {awayScore += points}
                        restartPossession(team.other); status = f.isDunk ? "SLAM DUNK! +2" : (team == .home && onFire ? "ON FIRE! +\(points)" : "\(teamName(team)) +\(points)")
                    } else {
                        if team == .home { homeHotStreak = 0 }
                        let landing = (team.hoop+Vec(team == .home ? -65 : 65,(random()-0.5)*100)).bounded()
                        flight = Flight(start:ball,end:landing,elapsed:0,duration:0.3,kind:.rebound(team)); status = "Missed shot"
                    }
                }
            } else { flight = f }
        } else if let p = possession {
            ball = players[p].position + Vec(9,0)
            if players[p].team == .away || (lockedPlayer != nil && p != selected) {
                let team = players[p].team
                let distance = players[p].position.distance(team.hoop)
                let trapped = team == .away && pressTrapActive
                trapTimer = trapped ? trapTimer+dt : 0
                if trapped && trapTimer >= 0.9 {
                    trapTimer = 0
                    if random() < 0.16, let defender = nearestOpponent(to:p) {
                        steals += 1; playerStats[defender].steals += 1; playerStats[p].turnovers += 1
                        changePossession(defender,message:"Press trap turnover!"); return
                    }
                }
                let backcourt = team == .away && homeDefense == .fullCourtPress && players[p].position.x > 470
                if (!backcourt && ((distance < 180 && pressure(p) < 0.7 && aiTimer > (arcade ? 1.7 : 2.3)) || aiTimer > (arcade ? 5.5 : 8))) || shotClock < 1.5 { startShot(p,timing:0.55+random()*0.35) }
                else if (aiTimer > 3.2 || (trapped && aiTimer > 0.8)) && passCooldown <= 0 {
                    let candidates = players.filter {$0.team == team && $0.id != p}
                    if let target = candidates.max(by: { a,b in
                        (a.shooting-pressure(a.id)*0.65-a.position.distance(team.hoop)/650) < (b.shooting-pressure(b.id)*0.65-b.position.distance(team.hoop)/650)
                    }) { passCooldown = 4; startPass(p,target.id) }
                }
            } else if !crossingOver && aiTimer > 1.0 && players.filter({$0.team == .away}).contains(where:{$0.position.distance(players[p].position) < 24}) {
                aiTimer = 0
                if random() < 0.12, let nearest = players.filter({$0.team == .away}).min(by:{$0.position.distance(players[p].position) < $1.position.distance(players[p].position)}) { turnovers += 1; playerStats[p].turnovers += 1; playerStats[nearest.id].steals += 1; changePossession(nearest.id,message:"Turnover") }
            }
        }
    }
}

/// Snapshot comparison for presentation cues; independent of the renderer and RNG.
public enum MatchCue: String, Hashable { case score, whistle, horn, turnover }
public struct MatchPresentation: Equatable {
    public var score: Int, fouls: Int, half: Int, turnovers: Int, finished: Bool
    public init(score: Int = 0, fouls: Int = 0, half: Int = 1, turnovers: Int = 0, finished: Bool = false) {
        self.score = score; self.fouls = fouls; self.half = half; self.turnovers = turnovers; self.finished = finished
    }
    public init(_ game: Game) { self.init(score: game.homeScore + game.awayScore, fouls: game.homeFouls + game.awayFouls, half: game.half, turnovers: game.turnovers + game.steals, finished: game.finished) }
    public func cues(since old: Self) -> [MatchCue] {
        var result: [MatchCue] = []
        if score > old.score { result.append(.score) }
        if half == old.half && fouls > old.fouls { result.append(.whistle) }
        if half > old.half || (finished && !old.finished) { result.append(.horn) }
        if turnovers > old.turnovers { result.append(.turnover) }
        return result
    }
}
