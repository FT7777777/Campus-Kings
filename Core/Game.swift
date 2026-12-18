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
/// Screen-relative movement for the vertical phone court; physics stays in world coordinates.
public enum CourtOrientation {
    public static func worldInput(_ screen:Vec,portrait:Bool) -> Vec {
        portrait ? Vec(screen.y,-screen.x) : screen
    }
}
/// Thumb-relative movement with a dead zone and sprint hysteresis.
/// Keeps the action targets at least 44 points while adapting the movement pad
/// to the available portrait width and reserving space for the safe margins.
public enum PhoneControlLayout {
    /// A short touch follows current movement; longer swipes use the thumb's direction.
    public static func swipeAim(_ drag:Vec) -> Vec? {
        guard drag.x.isFinite, drag.y.isFinite, drag.length.isFinite, drag.length > 12 else { return nil }
        return drag.unit
    }

    public static func joystickDiameter(availableWidth:Double) -> Double {
        guard availableWidth.isFinite else { return 100 }
        // Two 64-point actions, one 44-point action, two 5-point gaps,
        // an 8-point cluster gap, 8 points of cluster padding, 20 outer points.
        return min(112,max(80,availableWidth-218))
    }
}
public enum ShotTiming {
    public static let target = 0.68
    public static let perfectHalfWidth = 0.045
    public static func isPerfect(_ meter:Double) -> Bool {
        meter.isFinite && abs(meter-target) <= perfectHalfWidth
    }
    public static func quality(_ meter:Double) -> Double {
        guard meter.isFinite else { return 0 }
        return max(0,1-abs(meter-target)/0.45)
    }
    public static func cue(_ meter:Double) -> String {
        guard meter.isFinite else { return "HOLD" }
        if isPerfect(meter) { return "RELEASE!" }
        return meter < target ? "HOLD" : "LATE"
    }
}
public enum ThumbControl {
    public static func movement(_ drag:Vec,radius:Double,wasSprinting:Bool) -> (input:Vec,sprint:Bool) {
        guard drag.x.isFinite, drag.y.isFinite, radius.isFinite, radius > 0 else { return (.zero,false) }
        let distance = drag.length
        guard distance.isFinite, distance > radius*0.12 else { return (.zero,false) }
        let magnitude = min(1,(distance/radius-0.12)/0.88)
        let threshold = wasSprinting ? 0.86 : 1.08
        return (drag.unit*magnitude,distance/radius >= threshold)
    }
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
public enum OffensivePlaybook: String, CaseIterable, Codable {
    case balanced = "Balanced", spread = "Five-out spacing", highLow = "High-low offense"
}
public enum DefensivePlaybook: String, CaseIterable, Codable {
    case man = "Man-to-man", zone = "2-3 zone", pressure = "Ball pressure", fullCourtPress = "Full-court press"
}
public enum ScreenPhase: String, Equatable {
    case approaching = "Setting screen", planted = "Screen set", rolling = "Rolling to basket"
}
public enum ShotFinish: String, Equatable {
    case jumpShot = "Jump shot", layup = "Layup", dunk = "Dunk", alleyOop = "Alley-oop"
    public var isDunk: Bool { self == .dunk || self == .alleyOop }
    public static func choose(distance:Double,timing:Double,stamina:Double,contest:Double) -> Self {
        guard distance.isFinite, timing.isFinite, stamina.isFinite, contest.isFinite,
              distance >= 0, distance <= 105 else { return .jumpShot }
        if distance <= 72 && timing >= 0.78 && stamina >= 0.42 && contest <= 0.6 { return .dunk }
        return .layup
    }
}
/// Men's college-inspired arcade bonus: seventh through ninth team foul is
/// one-and-one, tenth and later is two shots. Shooting fouls are separate.
public enum FoulBonus: Equatable {
    case none, oneAndOne, double
    public static func forFouls(_ fouls:Int) -> Self {
        fouls >= 10 ? .double : fouls >= 7 ? .oneAndOne : .none
    }
}
/// Tracks team control rather than the selected player. The 12-point buffer
/// around midcourt keeps tiny collision corrections from causing whistles.
struct BackcourtTracker {
    enum Violation: String { case overAndBack = "Backcourt violation", tenSeconds = "10-second violation" }
    private(set) var established = false
    private var elapsed = 0.0
    mutating func reset() { established = false; elapsed = 0 }
    mutating func observe(team:Team,x:Double,dt:Double) -> Violation? {
        let forward = (x-470)*(team == .home ? 1 : -1)
        if forward >= 12 { established = true; elapsed = 0 }
        if established { return forward <= -12 ? .overAndBack : nil }
        elapsed += max(0,dt)
        return elapsed >= 10 ? .tenSeconds : nil
    }
}
public enum RefereeCall: String, Equatable {
    case shootingFoul = "SHOOTING FOUL"
    case reachIn = "REACH-IN FOUL"
    case bonus = "BONUS • ONE-AND-ONE"
    case doubleBonus = "DOUBLE BONUS"
    case clockStop = "CLOCK-STOP FOUL"
    case shotClock = "SHOT CLOCK VIOLATION"
    case backcourt = "BACKCOURT VIOLATION"
    case tenSeconds = "10-SECOND VIOLATION"
    case outOfBounds = "OUT OF BOUNDS"
    case timeout = "TEAM TIMEOUT"
}
public struct Game {
    public private(set) var refereeCall: RefereeCall? = nil
    public private(set) var refereeCallSequence = 0
    private mutating func announce(_ call:RefereeCall) {
        refereeCall = call; refereeCallSequence += 1
    }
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
    public private(set) var awayTimeoutsRemaining = 4
    public private(set) var timeoutActive = false
    private var inboundDelay = 0.0
    public var inboundActive: Bool { inboundDelay > 0 }
    /// Player-center boundary with a small buffer outside the movement clamp.
    /// Only a deliberate dribble out of play triggers a whistle.
    static func crossedBoundary(_ proposed:Vec) -> Bool {
        proposed.x.isFinite && proposed.y.isFinite &&
        (proposed.x < 18 || proposed.x > 922 || proposed.y < 18 || proposed.y > 482)
    }
    @discardableResult mutating func registerOutOfBounds(handler:Int) -> Bool {
        guard !finished, !timeoutActive, !inboundActive, freeThrowShooter == nil,
              flight == nil, possession == handler, players.indices.contains(handler) else { return false }
        let team = players[handler].team
        if team == .home { turnovers += 1 }
        playerStats[handler].turnovers += 1
        restartPossession(team.other)
        inboundDelay = 0.65
        status = "Out of bounds • " + teamName(team.other) + " inbound"
        announce(.outOfBounds)
        return true
    }
    public private(set) var timeoutTeam: Team? = nil
    private var opponentTimeoutTime = 0.0
    public var opponentTimeoutSecondsRemaining: Int? {
        timeoutTeam == .away ? max(1, Int(ceil(opponentTimeoutTime))) : nil
    }
    private var lastOpponentTimeoutClock = Double.infinity
    private var lastIntentionalFoulClock = Double.infinity
    /// Arcade coaching policy: use short stoppages in close, late situations.
    static func shouldUseOpponentTimeout(half:Int,seconds:Double,deficit:Int) -> Bool {
        half >= 2 && seconds > 3 && seconds <= 25 && (1...8).contains(deficit)
    }
    static func shouldFoulLate(half:Int,seconds:Double,deficit:Int,shotClock:Double) -> Bool {
        half >= 2 && seconds > 0.5 && seconds <= 18 && (1...6).contains(deficit) && shotClock >= seconds
    }
    public var canCallTimeout: Bool {
        guard !finished, !timeoutActive, !inboundActive, lockedPlayer == nil, homeTimeoutsRemaining > 0,
              gameClock > 0, shotClock > 0, flight == nil, freeThrowShooter == nil,
              shotMeter == nil, let p = possession else { return false }
        return players[p].team == .home
    }
    /// A charged coaching stoppage, not the ordinary pause menu.
    @discardableResult public mutating func callTimeout() -> Bool {
        guard canCallTimeout else { return false }
        homeTimeoutsRemaining -= 1
        beginTimeout(team:.home)
        return true
    }
    @discardableResult mutating func callOpponentTimeout() -> Bool {
        guard !finished, !timeoutActive, !inboundActive, awayTimeoutsRemaining > 0, gameClock > 0, shotClock > 0, flight == nil, freeThrowShooter == nil, shotMeter == nil, let p = possession, players[p].team == .away else { return false }
        awayTimeoutsRemaining -= 1
        lastOpponentTimeoutClock = gameClock
        opponentTimeoutTime = 1.8
        beginTimeout(team:.away)
        return true
    }
    private mutating func beginTimeout(team:Team) {
        timeoutActive = true; timeoutTeam = team
        screen = nil; trapTimer = 0
        input = .zero; sprinting = false; guarding = false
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
        status = "Timeout • " + teamName(team)
        announce(.timeout)
    }
    @discardableResult public mutating func endTimeout() -> Bool {
        guard timeoutActive else { return false }
        let team = timeoutTeam ?? offenseTeam
        timeoutActive = false; timeoutTeam = nil; opponentTimeoutTime = 0
        input = .zero; sprinting = false; guarding = false
        substitutionWindow = true
        status = teamName(team) + " ball"
        return true
    }
    /// Resume ordinary play, ending only the timeout called by the player.
    /// A timed opponent timeout resumes its own countdown after an interruption.
    public mutating func resumeAfterPause() {
        if timeoutTeam == .home { _ = endTimeout() }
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
        var total = PlayerBox()
        for slot in players.indices where players[slot].team == team {
            total.add(playerStats[slot])
            for reserve in reserves[slot] ?? [] { total.add(reserve.stats) }
        }
        return total
    }
    public var achievementSnapshot: MatchAchievementSnapshot {
        MatchAchievementSnapshot(stats:teamTotals(for:.home),dunks:homeDunks,lobs:homeAlleyOops,
            heat:shootingHeat.map(\.streak).max() ?? 0,buzzers:homeBuzzerBeaters,
            victory:finished && homeScore > awayScore)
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
    private var lobReceiver: Int? = nil
    public private(set) var homeAlleyOops = 0
    public var alleyOopTarget: Int? {
        guard lockedPlayer == nil, canPass, let passer = possession, passer == selected,
              shotClock > 2, gameClock > 1 else { return nil }
        return players.filter { p in
            p.team == .home && p.id != passer && p.stamina >= 0.42 && p.fouls < 5
                && p.position.distance(Team.home.hoop) <= 155
                && p.position.distance(players[passer].position) >= 55
                && p.position.distance(players[passer].position) <= 420
        }.min { a,b in
            let da = a.position.distance(Team.home.hoop) + pressure(a.id)*70
            let db = b.position.distance(Team.home.hoop) + pressure(b.id)*70
            return da == db ? a.id < b.id : da < db
        }?.id
    }
    public var canAlleyOop: Bool { alleyOopTarget != nil }
    @discardableResult public mutating func alleyOop() -> Bool {
        guard let target = alleyOopTarget, let passer = possession else { return false }
        startPass(passer,target)
        lobReceiver = target
        if var f = flight {
            // Give the receiver time to cut through the lane before the catch.
            f.duration = max(0.72,min(0.95,f.start.distance(f.end)/400))
            flight = f
        }
        status = "Alley-oop lob!"
        return true
    }
    public var canShoot: Bool { !finished && !timeoutActive && !inboundActive && (isHomeFreeThrow || (freeThrowShooter == nil && flight == nil && possession.map { players[$0].team == .home && (lockedPlayer == nil || $0 == lockedPlayer) } == true)) }
    public var canPass: Bool { !finished && !timeoutActive && !inboundActive && freeThrowShooter == nil && shotMeter == nil && flight == nil && possession.map { players[$0].team == .home } == true }
    public var isPlayerLocked: Bool { lockedPlayer != nil }
    public private(set) var homeScore = 0, awayScore = 0
    public private(set) var half = 1
    public private(set) var gameClock: Double
    public private(set) var shotClock = 30.0
    public private(set) var status = "Northbridge ball"
    public private(set) var finished = false
    public private(set) var attempts = 0, makes = 0, turnovers = 0
    public var input = Vec.zero
    public var sprinting = false
    public private(set) var guarding = false
    public var canGuard: Bool {
        !finished && !timeoutActive && !inboundActive && freeThrowShooter == nil && possession.map { players[$0].team == .away } == true
    }
    public var canSteal: Bool {
        canGuard && stealCooldown <= 0 && possession.map { players[selected].position.distance(players[$0].position) < 48 } == true
    }
    public mutating func setGuard(_ enabled:Bool) {
        guarding = enabled && canGuard
    }
    public mutating func toggleGuard() { setGuard(!guarding) }
    /// Help the player stay between the ball and the defending basket.
    /// A manual joystick input always overrides this optional assistance.
    public static func guardDirection(defender:Vec,handler:Vec,hoop:Vec) -> Vec {
        let target = (handler+(hoop-handler).unit*38).bounded()
        let delta = target-defender
        guard delta.length.isFinite, delta.length > 5 else { return .zero }
        return delta.unit*min(0.88,delta.length/42)
    }
    public private(set) var crossoverTime = 0.0
    public private(set) var crossoverCooldown = 0.0
    private var crossoverDirection = Vec.zero
    public private(set) var spinning = false
    public var prefersSpin: Bool { Self.spinDirection(input) }
    public static func spinDirection(_ direction:Vec) -> Bool {
        direction.x.isFinite && direction.y.isFinite && abs(direction.y) > 0.65 && abs(direction.y) > abs(direction.x)
    }
    public private(set) var fakeTime = 0.0
    public private(set) var fakeCooldown = 0.0
    public private(set) var fooledDefender: Int? = nil
    public var canPumpFake: Bool {
        canShoot && !isHomeFreeThrow && shotMeter == nil && fakeCooldown <= 0
    }
    @discardableResult public mutating func pumpFake() -> Bool {
        guard canPumpFake, let shooter = possession else { return false }
        fakeCooldown = 1.6
        fakeTime = 0.85
        crossoverTime = 0; spinning = false
        substitutionWindow = false
        if let defender = nearestOpponent(to:shooter),
           players[defender].position.distance(players[shooter].position) <= 82 {
            fooledDefender = defender
            status = "Defender bites!"
        } else {
            fooledDefender = nil
            status = "Pump fake"
        }
        return true
    }
    private mutating func clearFake() { fakeTime = 0; fooledDefender = nil }
    public var canSpinMove: Bool { canCrossover && players[selected].stamina >= 0.40 }
    public func willSpin(aim:Vec? = nil) -> Bool { canSpinMove && Self.spinDirection(aim ?? input) }

    /// Run the same directional choice used by the on-court control preview.
    @discardableResult public mutating func performDribbleMove(aim:Vec? = nil) -> Bool {
        if willSpin(aim:aim) && spinMove(aim:aim) { return true }
        return crossover(aim:aim)
    }

    @discardableResult public mutating func spinMove(aim:Vec? = nil) -> Bool {
        guard canSpinMove else { return false }
        let direction = aim ?? input
        let side = direction.y.isFinite && direction.y < 0 ? -1.0 : 1.0
        crossoverDirection = (Vec(0.8,side*0.75)).unit
        crossoverTime = 0.40; crossoverCooldown = 1.7; spinning = true
        players[selected].stamina = max(0.15,players[selected].stamina-0.16)
        substitutionWindow = false
        status = "Spin move!"
        return true
    }
    public var canCrossover: Bool {
        !finished && !timeoutActive && !inboundActive && freeThrowShooter == nil && flight == nil &&
        shotMeter == nil && possession == selected && players[selected].team == .home &&
        crossoverCooldown <= 0 && players[selected].stamina >= 0.30
    }
    /// Brief directional burst. No teleport, invulnerability or guaranteed basket.
    @discardableResult public mutating func crossover(aim:Vec? = nil) -> Bool {
        guard canCrossover else { return false }
        let requested = aim ?? input
        let direction = requested.x.isFinite && requested.y.isFinite && requested.length > 0.15 ? requested.unit : (Team.home.hoop-players[selected].position).unit
        guard direction.length > 0 else { return false }
        crossoverDirection = direction
        spinning = false
        crossoverTime = 0.32
        crossoverCooldown = 1.5
        players[selected].stamina = max(0.15,players[selected].stamina-0.12)
        substitutionWindow = false
        status = "Crossover!"
        return true
    }
    public private(set) var shotMeter: Double? = nil
    public private(set) var homeFouls = 0, awayFouls = 0, freeThrowsMade = 0, freeThrowsAttempted = 0, steals = 0
    public private(set) var lastShotFeedback = ""
    public private(set) var homeDunks = 0
    private var shootingHeat = Array(repeating: ShootingHeat(), count: 10)
    public var selectedHeat: ShootingHeat { shootingHeat[selected] }
    public private(set) var buzzerBeaters = 0
    public private(set) var homeBuzzerBeaters = 0
    public private(set) var lastBuzzerTeam: Team? = nil
    public private(set) var lastBuzzerPeriod: Int? = nil
    public var dunkingPlayer: Int? {
        guard let flight, case .shot(let shooter, _, _, let finish) = flight.kind, finish.isDunk else { return nil }
        return shooter
    }
    public var closeRangeShot: Bool {
        guard canShoot, !isHomeFreeThrow, let p = possession else { return false }
        return players[p].position.distance(players[p].team.hoop) <= 105
    }
    public var dunkLift: Double {
        guard dunkingPlayer != nil, let flight else { return 0 }
        let t = min(1,max(0,flight.elapsed/flight.duration))
        return 26 * 4 * t * (1-t)
    }
    public private(set) var freeThrowsRemaining = 0
    public private(set) var freeThrowShooter: Int? = nil
    public var isHomeFreeThrow: Bool { freeThrowShooter.map { players[$0].team == .home && (lockedPlayer == nil || $0 == lockedPlayer) } ?? false }
    public private(set) var oneAndOnePending = false
    private var freeThrowTimer = 0.0
    private var backcourt = BackcourtTracker()
    private var passCooldown = 0.0
    private var offenseTeam: Team = .home
    public var attackingTeam: Team { offenseTeam }
    private let halfLength: Double
    public let scenario: ArcadeScenario?
    public let homeName: String, awayName: String
    private func teamName(_ team: Team) -> String { team == .home ? homeName : awayName }
    private var rng: UInt64
    private var aiTimer = 0.0, stealCooldown = 0.0
    /// Visual height; lobs additionally use their arc to determine interception eligibility.
    public var ballHeight: Double {
        guard let flight else { return 0 }
        let t = min(1, max(0, flight.elapsed / flight.duration))
        let arc = 4 * t * (1-t)
        switch flight.kind {
        case .shot(_, _, _, let finish): return (finish.isDunk ? 26 : finish == .layup ? 36 : 50) * arc
        case .pass: return (lobReceiver == nil ? 9 : 42) * arc
        case .rebound: return 15 * arc
        }
    }
    private var flight: Flight?
    private struct Flight { var start: Vec, end: Vec, elapsed: Double, duration: Double; var kind: Kind }
    private enum Kind { case pass(Int), shot(Int, Int, Bool, ShotFinish), rebound(Team) }
    public init(seed: UInt64 = 42, halfLength: Double = 120, home: School? = nil, away: School? = nil, homeLineup: [String:String] = [:], awayLineup: [String:String] = [:], lockedPlayer: Int? = nil, difficulty: Difficulty = .standard, scenario: ArcadeScenario? = nil) {
        self.scenario = lockedPlayer == nil ? scenario : nil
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
        if let scenario = self.scenario {
            half = 2
            gameClock = scenario.seconds
            shotClock = min(30,scenario.seconds)
            homeScore = scenario.homeScore; awayScore = scenario.awayScore
            if scenario == .lastShot {
                players[0].position = Vec(655,250)
                players[5].position = Vec(755,250)
                ball = players[0].position
            }
            status = "Final possession • \(homeName) ball"
        }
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
        shootingHeat[slot] = ShootingHeat()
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
        screen = nil; trapTimer = 0; crossoverTime = 0; spinning = false; lobReceiver = nil; clearFake()
        backcourt.reset(); oneAndOnePending = false
        let start = team.rawValue*5
        for t in Team.allCases { let f = formation(t,attacking:t == team); for i in 0..<5 { players[t.rawValue*5+i].position = f[i] } }
        if team == .away && homeDefense == .fullCourtPress {
            let inbound = [Vec(820,100),Vec(730,60),Vec(730,365),Vec(570,175),Vec(570,390)]
            for i in 0..<5 {
                players[5+i].position = inbound[i]
                players[i].position = (inbound[i]+Vec(-48,0)).bounded()
            }
        }
        guarding = false; offenseTeam = team; shotMeter = nil; freeThrowShooter = nil; freeThrowsRemaining = 0; sprinting = false; passCooldown = 0; possession = start; ball = players[start].position; selected = lockedPlayer ?? 0; flight = nil; lastPasser = nil; assistReceiver = nil; pendingPasser = nil; assistTime = 0; shotClock = 30; aiTimer = 0; input = .zero
        substitutionWindow = true
        let manuallyChanged = applyQueuedSubstitutions()
        rotateAtStoppage(excluding:manuallyChanged)
        status = "\(teamName(team)) ball"
    }
    private mutating func changePossession(_ id: Int, message: String) {
        screen = nil
        substitutionWindow = false
        let oldTeam = offenseTeam
        crossoverTime = 0; spinning = false; trapTimer = 0; lobReceiver = nil; clearFake()
        offenseTeam = players[id].team
        if offenseTeam != .away { guarding = false }
        shotMeter = nil
        possession = id; ball = players[id].position; flight = nil
        if oldTeam != players[id].team { shotClock = 30; backcourt.reset() }
        if oldTeam != players[id].team { lastPasser = nil; assistReceiver = nil; assistTime = 0 }
        if players[id].team == .home && lockedPlayer == nil { selected = id }
        aiTimer = 0; status = message
    }
    public var canSwitchPlayer: Bool {
        lockedPlayer == nil && !finished && !timeoutActive && !inboundActive && freeThrowShooter == nil && offenseTeam == .away
    }
    public func defensiveSwitchTarget(aim:Vec? = nil) -> Int? {
        guard canSwitchPlayer else { return nil }
        let target = possession.map { players[$0].position } ?? ball
        let origin = players[selected].position
        let candidates = players.filter { $0.team == .home && $0.id != selected }
        if let aim, aim.x.isFinite, aim.y.isFinite, aim.length > 0.15 {
            let direction = aim.unit
            func score(_ player:Player) -> Double {
                let offset = player.position-origin
                return (offset.unit.x*direction.x+offset.unit.y*direction.y)*3-offset.length/1500
            }
            return candidates.max { score($0) < score($1) }?.id
        }
        return candidates.min { $0.position.distance(target) < $1.position.distance(target) }?.id
    }
    public mutating func switchPlayer(aim:Vec? = nil) {
        guard let next = defensiveSwitchTarget(aim:aim) else { return }
        selected = next
        guarding = false
    }
    /// Distance of the nearest defender to the finite passing segment.
    public static func passingLaneClearance(from origin:Vec,to target:Vec,defenders:[Vec]) -> Double {
        let delta = target-origin
        let lengthSquared = delta.x*delta.x+delta.y*delta.y
        guard lengthSquared.isFinite, lengthSquared > 0 else { return 0 }
        return defenders.map { defender -> Double in
            let offset = defender-origin
            let fraction = min(1,max(0,(offset.x*delta.x+offset.y*delta.y)/lengthSquared))
            return defender.distance(origin+delta*fraction)
        }.min() ?? 100
    }
    public func passLaneClearance(to target:Int) -> Double? {
        guard canPass, let p = possession, players.indices.contains(target), target != p, players[target].team == .home else { return nil }
        return Self.passingLaneClearance(from:players[p].position,to:players[target].position,defenders:players.filter { $0.team == .away }.map { $0.position })
    }
    /// Preview and execution use the same target selection.
    /// A tap favors open passing lanes; directional swipes prioritize aim.
    public func passTarget(aim:Vec? = nil) -> Int? {
        guard canPass, let p = possession else { return nil }
        if let lockedPlayer, p != lockedPlayer { return lockedPlayer }
        let origin = players[p].position
        let requested = aim ?? input
        let directed = requested.x.isFinite && requested.y.isFinite && requested.length > 0.15
        let direction = directed ? requested.unit : (Team.home.hoop-origin).unit
        let candidates = players.filter { $0.team == .home && $0.id != p }
        let opponents = players.filter { $0.team == .away }
        func score(_ receiver:Player) -> Double {
            let delta = receiver.position-origin
            let distance = delta.length
            let dot = delta.unit.x*direction.x+delta.unit.y*direction.y
            let openness = min(1,(opponents.map { $0.position.distance(receiver.position) }.min() ?? 100)/100)
            let lane = Self.passingLaneClearance(from:origin,to:receiver.position,defenders:opponents.map { $0.position })
            let safety = min(1,lane/60)
            return dot*(directed ? 3.0 : 0.7)+openness*(directed ? 0.20 : 0.9)+safety*(directed ? 0.18 : 0.8)-distance/1400
        }
        return candidates.max { a,b in
            let lhs = score(a), rhs = score(b)
            return lhs == rhs ? a.id > b.id : lhs < rhs
        }?.id
    }
    public mutating func pass(aim:Vec? = nil) {
        guard let p = possession, let target = passTarget(aim:aim) else { return }
        startPass(p,target)
    }
    /// Shared scoring-line geometry for the shot preview and actual shot.
    public static func fieldGoalPoints(at position:Vec,for team:Team) -> Int {
        let hoop = team.hoop
        return position.distance(hoop) >= 213 || (abs(position.y-250) >= 205 && abs(position.x-hoop.x) <= 58) ? 3 : 2
    }
    public var availableShotPoints: Int? {
        guard canShoot else { return nil }
        if isHomeFreeThrow { return 1 }
        guard let p = possession else { return nil }
        return Self.fieldGoalPoints(at:players[p].position,for:players[p].team)
    }
    public var shotOpenness: String {
        guard canShoot, let p = possession else { return "" }
        if isHomeFreeThrow { return "FREE THROW" }
        let contest = pressure(p)
        return contest < 0.25 ? "OPEN" : contest < 0.55 ? "LIGHT PRESSURE" : "CONTESTED"
    }
    private mutating func startPass(_ from:Int,_ to:Int) {
        crossoverTime = 0; spinning = false; lobReceiver = nil; clearFake()
        if screen?.phase != .rolling || screen?.screener != to { screen = nil }
        substitutionWindow = false
        pendingPasser = from; lastPasser = nil; assistReceiver = nil; assistTime = 0
        let a = players[from].position, b = players[to].position
        flight = Flight(start:a,end:b,elapsed:0,duration:max(0.16,a.distance(b)/650),kind:.pass(to)); possession = nil; status = "Pass"
    }
    public mutating func beginShot() {
        guard shotMeter == nil, canShoot else { return }
        substitutionWindow = false
        lastShotFeedback = ""
        shotMeter = 0
    }
    public mutating func cancelShot() { shotMeter = nil }

    /// A system interruption or pause releases the controls without taking a shot.
    public mutating func releaseControlInputs() {
        input = .zero
        sprinting = false
        guarding = false
        cancelShot()
    }
    public mutating func releaseShot(quickTap:Bool = false) {
        guard let meter = shotMeter else { return }; shotMeter = nil
        if meter < 0.15 && !isHomeFreeThrow {
            if quickTap { shoot(timing:0.65) } else { _ = pumpFake() }
            return
        }
        if meter < 0.15 && quickTap { shoot(timing:0.65); return }
        shoot(timing: ShotTiming.quality(meter))
    }
    public mutating func shoot(timing: Double = 0.65) {
        guard !finished else { return }
        let quality = timing.isFinite ? min(1,max(0,timing)) : 0
        if isHomeFreeThrow { takeFreeThrow(timing: quality); return }
        guard canShoot, let p = possession else { return }
        startShot(p,timing:quality)
    }
    /// Return the defender actually causing the most pressure so a shooting
    /// foul is charged to that defender, not to one the shooter already faked out.
    static func shotContest(shooter:Player,players:[Player],fooledDefender:Int?) -> (pressure:Double,defender:Int?) {
        var strongest = 0.0
        var defenderID: Int?
        for defender in players where defender.team != shooter.team {
            let hesitation = defender.id == fooledDefender ? 0.35 : 1.0
            let pressure = max(0,1-defender.position.distance(shooter.position)/80) * (0.65 + defender.defense*0.35/0.65) * hesitation
            if pressure > strongest || (pressure == strongest && pressure > 0 && defender.id < (defenderID ?? Int.max)) {
                strongest = pressure
                defenderID = defender.id
            }
        }
        return (min(1,strongest),defenderID)
    }
    private func shotContest(_ p:Int) -> (pressure:Double,defender:Int?) {
        let player = players[p]
        return Self.shotContest(shooter:player,players:players,fooledDefender:player.team == .home && fakeTime > 0 ? fooledDefender : nil)
    }
    private func pressure(_ p:Int) -> Double { shotContest(p).pressure }
    /// Contact is more likely on tightly contested close-range finishes,
    /// without punishing ordinary open shots or passive defense.
    public static func shootingFoulChance(contest:Double,distance:Double) -> Double {
        guard contest.isFinite, distance.isFinite, distance >= 0, contest > 0.55 else { return 0 }
        let pressure = min(1,contest)
        let closeContact = distance <= 105 ? 0.025 : 0
        return min(0.14,0.055+(pressure-0.55)*0.09+closeContact)
    }
    private mutating func startShot(_ p:Int,timing:Double = 0.65, alleyOop:Bool = false) {
        screen = nil
        substitutionWindow = false
        crossoverTime = 0; spinning = false
        let player = players[p], hoop = player.team.hoop, distance = player.position.distance(hoop)
        let (contest, contestingDefender) = shotContest(p)
        clearFake()
        let three = Self.fieldGoalPoints(at:player.position,for:player.team) == 3
        let finish: ShotFinish = alleyOop ? .alleyOop : player.team == .home && p == selected
            ? ShotFinish.choose(distance:distance,timing:timing,stamina:player.stamina,contest:contest) : .jumpShot
        let finishBonus: Double = finish.isDunk ? 0.14 : finish == .layup ? 0.06 : 0
        let arcadeBonus = player.team == .home && p == selected ? Self.arcadeReleaseBonus(timing:timing,contest:contest) : 0
        let heatBonus = player.team == .home && p == selected ? shootingHeat[p].bonus(timing:timing,contest:contest) : 0
        let chance = min(0.97,max(0.02,player.shooting + 0.28 - distance/530 - contest*0.38 + (timing-0.65)*0.35 - (1-player.stamina)*0.20 + arcadeBonus + finishBonus + heatBonus))
        if player.team == .home {
            lastShotFeedback = timing > 0.88 ? "Excellent release" : timing > 0.55 ? "Good release" : "Poor release"
            if contest > 0.55 { lastShotFeedback += " • contested" }
            else if arcadeBonus > 0 { lastShotFeedback = "Excellent release • perfect open shot" }
        } else { lastShotFeedback = "" }
        if contest > 0.55 && random() < Self.shootingFoulChance(contest:contest,distance:distance), let defender = contestingDefender {
            registerFoul(defender: defender, shooter:p, shots:three ? 3 : 2); return
        }
        let made = random() < chance
        if player.team == .home {
            if finish != .jumpShot { lastShotFeedback += " • " + finish.rawValue }
            if heatBonus > 0 { lastShotFeedback += " • On fire" }
        }
        if player.team == .home { attempts += 1 }; playerStats[p].attempts += 1
        players[p].stamina = max(0.15,player.stamina-(finish.isDunk ? 0.085 : 0.025))
        flight = Flight(start:player.position,end:hoop,elapsed:0,duration:finish.isDunk ? 0.38 : max(0.42,min(1.05,distance/360)),kind:.shot(p,three ? 3 : 2,made,finish)); possession = nil
        status = finish == .jumpShot ? (three ? "Three-point attempt" : "Shot attempt") : finish.rawValue + " attempt"
    }
    private func nearestOpponent(to id:Int)->Int? {
        players.filter {$0.team != players[id].team}.min { $0.position.distance(players[id].position) < $1.position.distance(players[id].position) }?.id
    }
    mutating func registerFoul(defender:Int,shooter:Int,shots:Int) {
        screen = nil
        substitutionWindow = false
        crossoverTime = 0; spinning = false; lobReceiver = nil; clearFake()
        players[defender].fouls += 1; playerStats[defender].fouls += 1
        if players[defender].team == .home { homeFouls += 1 } else { awayFouls += 1 }
        shotMeter = nil; flight = nil; input = .zero; guarding = false
        let foulCount = players[defender].team == .home ? homeFouls : awayFouls
        let bonus = FoulBonus.forFouls(foulCount)
        oneAndOnePending = shots == 0 && bonus == .oneAndOne
        let awarded = shots > 0 ? shots : bonus == .double ? 2 : oneAndOnePending ? 1 : 0
        if awarded > 0 {
            freeThrowShooter = shooter; freeThrowsRemaining = awarded; freeThrowTimer = 0
            possession = shooter; offenseTeam = players[shooter].team
            let hoop = players[shooter].team.hoop
            players[shooter].position = Vec(hoop.x + (players[shooter].team == .home ? -153 : 153),250)
            ball = players[shooter].position
            if isHomeFreeThrow { selected = shooter }
            status = shots > 0 ? "Shooting foul • \(awarded) free throws" : oneAndOnePending ? "BONUS • One-and-one" : "DOUBLE BONUS • 2 free throws"
        } else { status = "Reach-in foul"; shotClock = max(20,shotClock); aiTimer = 0 }
        announce(shots > 0 ? .shootingFoul : bonus == .double ? .doubleBonus : oneAndOnePending ? .bonus : .reachIn)
    }
    private mutating func takeFreeThrow(timing:Double) {
        guard let p = freeThrowShooter, freeThrowsRemaining > 0 else { return }
        let team = players[p].team
        let made = random() < min(0.98,max(0.15,0.40+players[p].shooting*0.47+(timing-0.65)*0.33))
        playerStats[p].freeThrowsAttempted += 1; if made { playerStats[p].freeThrowsMade += 1; playerStats[p].points += 1 }
        if team == .home { freeThrowsAttempted += 1; if made { freeThrowsMade += 1 } }
        if made { if team == .home { homeScore += 1 } else { awayScore += 1 } }
        lastShotFeedback = team == .home ? (made ? "Free throw made" : "Free throw missed") : ""
        freeThrowsRemaining -= 1; freeThrowTimer = 0; shotMeter = nil
        if oneAndOnePending {
            oneAndOnePending = false
            if made { freeThrowsRemaining = 1 }
        }
        if freeThrowsRemaining == 0 { restartPossession(team.other) }
        status = made ? "Free throw made" : "Free throw missed"
    }
    /// Reward a well-positioned steal over a reach at maximum distance.
    public static func stealChances(distance:Double,defense:Double,stamina:Double,guarding:Bool) -> (steal:Double,foul:Double) {
        guard distance.isFinite, distance >= 0, distance < 48 else { return (0,0) }
        let proximity = 1-distance/48
        let rating = defense.isFinite ? min(1,max(0,defense)) : 0.65
        let energy = stamina.isFinite ? min(1,max(0,stamina)) : 0.5
        let steal = min(0.65,max(0.18,0.28+proximity*0.19+(rating-0.65)*0.22+(energy-0.5)*0.08+(guarding ? 0.07 : 0)))
        let foul = min(0.35,max(0.08,0.27-proximity*0.09-(rating-0.65)*0.12-(guarding ? 0.05 : 0)))
        return (steal,foul)
    }
    public var canIntentionalFoul: Bool {
        guard canGuard, stealCooldown <= 0, let p = possession,
              players[selected].fouls < 5,
              players[selected].position.distance(players[p].position) <= 58 else { return false }
        return Self.shouldFoulLate(half:half,seconds:gameClock,deficit:awayScore-homeScore,shotClock:shotClock)
    }
    @discardableResult public mutating func intentionalFoul() -> Bool {
        guard canIntentionalFoul, let p = possession else { return false }
        stealCooldown = 1.8
        registerFoul(defender:selected,shooter:p,shots:0)
        status = "Intentional clock-stop foul • " + status
        refereeCall = .clockStop
        return true
    }
    public mutating func defend() {
        guard !finished, !timeoutActive, !inboundActive, freeThrowShooter == nil, stealCooldown <= 0, let p = possession, players[p].team == .away else { return }
        stealCooldown = 0.9
        let distance = players[selected].position.distance(players[p].position)
        if distance < 48 {
            let chances = Self.stealChances(distance:distance,defense:players[selected].defense,stamina:players[selected].stamina,guarding:guarding)
            let roll = random()
            if roll < chances.steal { steals += 1; playerStats[selected].steals += 1; playerStats[p].turnovers += 1; changePossession(selected,message:"Steal!") }
            else if roll < chances.steal+chances.foul { registerFoul(defender:selected,shooter:p,shots:0) }
            else { status = "Steal attempt" }
        } else { status = "Too far to steal" }
    }
    private mutating func move(_ id:Int,toward target:Vec,dt:Double,scale:Double=1) {
        let delta = target-players[id].position, step = min(delta.length,players[id].speed*dt*scale*(0.72+0.28*players[id].stamina))
        players[id].position = (players[id].position+delta.unit*step).bounded()
    }
    public mutating func step(_ raw:Double) {
        guard !finished, raw.isFinite, raw > 0 else { return }
        let dt = min(0.05,raw)
        if timeoutActive {
            if timeoutTeam == .away {
                opponentTimeoutTime -= dt
                if opponentTimeoutTime <= 0 { _ = endTimeout() }
            }
            return
        }
        if inboundActive {
            input = .zero; sprinting = false; guarding = false
            inboundDelay = max(0,inboundDelay-dt)
            if !inboundActive { status = teamName(offenseTeam) + " ball" }
            return
        }
        substitutionWindow = false
        if let meter = shotMeter { shotMeter = min(1,meter + dt/0.85) }
        if freeThrowShooter != nil {
            freeThrowTimer += dt
            if !isHomeFreeThrow && freeThrowTimer >= 1.1 { takeFreeThrow(timing:0.65) }
            return
        }
        if flight == nil { assistTime = max(0,assistTime-dt) }; let elapsed = min(gameClock,dt); gameClock = max(0,gameClock-dt);
        for slot in players.indices { playingSeconds[slot] += elapsed }
        for slot in Array(reserves.keys) { if var depth = reserves[slot] { for i in depth.indices { depth[i].player.stamina = min(1,depth[i].player.stamina+elapsed*0.035) }; reserves[slot] = depth } }; stealCooldown = max(0,stealCooldown-dt); passCooldown = max(0,passCooldown-dt); aiTimer += dt
        if gameClock <= 0 && flight == nil {
            if scenario != nil {
                screen = nil; finished = true
                status = homeScore == awayScore ? "Tie • challenge not completed" : homeScore > awayScore ? "\(homeName) wins!" : "\(awayName) wins!"
                return
            }
            if half == 1 { half = 2; homeFouls = 0; awayFouls = 0; for i in players.indices { players[i].stamina = min(1,players[i].stamina+0.35) }; gameClock = halfLength; restartPossession(.away); status = "Second half" }
            else if homeScore == awayScore { half += 1; lastOpponentTimeoutClock = .infinity; lastIntentionalFoulClock = .infinity; gameClock = min(60,halfLength); restartPossession(half%2 == 0 ? .away : .home); status = "Overtime" }
            else { screen = nil; finished = true; status = homeScore > awayScore ? "\(homeName) wins!" : "\(awayName) wins!" }; return
        }
        let offense = offenseTeam
        shotClock = max(0,shotClock-dt)
        let passing: Bool
        if let flight, case .pass = flight.kind { passing = true } else { passing = false }
        if shotClock <= 0 && (flight == nil || passing) {
            if offense == .home { turnovers += 1 }
            if let p = possession ?? pendingPasser { playerStats[p].turnovers += 1 }
            restartPossession(offense.other); status = "Shot clock violation"; announce(.shotClock); return
        }
        advanceScreen(dt)
        crossoverCooldown = max(0,crossoverCooldown-dt)
        fakeCooldown = max(0,fakeCooldown-dt)
        fakeTime = max(0,fakeTime-dt)
        if fakeTime == 0 { fooledDefender = nil }
        let bursting = crossoverTime > 0 && possession == selected
        crossoverTime = max(0,crossoverTime-dt)
        if crossoverTime == 0 { spinning = false }
        let assisted = guarding && canGuard && input.length < 0.12
        let manual = input.length > 1 ? input.unit : input
        let direction = bursting ? crossoverDirection : assisted ? Self.guardDirection(defender:players[selected].position,handler:players[possession!].position,hoop:Team.away.hoop) : manual
        let running = sprinting && !assisted && direction.length > 0.2 && players[selected].stamina > 0.25
        let proposed = players[selected].position+direction*players[selected].speed*dt*(0.72+0.28*players[selected].stamina)*(bursting ? 1.75 : running ? 1.32 : 1)
        if possession == selected && direction.length > 0.2 && Self.crossedBoundary(proposed),
           registerOutOfBounds(handler:selected) { return }
        players[selected].position = proposed.bounded()
        for i in players.indices {
            let drain = i == selected && running ? 0.095 : (i == selected && direction.length > 0.2 ? 0.009 : -0.014)
            let pressureDrain = players[i].team == .home && offense == .away && pressureDefense ? (homeDefense == .fullCourtPress ? 0.052 : 0.032) : 0.0
            players[i].stamina = min(1,max(0.15,players[i].stamina-(drain+pressureDrain)*dt))
        }
        for id in players.indices where id != selected {
            let team = players[id].team
            if id == lobReceiver { move(id,toward:Team.home.hoop+Vec(-24,0),dt:dt,scale:1.45) }
            else if let f = flight, case .rebound = f.kind { move(id,toward:f.end,dt:dt,scale:0.82) }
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
                    if id == fooledDefender && fakeTime > 0 { scale *= 0.35 }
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
            // A high lob travels above ordinary interception reach. Defenders can
            // still intercept on its descent or contest the finish at the rim.
            let withinReach = lobReceiver == nil || 42 * 4 * progress * (1-progress) <= 20
            if case .pass(let receiver) = f.kind, withinReach, progress > 0.18, progress < 0.94,
               let interceptor = players.filter({$0.team != players[receiver].team && $0.position.distance(ball) < 20}).min(by:{$0.position.distance(ball) < $1.position.distance(ball)}), random() < dt*(lobReceiver == nil ? 3.5 : 1.0) {
                if offense == .home { turnovers += 1 } else { steals += 1 }; if let passer = pendingPasser { playerStats[passer].turnovers += 1 }; playerStats[interceptor.id].steals += 1; pendingPasser = nil
                changePossession(interceptor.id,message:"Pass intercepted!"); return
            }
            if progress >= 1 {
                flight = nil
                switch f.kind {
                case .pass(let id):
                    let wasLob = lobReceiver == id
                    changePossession(id,message:wasLob ? "Lob caught" : "Pass complete")
                    lastPasser = pendingPasser; assistReceiver = id; assistTime = 4; pendingPasser = nil
                    // A contested catch may still produce a dunk attempt. The existing shot
                    // probability and foul logic account for defensive pressure.
                    if wasLob && gameClock > 0 && shotClock > 0 && players[id].position.distance(Team.home.hoop) <= 105
                        && players[id].stamina >= 0.42 {
                        startShot(id,timing:0.82,alleyOop:true)
                    }
                case .rebound(let shootingTeam):
                    let id = players.min { $0.position.distance(ball) < $1.position.distance(ball) }!.id
                    playerStats[id].rebounds += 1; lastPasser = nil; assistReceiver = nil; assistTime = 0
                    changePossession(id,message:players[id].team == shootingTeam ? "Offensive rebound" : "Defensive rebound")
                    shotClock = players[id].team == shootingTeam ? 20 : 30
                    backcourt.reset()
                case .shot(let shooter,let points,let made,let finish):
                    let team = players[shooter].team
                    if team == .home { shootingHeat[shooter].record(made:made) }
                    if made {
                        if gameClock <= 0 {
                            buzzerBeaters += 1; if team == .home { homeBuzzerBeaters += 1 }; lastBuzzerTeam = team; lastBuzzerPeriod = half
                        }
                        playerStats[shooter].points += points; playerStats[shooter].makes += 1
                        if assistTime > 0, assistReceiver == shooter, let passer = lastPasser, passer != shooter { playerStats[passer].assists += 1 }
                        if team == .home {homeScore += points; makes += 1; if finish.isDunk { homeDunks += 1 }; if finish == .alleyOop { homeAlleyOops += 1 }} else {awayScore += points}
                        restartPossession(team.other); status = finish == .alleyOop ? "ALLEY-OOP!" : finish == .dunk ? "SLAM DUNK!" : "\(teamName(team)) +\(points)"
                    } else {
                        let landing = (team.hoop+Vec(team == .home ? -65 : 65,(random()-0.5)*100)).bounded()
                        flight = Flight(start:ball,end:landing,elapsed:0,duration:0.3,kind:.rebound(team)); status = "Missed shot"
                    }
                }
            } else { flight = f }
        } else if let p = possession {
            // Count only live controlled-ball time; loose balls and shot arcs are exempt.
            if let violation = backcourt.observe(team:players[p].team,x:players[p].position.x,dt:dt) {
                if players[p].team == .home { turnovers += 1 }
                playerStats[p].turnovers += 1
                restartPossession(players[p].team.other)
                status = violation.rawValue
                announce(violation == .overAndBack ? .backcourt : .tenSeconds)
                return
            }
            ball = players[p].position + Vec(9,0)
            // Avoid interrupting very short practice games and fixed arcade challenges.
            if scenario == nil && halfLength >= 30 {
                if players[p].team == .away && aiTimer >= 0.8 &&
                    lastOpponentTimeoutClock-gameClock >= 8 &&
                    Self.shouldUseOpponentTimeout(half:half,seconds:gameClock,deficit:homeScore-awayScore),
                    callOpponentTimeout() { return }
                if players[p].team == .home && shotMeter == nil &&
                    lastIntentionalFoulClock-gameClock >= 2.5 &&
                    Self.shouldFoulLate(half:half,seconds:gameClock,deficit:homeScore-awayScore,shotClock:shotClock),
                    let defender = players.filter({$0.team == .away && $0.fouls < 5 && $0.position.distance(players[p].position) <= 58}).min(by:{$0.position.distance(players[p].position) < $1.position.distance(players[p].position)}) {
                    lastIntentionalFoulClock = gameClock
                    registerFoul(defender:defender.id,shooter:p,shots:0)
                    status = "Opponent clock-stop foul • " + status
                    refereeCall = .clockStop
                    return
                }
            }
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
                if (!backcourt && ((distance < 180 && pressure(p) < 0.7 && aiTimer > 2.3) || aiTimer > 8)) || shotClock < 1.5 { startShot(p,timing:0.55+random()*0.35) }
                else if (aiTimer > 3.2 || (trapped && aiTimer > 0.8)) && passCooldown <= 0 {
                    let candidates = players.filter {$0.team == team && $0.id != p}
                    if let target = candidates.max(by: { a,b in
                        (a.shooting-pressure(a.id)*0.65-a.position.distance(team.hoop)/650) < (b.shooting-pressure(b.id)*0.65-b.position.distance(team.hoop)/650)
                    }) { passCooldown = 4; startPass(p,target.id) }
                }
            } else if aiTimer > 1.0 && players.filter({$0.team == .away}).contains(where:{$0.position.distance(players[p].position) < 24}) {
                aiTimer = 0
                if random() < 0.12, let nearest = players.filter({$0.team == .away}).min(by:{$0.position.distance(players[p].position) < $1.position.distance(players[p].position)}) { turnovers += 1; playerStats[p].turnovers += 1; playerStats[nearest.id].steals += 1; changePossession(nearest.id,message:"Turnover") }
            }
        }
    }
}

/// Snapshot comparison for presentation cues; independent of the renderer and RNG.
public enum MatchCue: String, Hashable { case score, whistle, horn, turnover }
public enum ScoreboardSpeech {
    public static func gameClock(period: Int, seconds: Int) -> String {
        let phase = period < 2 ? "First half" : period == 2 ? "Second half" : "Overtime \(period - 2)"
        let remaining = max(0, seconds)
        let minutes = remaining / 60, remainder = remaining % 60
        let time: String
        if minutes == 0 { time = secondsText(remainder) }
        else {
            let minuteText = "\(minutes) \(minutes == 1 ? "minute" : "minutes")"
            time = remainder == 0 ? minuteText : "\(minuteText), \(secondsText(remainder))"
        }
        return "\(phase), \(time) remaining"
    }

    public static func possessionClock(seconds: Int, freeThrows: Int) -> String {
        if freeThrows > 0 { return "\(freeThrows) \(freeThrows == 1 ? "free throw" : "free throws") remaining" }
        return "Shot clock, \(secondsText(max(0, seconds))) remaining"
    }

    private static func secondsText(_ count: Int) -> String {
        "\(count) \(count == 1 ? "second" : "seconds")"
    }
}

public struct MatchPresentation: Equatable {
    public var score: Int, fouls: Int, half: Int, turnovers: Int, finished: Bool
    public var refereeCallSequence: Int
    public init(score: Int = 0, fouls: Int = 0, half: Int = 1, turnovers: Int = 0, finished: Bool = false, refereeCallSequence:Int = 0) {
        self.score = score; self.fouls = fouls; self.half = half; self.turnovers = turnovers; self.finished = finished
        self.refereeCallSequence = refereeCallSequence
    }
    public init(_ game: Game) { self.init(score: game.homeScore + game.awayScore, fouls: game.homeFouls + game.awayFouls, half: game.half, turnovers: game.turnovers + game.steals, finished: game.finished, refereeCallSequence:game.refereeCallSequence) }
    public func cues(since old: Self) -> [MatchCue] {
        var result: [MatchCue] = []
        if score > old.score { result.append(.score) }
        if refereeCallSequence > old.refereeCallSequence || (half == old.half && fouls > old.fouls) { result.append(.whistle) }
        if half > old.half || (finished && !old.finished) { result.append(.horn) }
        if turnovers > old.turnovers { result.append(.turnover) }
        return result
    }
}


extension Game {
    /// Reward the user's accurate, uncontested release without changing AI timing,
    /// making contested shots automatic, or modifying the scoring rules.
    public static func arcadeReleaseBonus(timing: Double, contest: Double) -> Double {
        guard timing.isFinite, contest.isFinite, timing >= 0.90, contest >= 0, contest < 0.35 else { return 0 }
        return 0.12 * min(1,max(0,(timing-0.90)/0.10)) * (1-contest/0.35)
    }
}
/// Presentation-only scoring runs. Does not affect ratings, possession or RNG.
public struct ArcadeScoring: Equatable {
    public private(set) var homeRun = 0, awayRun = 0
    private var lastHome = 0, lastAway = 0
    public init(home:Int = 0,away:Int = 0) { lastHome = home; lastAway = away }
    public mutating func update(home: Int, away: Int, half: Int, seconds: Double) -> String? {
        let h = home-lastHome, a = away-lastAway
        let priorMargin = lastHome-lastAway
        lastHome = home; lastAway = away
        guard h >= 0, a >= 0 else { homeRun = 0; awayRun = 0; return nil }
        guard (h > 0) != (a > 0) else { return nil }
        if h > 0 { homeRun += h; awayRun = 0 }
        else { awayRun += a; homeRun = 0 }
        let userScored = h > 0
        let points = userScored ? h : a
        let run = userScored ? homeRun : awayRun
        let prefix = userScored ? "" : "OPPONENT "
        if half >= 2 && seconds <= 30 && abs(home-away) <= 3 {
            if home == away { return "TIE GAME!" }
            if (userScored && priorMargin <= 0 && home > away) || (!userScored && priorMargin >= 0 && away > home) {
                return prefix + "CLUTCH LEAD!"
            }
        }
        if run >= 6 && run-points < 6 { return prefix + "\(run)–0 RUN!" }
        if points == 3 { return prefix + "THREE POINTER!" }
        if points == 2 { return prefix + "BUCKET!" }
        return prefix + "FREE THROW!"
    }
}


/// Consecutive field goals in a single uninterrupted stint on court.
/// Free throws are not field goals; a miss extinguishes the streak.
public struct ShootingHeat: Equatable {
    public private(set) var streak = 0
    public var onFire: Bool { streak >= 3 }
    public init() {}
    public mutating func record(made: Bool) { streak = made ? min(3,streak+1) : 0 }
    public func bonus(timing: Double, contest: Double) -> Double {
        guard onFire, timing.isFinite, contest.isFinite,
              timing >= 0.65, contest >= 0, contest < 0.6 else { return 0 }
        return 0.08 * (1-contest/0.6)
    }
}


/// Achievements track best actual single-match performances, not scenario starting scores.
public struct MatchAchievementSnapshot: Equatable {
    public var stats = PlayerBox()
    public var dunks = 0, lobs = 0, heat = 0, buzzers = 0
    public var victory = false
    public init(stats:PlayerBox = PlayerBox(),dunks:Int = 0,lobs:Int = 0,heat:Int = 0,buzzers:Int = 0,victory:Bool = false) {
        self.stats = stats; self.dunks = dunks; self.lobs = lobs; self.heat = heat; self.buzzers = buzzers; self.victory = victory
    }
}
public enum GameplayAchievement: String, CaseIterable, Identifiable {
    case firstBucket, scoringTen, scoringTwenty, scoringFifty, firstThree, threeThrees, fiveThrees
    case firstDunk, threeDunks, firstLob, twoLobs, firstAssist, fiveAssists, tenAssists
    case firstRebound, fiveRebounds, tenRebounds, firstSteal, threeSteals, fiveSteals
    case onFire, buzzer, firstWin
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .firstBucket: return "First Bucket"
        case .scoringTen: return "Double Digits"
        case .scoringTwenty: return "Twenty Piece"
        case .scoringFifty: return "Half a Hundred"
        case .firstThree: return "Downtown"
        case .threeThrees: return "Rainmaker"
        case .fiveThrees: return "Beyond the Arc"
        case .firstDunk: return "Above the Rim"
        case .threeDunks: return "Rim Wrecker"
        case .firstLob: return "Air Mail"
        case .twoLobs: return "Flight School"
        case .firstAssist: return "Sharing Is Caring"
        case .fiveAssists: return "Floor General"
        case .tenAssists: return "Assist Artist"
        case .firstRebound: return "Board Meeting"
        case .fiveRebounds: return "Glass Cleaner"
        case .tenRebounds: return "Own the Glass"
        case .firstSteal: return "Pickpocket"
        case .threeSteals: return "Lockdown"
        case .fiveSteals: return "No Entry"
        case .onFire: return "Heating Up"
        case .buzzer: return "Ice Cold"
        case .firstWin: return "First Crown"
        }
    }
    public var target: Int {
        switch self {
        case .scoringTen,.tenAssists,.tenRebounds: return 10
        case .scoringTwenty: return 20
        case .scoringFifty: return 50
        case .threeThrees,.threeDunks,.threeSteals,.onFire: return 3
        case .fiveThrees,.fiveAssists,.fiveRebounds,.fiveSteals: return 5
        case .twoLobs: return 2
        default: return 1
        }
    }
    public var metric: String {
        switch self {
        case .firstBucket: return "Field goals"
        case .scoringTen,.scoringTwenty,.scoringFifty: return "Points"
        case .firstThree,.threeThrees,.fiveThrees: return "Three-pointers"
        case .firstDunk,.threeDunks: return "Dunks"
        case .firstLob,.twoLobs: return "Alley-oops"
        case .firstAssist,.fiveAssists,.tenAssists: return "Assists"
        case .firstRebound,.fiveRebounds,.tenRebounds: return "Rebounds"
        case .firstSteal,.threeSteals,.fiveSteals: return "Steals"
        case .onFire: return "Consecutive made shots"
        case .buzzer: return "Buzzer beaters"
        case .firstWin: return "Match victory"
        }
    }
    public func value(_ s:MatchAchievementSnapshot) -> Int {
        switch self {
        case .firstBucket: return s.stats.makes
        case .scoringTen,.scoringTwenty,.scoringFifty: return s.stats.points
        case .firstThree,.threeThrees,.fiveThrees: return max(0,s.stats.points-2*s.stats.makes-s.stats.freeThrowsMade)
        case .firstDunk,.threeDunks: return s.dunks
        case .firstLob,.twoLobs: return s.lobs
        case .firstAssist,.fiveAssists,.tenAssists: return s.stats.assists
        case .firstRebound,.fiveRebounds,.tenRebounds: return s.stats.rebounds
        case .firstSteal,.threeSteals,.fiveSteals: return s.stats.steals
        case .onFire: return s.heat
        case .buzzer: return s.buzzers
        case .firstWin: return s.victory ? 1 : 0
        }
    }
}
public struct GameplayAchievementBook: Codable, Equatable {
    public private(set) var best: [String:Int] = [:]
    public init() {}
    public func progress(_ a:GameplayAchievement) -> Int { min(a.target,max(0,best[a.id] ?? 0)) }
    public var unlockedCount: Int { GameplayAchievement.allCases.filter { progress($0) >= $0.target }.count }
    /// Return only newly reached milestones or first half-way progress; no repeats across matches.
    @discardableResult public mutating func observe(_ snapshot:MatchAchievementSnapshot) -> [String] {
        var unlocks:[String] = [], progressMessages:[String] = []
        for a in GameplayAchievement.allCases {
            let old = progress(a), next = min(a.target,max(old,a.value(snapshot)))
            guard next > old else { continue }
            best[a.id] = next
            if next == a.target { unlocks.append(a.title) }
            else if a.target >= 3 && old < (a.target+1)/2 && next >= (a.target+1)/2 {
                progressMessages.append("\(a.title) \(next)/\(a.target)")
            }
        }
        return unlocks.isEmpty ? progressMessages.map { "Progress • " + $0 } : unlocks.map { "Unlocked • " + $0 }
    }
}


/// Completed, user-played matches only. Scenario starting points are not counted.
public struct LifetimeMatchRecord: Codable, Equatable {
    public private(set) var games = 0, wins = 0, losses = 0, ties = 0
    public private(set) var stats = PlayerBox()
    public private(set) var dunks = 0, lobs = 0, buzzers = 0, bestPoints = 0
    public init() {}
    public mutating func record(_ snapshot:MatchAchievementSnapshot, home:Int, away:Int) {
        games += 1
        if home > away { wins += 1 }
        else if home < away { losses += 1 }
        else { ties += 1 }
        stats.add(snapshot.stats)
        dunks += snapshot.dunks; lobs += snapshot.lobs; buzzers += snapshot.buzzers
        bestPoints = max(bestPoints,snapshot.stats.points)
    }
}
