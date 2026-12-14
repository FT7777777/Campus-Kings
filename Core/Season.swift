import Foundation
public enum SeasonPhase: String, Codable { case regular = "Regular season", conference = "Conference tournaments", national = "National tournament", complete = "Season complete" }
public struct SeasonGame: Codable, Equatable, Identifiable {
    public let id: String, round: Int, home: String, away: String, phase: SeasonPhase, bracket: String
    public var homeScore: Int? = nil, awayScore: Int? = nil
    public var played = false
    public var winner: String? { guard let h = homeScore, let a = awayScore else { return nil }; return h > a ? home : away }
    public func involves(_ team: String) -> Bool { home == team || away == team }
}
public struct TeamRecord: Equatable, Identifiable {
    public let id: String
    public var wins = 0, losses = 0, confWins = 0, confLosses = 0, points = 0, allowed = 0
    public var count: Int { wins + losses }
    public var pct: Double { count == 0 ? 0 : Double(wins)/Double(count) }
    public var ppg: Double { count == 0 ? 0 : Double(points)/Double(count) }
    public var oppg: Double { count == 0 ? 0 : Double(allowed)/Double(count) }
}
public struct Season: Codable, Equatable {
    public private(set) var league: League
    public let user: String, seed: UInt64
    public private(set) var games: [SeasonGame] = []
    public private(set) var round = 1, phase: SeasonPhase = .regular
    public private(set) var conferenceChampions: [String:String] = [:], nationalSeeds: [String] = []
    public private(set) var champion: String? = nil
    public var current: [SeasonGame] { games.filter { $0.round == round } }
    public var next: SeasonGame? { current.first { $0.involves(user) && $0.winner == nil } }
    public var label: String {
        if phase == .regular { return "Week \(round) / 26" }
        if phase == .complete { return "Final results" }
        return phase == .conference ? ["Quarterfinals","Semifinals","Final"][round-27] : ["Round of 16","Quarterfinals","Final Four","Final"][round-30]
    }
    public init(league: League, user: String, seed: UInt64 = 2027) {
        self.league = league; self.user = league.school(user)?.id ?? league.schools[0].id; self.seed = seed
        let groups = league.conferences.map { c in league.schools.filter { $0.conference == c }.map(\.id) }
        precondition(groups.count == 4 && groups.allSatisfy { $0.count == 8 })
        for (p,pairs) in [[(0,1),(2,3)],[(0,2),(1,3)],[(0,3),(1,2)]].enumerated() {
            for shift in 0..<4 { for (a,b) in pairs { for i in 0..<8 {
                let x = groups[a][i], y = groups[b][(i+shift)%8]
                add(p*4+shift+1,shift%2 == 0 ? x:y,shift%2 == 0 ? y:x,.regular,"")
            }}}
        }
        for group in groups {
            var rotating = group
            for r in 0..<7 {
                for i in 0..<4 { let x = rotating[i], y = rotating[7-i]; add(13+r,x,y,.regular,""); add(20+r,y,x,.regular,"") }
                let last = rotating.removeLast(); rotating.insert(last,at:1)
            }
        }
        games.sort { $0.round == $1.round ? $0.id < $1.id : $0.round < $1.round }
    }
    mutating func updateSchool(with school:School) {
        league = League(schools:league.schools.map { $0.id == school.id ? school : $0 })
    }
    private mutating func add(_ r:Int,_ h:String,_ a:String,_ p:SeasonPhase,_ b:String) { games.append(SeasonGame(id:"\(r)-\(h)-\(a)",round:r,home:h,away:a,phase:p,bracket:b)) }
    public func records(regularOnly: Bool = false) -> [String:TeamRecord] {
        var rec = Dictionary(uniqueKeysWithValues:league.schools.map { ($0.id,TeamRecord(id:$0.id)) })
        for g in games where !regularOnly || g.phase == .regular {
            guard let h = g.homeScore, let a = g.awayScore, var hr = rec[g.home], var ar = rec[g.away] else { continue }
            let conf = g.phase == .regular && league.school(g.home)?.conference == league.school(g.away)?.conference
            if h > a { hr.wins += 1; ar.losses += 1; if conf { hr.confWins += 1; ar.confLosses += 1 } }
            else { ar.wins += 1; hr.losses += 1; if conf { ar.confWins += 1; hr.confLosses += 1 } }
            hr.points += h; hr.allowed += a; ar.points += a; ar.allowed += h
            rec[g.home] = hr; rec[g.away] = ar
        }
        return rec
    }
    public func standings(_ conference:String) -> [TeamRecord] {
        let rec = records(regularOnly:true)
        return league.schools.filter { $0.conference == conference }.compactMap { rec[$0.id] }.sorted {
            if $0.confWins != $1.confWins { return $0.confWins > $1.confWins }; if $0.pct != $1.pct { return $0.pct > $1.pct }; return $0.id < $1.id
        }
    }
    public func rankings() -> [TeamRecord] {
        let rec = records(); var opp: [String:[Double]] = [:], ratings: [String:Double] = [:]
        for g in games where g.winner != nil { opp[g.home,default:[]].append(rec[g.away]!.pct); opp[g.away,default:[]].append(rec[g.home]!.pct) }
        for s in league.schools { let r = rec[s.id]!, o = opp[s.id] ?? [], w = min(1,Double(r.count)/8); let sos = o.isEmpty ? 0.5 : o.reduce(0,+)/Double(o.count); ratings[s.id] = w*(0.78*r.pct+0.22*sos)+(1-w)*Double(s.overall)/100 }
        return rec.values.sorted { let a = ratings[$0.id]!, b = ratings[$1.id]!; return a == b ? $0.id < $1.id : a > b }
    }
    @discardableResult public mutating func record(id:String, userPoints:Int, opponentPoints:Int) -> Bool {
        guard phase != .complete, (0...9999).contains(userPoints), (0...9999).contains(opponentPoints), userPoints != opponentPoints, let i = games.firstIndex(where: { $0.id == id && $0.round == round && $0.involves(user) && $0.winner == nil }) else { return false }
        let home = games[i].home == user; games[i].homeScore = home ? userPoints:opponentPoints; games[i].awayScore = home ? opponentPoints:userPoints; games[i].played = true; return true
    }
    public mutating func simulateRound(depthCharts:[String:[String:String]] = [:]) {
        guard phase != .complete else { return }
        for i in games.indices where games[i].round == round && games[i].winner == nil {
            let g = games[i], h = league.school(g.home)!, a = league.school(g.away)!
            var rng = SeasonRNG(state:g.id.utf8.reduce(seed) { ($0 ^ UInt64($1)) &* 1099511628211 })
            let hl = h.lineup(overrides:depthCharts[h.id] ?? [:]), al = a.lineup(overrides:depthCharts[a.id] ?? [:])
            func avg(_ p:[Prospect],_ key:KeyPath<Prospect,Int>) -> Double { Double(p.map { $0[keyPath:key] }.reduce(0,+))/5 }
            let tempo = rng.int(-8...8), edge = g.phase == .regular ? 3.0:0.0
            let hs = 70+0.65*(avg(hl,\.shooting)-70)-0.38*(avg(al,\.defense)-70)+edge
            let ascore = 70+0.65*(avg(al,\.shooting)-70)-0.38*(avg(hl,\.defense)-70)
            var hp = max(30,Int(hs.rounded())+tempo+rng.int(-13...13)), ap = max(30,Int(ascore.rounded())+tempo+rng.int(-13...13))
            while hp == ap { hp += rng.int(4...13); ap += rng.int(4...13) }
            games[i].homeScore = hp; games[i].awayScore = ap
        }
        let done = current
        switch phase {
        case .regular:
            round += 1
            if round == 27 { phase = .conference; for c in league.conferences { let s = standings(c).map(\.id); for (a,b) in [(0,7),(3,4),(1,6),(2,5)] { add(round,s[a],s[b],phase,c) } } }
        case .conference:
            round += 1
            if round == 30 {
                for g in done { conferenceChampions[g.bracket] = g.winner! }
                let ranked = rankings().map(\.id), champs = Set(conferenceChampions.values), field = champs.union(ranked.filter { !champs.contains($0) }.prefix(16-champs.count))
                nationalSeeds = ranked.filter { field.contains($0) }; phase = .national
                for (a,b) in [(0,15),(7,8),(3,12),(4,11),(1,14),(6,9),(2,13),(5,10)] { add(round,nationalSeeds[a],nationalSeeds[b],phase,"National") }
            } else { for c in league.conferences { advance(done.filter { $0.bracket == c },c) } }
        case .national:
            if done.count == 1 { champion = done[0].winner; phase = .complete } else { round += 1; advance(done,"National") }
        case .complete: break
        }
    }
    private mutating func advance(_ previous:[SeasonGame],_ bracket:String) { let w = previous.compactMap(\.winner); for i in stride(from:0,to:w.count,by:2) { add(round,w[i],w[i+1],phase,bracket) } }
}
private struct SeasonRNG {
    var state: UInt64
    mutating func int(_ r:ClosedRange<Int>) -> Int { state &+= 0x9E3779B97F4A7C15; var z = state; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; z ^= z >> 31; return r.lowerBound + Int(z % UInt64(r.count)) }
}

// Validate decoded saves before exposing them to gameplay or force-unwrapped lookups.
public enum SaveValidationError: LocalizedError {
    case invalid
    public var errorDescription: String? { "Invalid or inconsistent campaign save." }
}
extension League {
    func validateCampaignRoster() throws {
        let schoolIDs = Set(schools.map(\.id))
        guard schools.count == 32, schoolIDs.count == 32,
              schoolIDs == Set(League.generate().schools.map(\.id)),
              conferences.count == 4,
              conferences.allSatisfy({ c in schools.filter { $0.conference == c }.count == 8 }) else { throw SaveValidationError.invalid }
        var playerIDs = Set<String>()
        for school in schools {
            guard (1...5).contains(school.prestige), (5...13).contains(school.roster.count),
                  Position.allCases.allSatisfy({ pos in school.roster.contains { $0.position == pos } }),
                  Set(school.roster.map(\.number)).count == school.roster.count else { throw SaveValidationError.invalid }
            for p in school.roster {
                guard !p.id.isEmpty, playerIDs.insert(p.id).inserted, (0...99).contains(p.number),
                      (65...90).contains(p.height), [p.shooting,p.speed,p.defense,p.potential].allSatisfy({ (35...99).contains($0) }) else { throw SaveValidationError.invalid }
            }
        }
    }
}
extension Season {
    public static func loadSave(_ data: Data) throws -> Season {
        let value = try JSONDecoder().decode(Self.self, from: data)
        try value.validateSave(); return value
    }
    public func validateSave() throws {
        try league.validateCampaignRoster()
        guard league.school(user) != nil, (1...33).contains(round), games.count <= 459,
              Set(games.map(\.id)).count == games.count else { throw SaveValidationError.invalid }
        for g in games {
            guard g.home != g.away, league.school(g.home) != nil, league.school(g.away) != nil else { throw SaveValidationError.invalid }
            switch (g.homeScore,g.awayScore) {
            case (nil,nil): if g.played { throw SaveValidationError.invalid }
            case let (h?,a?): if !(0...9999).contains(h) || !(0...9999).contains(a) || h == a { throw SaveValidationError.invalid }
            default: throw SaveValidationError.invalid
            }
            if g.played && !g.involves(user) { throw SaveValidationError.invalid }
        }
        // Rebuild the bracket from recorded outcomes, never generate replacement scores.
        let byID = Dictionary(uniqueKeysWithValues: games.map { ($0.id,$0) })
        var replay = Season(league:league,user:user,seed:seed)
        while true {
            let current = replay.current
            guard !current.isEmpty else { throw SaveValidationError.invalid }
            for g in current {
                guard let stored = byID[g.id], g.round == stored.round, g.home == stored.home,
                      g.away == stored.away, g.phase == stored.phase, g.bracket == stored.bracket,
                      let i = replay.games.firstIndex(where: { $0.id == g.id }) else { throw SaveValidationError.invalid }
                if replay.round < round || phase == .complete {
                    guard stored.winner != nil else { throw SaveValidationError.invalid }
                } else if stored.winner != nil && !stored.played { throw SaveValidationError.invalid }
                replay.games[i] = stored
            }
            if replay.round == round && phase != .complete { break }
            replay.simulateRound()
            if replay.phase == .complete { break }
            guard replay.round <= round else { throw SaveValidationError.invalid }
        }
        guard replay.round == round, replay.phase == phase, replay.conferenceChampions == conferenceChampions,
              replay.nationalSeeds == nationalSeeds, replay.champion == champion, replay.games == games else { throw SaveValidationError.invalid }
    }
}
