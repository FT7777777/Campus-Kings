import Foundation
public enum SeasonPhase: String, Codable { case regular = "Regular season", conference = "Conference tournaments", national = "National tournament", complete = "Season complete" }
public struct RecordedPlayerLine: Codable, Equatable, Identifiable {
    public let id: String, seconds: Int, stats: PlayerBox
    public init(id:String,seconds:Int,stats:PlayerBox) {
        self.id = id; self.seconds = seconds; self.stats = stats
    }
    public var appeared: Bool { seconds > 0 || stats != PlayerBox() }
    var valid: Bool {
        let values = [stats.points,stats.rebounds,stats.assists,stats.steals,stats.turnovers,stats.fouls,stats.attempts,stats.makes,stats.freeThrowsAttempted,stats.freeThrowsMade]
        return (0...86400).contains(seconds) && values.allSatisfy { (0...9999).contains($0) }
            && stats.makes <= stats.attempts && stats.freeThrowsMade <= stats.freeThrowsAttempted
            && stats.points >= stats.makes*2+stats.freeThrowsMade && stats.points <= stats.makes*3+stats.freeThrowsMade
    }
}
public struct RecordedGameBox: Codable, Equatable {
    public let home: [RecordedPlayerLine], away: [RecordedPlayerLine]
    public init(home:[RecordedPlayerLine],away:[RecordedPlayerLine]) {
        self.home = home; self.away = away
    }
    public init(home:[Game.BoxScoreRow],away:[Game.BoxScoreRow]) {
        func convert(_ rows:[Game.BoxScoreRow]) -> [RecordedPlayerLine] {
            rows.compactMap { row in
                guard let id = row.rosterID else { return nil }
                return RecordedPlayerLine(id:id,seconds:row.seconds,stats:row.stats)
            }
        }
        self.init(home:convert(home),away:convert(away))
    }
}
public struct RecordedSeasonLine: Identifiable, Codable, Equatable {
    public let id: String, name: String, schoolID: String
    public var games: Int, seconds: Int, stats: PlayerBox
    public var ppg: Double { games == 0 ? 0 : Double(stats.points)/Double(games) }
}
public enum MatchStage: String, Equatable {
    case exhibition = "Exhibition", regular = "Regular season", conference = "Conference tournament"
    case conferenceFinal = "Conference championship", playIn = "National play-in"
    case round64 = "Round of 64", round32 = "Round of 32", sweet16 = "Sweet 16"
    case elite8 = "Elite Eight", final4 = "Final Four", nationalFinal = "National championship"
    public var isChampionship: Bool { self == .conferenceFinal || self == .nationalFinal }
    public var isNeutralVenue: Bool { self != .exhibition && self != .regular }
    public var venueTitle: String {
        switch self {
        case .exhibition,.regular: return ""
        case .conference,.conferenceFinal: return "Conference Championship Pavilion"
        case .playIn: return "Gateway Events Center"
        case .round64,.round32: return "National Tournament Arena"
        case .sweet16,.elite8: return "Regional Championship Coliseum"
        case .final4,.nationalFinal: return "Crown Championship Dome"
        }
    }
    public var venuePrimary: UInt32 {
        switch self {
        case .conference,.conferenceFinal: return 0x512E89
        case .playIn,.round64,.round32: return 0x164D86
        case .sweet16,.elite8: return 0x155F58
        case .final4,.nationalFinal: return 0x19264B
        default: return 0x28374C
        }
    }
    public var venueSecondary: UInt32 {
        switch self {
        case .conference,.conferenceFinal: return 0xD8B9FF
        case .playIn,.round64,.round32: return 0x6ED8F9
        case .sweet16,.elite8: return 0x83E5C1
        case .final4,.nationalFinal: return 0xF6C453
        default: return 0xE4EAF3
        }
    }
    public var celebrationTitle: String? {
        switch self {
        case .nationalFinal: return "NATIONAL CHAMPIONS!"
        case .conferenceFinal: return "CONFERENCE CHAMPIONS!"
        default: return nil
        }
    }
}
public struct SeasonGame: Codable, Equatable, Identifiable {
    public let id: String, round: Int, home: String, away: String, phase: SeasonPhase, bracket: String
    public var homeScore: Int? = nil, awayScore: Int? = nil
    public var played = false
    public var boxScore: RecordedGameBox? = nil
    public var winner: String? { guard let h = homeScore, let a = awayScore else { return nil }; return h > a ? home : away }
    public func involves(_ team: String) -> Bool { home == team || away == team }
    public func stage(expanded:Bool) -> MatchStage {
        switch phase {
        case .regular: return .regular
        case .conference: return round == (expanded ? 30 : 29) ? .conferenceFinal : .conference
        case .national:
            if expanded {
                switch round {
                case 31: return .playIn
                case 32: return .round64
                case 33: return .round32
                case 34: return .sweet16
                case 35: return .elite8
                case 36: return .final4
                case 37: return .nationalFinal
                default: return .regular
                }
            }
            switch round {
            case 30: return .sweet16
            case 31: return .elite8
            case 32: return .final4
            case 33: return .nationalFinal
            default: return .regular
            }
        case .complete: return .regular
        }
    }
}
public struct TeamRecord: Equatable, Identifiable {
    public let id: String
    public var wins = 0, losses = 0, confWins = 0, confLosses = 0, points = 0, allowed = 0
    public var count: Int { wins + losses }
    public var pct: Double { count == 0 ? 0 : Double(wins)/Double(count) }
    public var ppg: Double { count == 0 ? 0 : Double(points)/Double(count) }
    public var oppg: Double { count == 0 ? 0 : Double(allowed)/Double(count) }
}
public struct SeasonScoringLine: Codable, Equatable, Identifiable {
    public let id: String, name: String, schoolID: String, position: Position, year: ClassYear
    public var games: Int, points: Int
    public var ppg: Double { games == 0 ? 0 : Double(points)/Double(games) }
}
public struct BasketballAward: Codable, Equatable, Identifiable {
    public let id: String, title: String
    public let player: SeasonScoringLine
}
public struct SeasonHonors: Codable, Equatable {
    public let champion: String, runnerUp: String
    public let awards: [BasketballAward]
    public let scoringLeaders: [SeasonScoringLine]
}
public enum InjuryType: String, Codable, CaseIterable {
    case ankle = "Ankle sprain", knee = "Knee strain", wrist = "Wrist sprain", muscle = "Muscle strain"
    case majorKnee = "Season-ending knee injury"
}
public struct PlayerInjury: Codable, Equatable, Identifiable {
    public let playerID: String, schoolID: String, type: InjuryType
    public let injuredRound: Int, returnRound: Int
    public var id: String { "\(playerID)-\(injuredRound)" }
}
public struct Season: Codable, Equatable {
    public private(set) var league: League
    public let user: String, seed: UInt64
    public private(set) var games: [SeasonGame] = []
    public private(set) var round = 1, phase: SeasonPhase = .regular
    public private(set) var conferenceChampions: [String:String] = [:], nationalSeeds: [String] = []
    public private(set) var champion: String? = nil
    public private(set) var injuriesEnabled: Bool? = nil
    public private(set) var injuryHistory: [PlayerInjury]? = nil
    public private(set) var redshirtIDs: Set<String>? = nil
    public var redshirts: Set<String> { redshirtIDs ?? [] }
    public private(set) var medicalRedshirtIDs: Set<String>? = nil
    public var medicalRedshirts: Set<String> { medicalRedshirtIDs ?? [] }
    public var allRedshirts: Set<String> { redshirts.union(medicalRedshirts) }
    public func eligibleGames(for playerID:String) -> Int {
        guard league.school(user)?.roster.contains(where: { $0.id == playerID }) == true,
              !redshirts.contains(playerID) else { return 0 }
        let injuries = (injuryHistory ?? []).filter { $0.playerID == playerID }
        return games.filter { game in
            game.involves(user) && game.winner != nil
                && !injuries.contains { $0.injuredRound < game.round && game.round < $0.returnRound }
        }.count
    }
    public func medicalRedshirtEligible(_ playerID:String) -> Bool {
        guard injuriesAreEnabled, !redshirts.contains(playerID),
              let player = league.school(user)?.roster.first(where: { $0.id == playerID }),
              player.year != .senior else { return false }
        return (injuryHistory ?? []).contains { injury in
            injury.playerID == playerID && injury.schoolID == user && injury.type == .majorKnee
                && injury.injuredRound <= 7 && injury.returnRound == 38
        } && eligibleGames(for:playerID) <= 7
    }
    mutating func designateMedicalRedshirt(_ id:String) -> Bool {
        guard medicalRedshirtEligible(id), !medicalRedshirts.contains(id) else { return false }
        if medicalRedshirtIDs == nil { medicalRedshirtIDs = [] }
        medicalRedshirtIDs?.insert(id)
        return true
    }
    public var canEditRedshirts: Bool {
        round == 1 && phase == .regular && current.allSatisfy { $0.winner == nil }
    }
    mutating func setRedshirt(_ playerID:String,enabled:Bool) -> Bool {
        guard canEditRedshirts, let school = league.school(user),
              let player = school.roster.first(where: { $0.id == playerID }), player.year != .senior else { return false }
        var ids = redshirts
        if enabled {
            guard !ids.contains(playerID) else { return false }
            ids.insert(playerID)
            let eligible = school.roster.filter { !ids.contains($0.id) }
            guard eligible.count >= 8, Position.allCases.allSatisfy({ pos in eligible.contains { $0.position == pos } }) else { return false }
        } else {
            guard ids.remove(playerID) != nil else { return false }
        }
        redshirtIDs = ids.isEmpty ? nil : ids
        return true
    }
    public var injuriesAreEnabled: Bool { injuriesEnabled == true }
    public private(set) var medicalStaffTier: Int? = nil
    public var injuryRiskPercent: Int { 12 - (medicalStaffTier ?? 0) }
    public var rehabilitationBonus: Int { (medicalStaffTier ?? 0) >= 3 ? 2 : (medicalStaffTier ?? 0) > 0 ? 1 : 0 }
    mutating func configureMedicalStaff(tier:Int) {
        guard canEditRedshirts else { return }
        medicalStaffTier = injuriesAreEnabled && (1...3).contains(tier) ? tier : nil
    }
    public func activeInjuries(for schoolID:String) -> [PlayerInjury] {
        guard phase != .complete else { return [] }
        return (injuryHistory ?? []).filter { $0.schoolID == schoolID && $0.injuredRound < round && round < $0.returnRound }
    }
    public func injury(for playerID:String) -> PlayerInjury? {
        guard phase != .complete else { return nil }
        return (injuryHistory ?? []).first { $0.playerID == playerID && $0.injuredRound < round && round < $0.returnRound }
    }
    public func availableSchool(_ schoolID:String) -> School? {
        guard var school = league.school(schoolID) else { return nil }
        var unavailable = Set(activeInjuries(for:schoolID).map(\.playerID))
        if schoolID == user { unavailable.formUnion(allRedshirts) }
        school.roster.removeAll { unavailable.contains($0.id) }
        return school
    }
    private mutating func generateInjuries(after played:[SeasonGame]) {
        guard injuriesAreEnabled else { return }
        let participants = Set(played.flatMap { [$0.home,$0.away] })
        for team in league.schools where participants.contains(team.id) {
            var rng = SeasonRNG(state:team.id.utf8.reduce(seed &+ UInt64(round) &* 503) { ($0 ^ UInt64($1)) &* 1099511628211 })
            guard rng.int(1...100) <= (team.id == user ? injuryRiskPercent : 12) else { continue }
            let healthy = availableSchool(team.id)?.roster ?? []
            // Never remove the final available player at a position.
            let candidates = healthy.filter { player in healthy.filter { $0.position == player.position }.count > 1 }
            guard !candidates.isEmpty else { continue }
            let player = candidates[rng.int(0...(candidates.count-1))]
            let types: [InjuryType] = [.ankle,.knee,.wrist,.muscle]
            let ordinaryType = types[rng.int(0...(types.count-1))]
            let ordinaryDuration = rng.int(1...5)
            let ordinaryReturn = round+1+max(1,ordinaryDuration-(team.id == user ? rehabilitationBonus : 0))
            // Keep the ordinary-injury RNG sequence stable; a small fraction
            // of early injuries instead end the player's season.
            let major = round <= 7 && rng.int(1...100) <= 10
            let injury = PlayerInjury(playerID:player.id,schoolID:team.id,type:major ? .majorKnee : ordinaryType,
                injuredRound:round,returnRound:major ? 38 : ordinaryReturn)
            if injuryHistory == nil { injuryHistory = [] }
            injuryHistory?.append(injury)
        }
    }
    public var current: [SeasonGame] { games.filter { $0.round == round } }
    public var next: SeasonGame? { current.first { $0.involves(user) && $0.winner == nil } }
    public var isExpanded: Bool { league.schools.count == 364 }
    public var label: String {
        if phase == .regular { return "Week \(round) / 26" }
        if phase == .complete { return "Final results" }
        if isExpanded {
            return phase == .conference ? ["Conference opening round","Quarterfinals","Semifinals","Final"][round-27] : ["National play-in","Round of 64","Round of 32","Sweet 16","Elite Eight","Final Four","Final"][round-31]
        }
        return phase == .conference ? ["Quarterfinals","Semifinals","Final"][round-27] : ["Round of 16","Quarterfinals","Final Four","Final"][round-30]
    }
    public init(league: League, user: String, seed: UInt64 = 2027, injuriesEnabled:Bool = false) {
        self.injuriesEnabled = injuriesEnabled ? true : nil
        self.league = league; self.user = league.school(user)?.id ?? league.schools[0].id; self.seed = seed
        let groups = league.conferences.map { c in league.schools.filter { $0.conference == c }.map(\.id) }
        if isExpanded {
            buildExpandedSchedule(groups)
            return
        }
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
    /// Twelve regional rounds followed by fourteen distinct cross-group opponents.
    /// Odd-conference bye teams play one another, keeping every school active weekly.
    private mutating func buildExpandedSchedule(_ groups:[[String]]) {
        let bySize = Dictionary(grouping:groups,by: { $0.count })
        precondition(bySize[8]?.count == 4 && bySize[11]?.count == 4 && bySize[12]?.count == 24)
        var left:[String] = [], right:[String] = []
        for size in [8,11,12] {
            let sameSize = bySize[size]!
            left += sameSize.prefix(sameSize.count/2).flatMap { $0 }
            right += sameSize.suffix(sameSize.count/2).flatMap { $0 }
        }
        precondition(left.count == 182 && right.count == 182)
        for r in 0..<12 {
            var byes:[String] = []
            for group in groups {
                var rotation = group.map { Optional($0) }
                if rotation.count % 2 != 0 { rotation.append(nil) }
                let cycle = rotation.count-1
                for _ in 0..<(r % cycle) {
                    let last = rotation.removeLast(); rotation.insert(last,at:1)
                }
                for i in 0..<(rotation.count/2) {
                    let a = rotation[i], b = rotation[rotation.count-1-i]
                    if let a, let b {
                        let flip = (r + i + r/cycle) % 2 == 1
                        add(r+1,flip ? b:a,flip ? a:b,.regular,"")
                    } else if let bye = a ?? b { byes.append(bye) }
                }
            }
            for i in stride(from:0,to:byes.count,by:2) {
                let a = byes[i], b = byes[i+1]
                add(r+1,r%2 == 0 ? a:b,r%2 == 0 ? b:a,.regular,"")
            }
        }
        let shift = Int(seed % UInt64(left.count))
        for r in 0..<14 {
            for i in left.indices {
                let a = left[i], b = right[(i+shift+r)%right.count]
                add(13+r,r%2 == 0 ? a:b,r%2 == 0 ? b:a,.regular,"")
            }
        }
        games.sort { $0.round == $1.round ? $0.id < $1.id : $0.round < $1.round }
    }
    mutating func updateSchool(with school:School) {
        league = League(schools:league.schools.map { $0.id == school.id ? school : $0 })
    }
    private mutating func add(_ r:Int,_ h:String,_ a:String,_ p:SeasonPhase,_ b:String) { games.append(SeasonGame(id:"\(r)-\(h)-\(a)",round:r,home:h,away:a,phase:p,bracket:b)) }
    public var recordedBoxCount: Int { games.filter { $0.boxScore != nil }.count }
    public func recordedPlayerStats() -> [RecordedSeasonLine] {
        let players = Dictionary(uniqueKeysWithValues:league.schools.flatMap(\.roster).map { ($0.id,$0) })
        var totals:[String:RecordedSeasonLine] = [:]
        for game in games {
            guard let box = game.boxScore else { continue }
            for (school,lines) in [(game.home,box.home),(game.away,box.away)] {
                for line in lines where line.appeared {
                    guard let p = players[line.id] else { continue }
                    var row = totals[line.id] ?? RecordedSeasonLine(id:p.id,name:p.name,schoolID:school,games:0,seconds:0,stats:PlayerBox())
                    row.games += 1; row.seconds += line.seconds; row.stats.add(line.stats)
                    totals[line.id] = row
                }
            }
        }
        return totals.values.sorted { a,b in a.stats.points == b.stats.points ? a.id < b.id : a.stats.points > b.stats.points }
    }
    /// Uses recorded individual scoring where available and estimates otherwise.
    /// Mixed-source totals must not be described as entirely measured statistics.
    public func estimatedScoring() -> [SeasonScoringLine] {
        let schools = Dictionary(uniqueKeysWithValues:league.schools.map { ($0.id,$0) })
        let injuries = Dictionary(grouping:injuryHistory ?? [],by: { $0.playerID })
        var totals:[String:SeasonScoringLine] = [:]
        for game in games {
            guard let hp = game.homeScore, let ap = game.awayScore else { continue }
            for (id,score) in [(game.home,hp),(game.away,ap)] {
                guard let school = schools[id] else { continue }
                if let box = game.boxScore {
                    let lines = id == game.home ? box.home : box.away
                    let roster = Dictionary(uniqueKeysWithValues:school.roster.map { ($0.id,$0) })
                    for line in lines where line.appeared {
                        guard let p = roster[line.id] else { continue }
                        var row = totals[p.id] ?? SeasonScoringLine(id:p.id,name:p.name,schoolID:id,position:p.position,year:p.year,games:0,points:0)
                        row.games += 1; row.points += line.stats.points; totals[p.id] = row
                    }
                    continue
                }
                let eligible = school.roster.filter { player in
                    !(id == user && redshirts.contains(player.id)) &&
                    !(injuries[player.id] ?? []).contains { $0.injuredRound < game.round && game.round < $0.returnRound }
                }
                guard !eligible.isEmpty else { continue }
                var active = school
                active.roster = eligible
                let starters = Set(active.starters.map(\.id))
                let weighted = eligible.map { p -> (player:Prospect,weight:Int) in
                    var rng = SeasonRNG(state:(game.id+"|"+p.id).utf8.reduce(seed) { ($0 ^ UInt64($1)) &* 1099511628211 })
                    return (p,max(1,p.shooting + rng.int(-15...15)) * (starters.contains(p.id) ? 3 : 1))
                }
                let totalWeight = weighted.reduce(0) { $0+$1.weight }
                let shares = weighted.map { item in
                    (player:item.player,points:score*item.weight/totalWeight,remainder:score*item.weight%totalWeight)
                }.sorted { a,b in
                    a.remainder == b.remainder ? a.player.id < b.player.id : a.remainder > b.remainder
                }
                let remaining = score - shares.reduce(0) { $0+$1.points }
                for (index,item) in shares.enumerated() {
                    let p = item.player
                    var row = totals[p.id] ?? SeasonScoringLine(id:p.id,name:p.name,schoolID:id,position:p.position,year:p.year,games:0,points:0)
                    row.games += 1
                    row.points += item.points + (index < remaining ? 1 : 0)
                    totals[p.id] = row
                }
            }
        }
        return totals.values.sorted { a,b in
            if a.ppg != b.ppg { return a.ppg > b.ppg }
            if a.points != b.points { return a.points > b.points }
            return a.id < b.id
        }
    }
    public func seasonHonors() -> SeasonHonors? {
        guard phase == .complete, let champion,
              let final = current.first, final.winner == champion else { return nil }
        let runnerUp = final.home == champion ? final.away : final.home
        let lines = estimatedScoring().filter { $0.games >= 13 }
        let rec = records()
        let schoolByID = Dictionary(uniqueKeysWithValues:league.schools.map { ($0.id,$0) })
        // Reward scoring production and team success; no invented defensive stats.
        let ranked = lines.sorted { a,b in
            let av = a.ppg + 8*(rec[a.schoolID]?.pct ?? 0)
            let bv = b.ppg + 8*(rec[b.schoolID]?.pct ?? 0)
            if av != bv { return av > bv }
            return a.id < b.id
        }
        var awards:[BasketballAward] = []
        if let best = ranked.first { awards.append(BasketballAward(id:"national-poy",title:"National Player of the Year",player:best)) }
        if let freshman = ranked.first(where: { $0.year == .freshman }) {
            awards.append(BasketballAward(id:"national-foy",title:"Freshman of the Year",player:freshman))
        }
        for position in Position.allCases {
            if let player = ranked.first(where: { $0.position == position }) {
                awards.append(BasketballAward(id:"all-american-"+position.rawValue,title:"All-American • "+position.rawValue,player:player))
            }
        }
        for conference in league.conferences {
            if let player = ranked.first(where: { schoolByID[$0.schoolID]?.conference == conference }) {
                awards.append(BasketballAward(id:"conference-"+conference,title:conference+" Player of the Year",player:player))
            }
        }
        return SeasonHonors(champion:champion,runnerUp:runnerUp,awards:awards,scoringLeaders:Array(lines.prefix(25)))
    }
    public func records(regularOnly: Bool = false, throughRound:Int? = nil) -> [String:TeamRecord] {
        var rec = Dictionary(uniqueKeysWithValues:league.schools.map { ($0.id,TeamRecord(id:$0.id)) })
        let conferencesByID = Dictionary(uniqueKeysWithValues:league.schools.map { ($0.id,$0.conference) })
        for g in games where (!regularOnly || g.phase == .regular) && (throughRound.map { g.round <= $0 } ?? true) {
            guard let h = g.homeScore, let a = g.awayScore, var hr = rec[g.home], var ar = rec[g.away] else { continue }
            let conf = g.phase == .regular && conferencesByID[g.home] == conferencesByID[g.away]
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
    public func rankings(throughRound:Int? = nil) -> [TeamRecord] {
        let rec = records(throughRound:throughRound); var opp: [String:[Double]] = [:], ratings: [String:Double] = [:]
        for g in games where g.winner != nil && (throughRound.map { g.round <= $0 } ?? true) { opp[g.home,default:[]].append(rec[g.away]!.pct); opp[g.away,default:[]].append(rec[g.home]!.pct) }
        for s in league.schools { let r = rec[s.id]!, o = opp[s.id] ?? [], w = min(1,Double(r.count)/8); let sos = o.isEmpty ? 0.5 : o.reduce(0,+)/Double(o.count); ratings[s.id] = w*(0.78*r.pct+0.22*sos)+(1-w)*Double(s.overall)/100 }
        return rec.values.sorted { let a = ratings[$0.id]!, b = ratings[$1.id]!; return a == b ? $0.id < $1.id : a > b }
    }
    private func validBox(_ box:RecordedGameBox,game:SeasonGame,homeScore:Int,awayScore:Int) -> Bool {
        for (schoolID,lines,score) in [(game.home,box.home,homeScore),(game.away,box.away,awayScore)] {
            guard let school = league.school(schoolID), (5...13).contains(lines.count),
                  Set(lines.map(\.id)).count == lines.count else { return false }
            let rosterIDs = Set(school.roster.map(\.id))
            for line in lines {
                guard line.valid, rosterIDs.contains(line.id),
                      !(schoolID == user && redshirts.contains(line.id)),
                      !(injuryHistory ?? []).contains(where: { $0.playerID == line.id && $0.injuredRound < game.round && game.round < $0.returnRound }) else { return false }
            }
            guard lines.reduce(0,{ $0+$1.stats.points }) == score else { return false }
        }
        return true
    }
    @discardableResult public mutating func record(id:String, userPoints:Int, opponentPoints:Int, userBox:RecordedGameBox? = nil) -> Bool {
        guard phase != .complete, (0...9999).contains(userPoints), (0...9999).contains(opponentPoints), userPoints != opponentPoints, let i = games.firstIndex(where: { $0.id == id && $0.round == round && $0.involves(user) && $0.winner == nil }) else { return false }
        let home = games[i].home == user
        let hs = home ? userPoints:opponentPoints, ascore = home ? opponentPoints:userPoints
        if let userBox {
            let box = home ? userBox : RecordedGameBox(home:userBox.away,away:userBox.home)
            guard validBox(box,game:games[i],homeScore:hs,awayScore:ascore) else { return false }
            games[i].boxScore = box
        }
        games[i].homeScore = hs; games[i].awayScore = ascore; games[i].played = true; return true
    }
    public mutating func simulateRound(depthCharts:[String:[String:String]] = [:]) {
        guard phase != .complete else { return }
        let schoolsByID = Dictionary(uniqueKeysWithValues:league.schools.map { ($0.id,(injuriesAreEnabled || !redshirts.isEmpty) ? (availableSchool($0.id) ?? $0) : $0) })
        for i in games.indices where games[i].round == round && games[i].winner == nil {
            let g = games[i], h = schoolsByID[g.home]!, a = schoolsByID[g.away]!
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
        generateInjuries(after:done)
        if isExpanded { advanceExpanded(done); return }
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
    private mutating func advanceExpanded(_ done:[SeasonGame]) {
        switch phase {
        case .regular:
            round += 1
            guard round == 27 else { return }
            phase = .conference
            for c in league.conferences {
                let seeds = standings(c).map(\.id)
                // 8-team leagues wait for the quarterfinals. Larger leagues
                // play down to eight with their highest seeds receiving byes.
                let first = 16-seeds.count
                if first < 8 {
                    for i in first..<8 {
                        add(round,seeds[i],seeds[15-i],phase,c)
                    }
                }
            }
        case .conference:
            round += 1
            if round == 28 {
                for c in league.conferences {
                    var seeds = standings(c).map(\.id)
                    for i in 0..<8 {
                        if let g = done.first(where: { $0.bracket == c && $0.home == seeds[i] }), let winner = g.winner {
                            seeds[i] = winner
                        }
                    }
                    for (a,b) in [(0,7),(3,4),(1,6),(2,5)] { add(round,seeds[a],seeds[b],phase,c) }
                }
            } else if round == 31 {
                for g in done { conferenceChampions[g.bracket] = g.winner! }
                let ranked = rankings().map(\.id)
                let champs = Set(conferenceChampions.values)
                let atLarge = ranked.filter { !champs.contains($0) }.prefix(36)
                let field = champs.union(atLarge)
                nationalSeeds = ranked.filter { field.contains($0) }
                phase = .national
                let lowChamps = Array(ranked.filter { champs.contains($0) }.suffix(4))
                let lowAtLarge = Array(atLarge.suffix(4))
                for group in [lowChamps,lowAtLarge] {
                    add(round,group[0],group[3],phase,"National")
                    add(round,group[1],group[2],phase,"National")
                }
            } else {
                for c in league.conferences { advance(done.filter { $0.bracket == c },c) }
            }
        case .national:
            if round == 31 {
                let losers = Set(done.compactMap { game -> String? in
                    guard let winner = game.winner else { return nil }
                    return winner == game.home ? game.away : game.home
                })
                let field = nationalSeeds.filter { !losers.contains($0) }
                round += 1
                // Standard seeded bracket order; adjacent games feed each other.
                var order = [1,2]
                while order.count < 64 {
                    let next = order.count * 2 + 1
                    order = order.flatMap { [$0,next-$0] }
                }
                for i in stride(from:0,to:order.count,by:2) {
                    add(round,field[order[i]-1],field[order[i+1]-1],phase,"National")
                }
            } else if done.count == 1 {
                champion = done[0].winner; phase = .complete
            } else { round += 1; advance(done,"National") }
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
    func validateCampaignRoster(allowExpanded:Bool = false) throws {
        let schoolIDs = Set(schools.map(\.id))
        let sizes = conferences.map { c in schools.filter { $0.conference == c }.count }.sorted()
        let legacy = schools.count == 32 && schoolIDs == Set(League.generate().schools.map(\.id))
            && sizes == Array(repeating:8,count:4)
        let expanded = allowExpanded && schools.count == 364
            && schoolIDs == Set(League.generateExpanded().schools.map(\.id))
            && sizes == Array(repeating:8,count:4) + Array(repeating:11,count:4) + Array(repeating:12,count:24)
        guard legacy || expanded else { throw SaveValidationError.invalid }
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
        try league.validateCampaignRoster(allowExpanded:true)
        let lastRound = isExpanded ? 37 : 33
        let maximumGames = isExpanded ? 5131 : 459
        guard league.school(user) != nil, (1...lastRound).contains(round), games.count <= maximumGames,
              Set(games.map(\.id)).count == games.count else { throw SaveValidationError.invalid }
        let schoolIDs = Set(league.schools.map(\.id))
        guard medicalStaffTier.map({ injuriesAreEnabled && (1...3).contains($0) }) ?? true else { throw SaveValidationError.invalid }
        if !redshirts.isEmpty {
            guard let school = league.school(user), redshirts.isSubset(of:Set(school.roster.filter { $0.year != .senior }.map(\.id))) else { throw SaveValidationError.invalid }
            let eligible = school.roster.filter { !redshirts.contains($0.id) }
            guard eligible.count >= 8,
                  Position.allCases.allSatisfy({ pos in eligible.contains { $0.position == pos } }) else { throw SaveValidationError.invalid }
        }
        if let history = injuryHistory {
            guard injuriesAreEnabled, history.count <= games.count*2,
                  Set(history.map(\.id)).count == history.count else { throw SaveValidationError.invalid }
            let rosters = Dictionary(uniqueKeysWithValues:league.schools.map { ($0.id,Set($0.roster.map(\.id))) })
            for injury in history {
                guard rosters[injury.schoolID]?.contains(injury.playerID) == true,
                      !redshirts.contains(injury.playerID),
                      (1...lastRound).contains(injury.injuredRound),
                      injury.injuredRound < round || phase == .complete,
                      (injury.type == .majorKnee
                       ? (1...7).contains(injury.injuredRound) && injury.returnRound == 38
                       : (2...6).contains(injury.returnRound-injury.injuredRound)) else { throw SaveValidationError.invalid }
            }
            for team in league.schools {
                let available = availableSchool(team.id)?.roster ?? []
                guard Position.allCases.allSatisfy({ pos in available.contains { $0.position == pos } }) else { throw SaveValidationError.invalid }
            }
        }
        guard medicalRedshirts.isDisjoint(with:redshirts),
              medicalRedshirts.allSatisfy({ medicalRedshirtEligible($0) }) else { throw SaveValidationError.invalid }
        for g in games {
            guard g.home != g.away, schoolIDs.contains(g.home), schoolIDs.contains(g.away) else { throw SaveValidationError.invalid }
            switch (g.homeScore,g.awayScore) {
            case (nil,nil): if g.played { throw SaveValidationError.invalid }
            case let (h?,a?): if !(0...9999).contains(h) || !(0...9999).contains(a) || h == a { throw SaveValidationError.invalid }
            default: throw SaveValidationError.invalid
            }
            if g.played && !g.involves(user) { throw SaveValidationError.invalid }
            if let box = g.boxScore {
                guard g.played, let hs = g.homeScore, let ascore = g.awayScore,
                      validBox(box,game:g,homeScore:hs,awayScore:ascore) else { throw SaveValidationError.invalid }
            }
        }
        // Rebuild the bracket from recorded outcomes, never generate replacement scores.
        let byID = Dictionary(uniqueKeysWithValues: games.map { ($0.id,$0) })
        var replay = Season(league:league,user:user,seed:seed)
        while true {
            let current = replay.current
            let indices = Dictionary(uniqueKeysWithValues:replay.games.indices.filter { replay.games[$0].round == replay.round }.map { (replay.games[$0].id,$0) })
            guard !current.isEmpty else { throw SaveValidationError.invalid }
            for g in current {
                guard let stored = byID[g.id], g.round == stored.round, g.home == stored.home,
                      g.away == stored.away, g.phase == stored.phase, g.bracket == stored.bracket,
                      let i = indices[g.id] else { throw SaveValidationError.invalid }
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


/// Standalone arcade objectives; never write a campaign result.
public enum ArcadeChallenge: String, CaseIterable, Identifiable {
    case quickWin, sharpshooter, lockdown, playmaker, rivalry, championship, comeback, lastShot, cleanGame, glassCleaner, scoringMachine
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .quickWin: return "Quick King"
        case .sharpshooter: return "Downtown Danger"
        case .lockdown: return "Lockdown"
        case .playmaker: return "Assist Machine"
        case .rivalry: return "Rivalry Rumble"
        case .championship: return "Crown on the Line"
        case .comeback: return "Miracle Minute"
        case .lastShot: return "Ice in Your Veins"
        case .cleanGame: return "Safe Hands"
        case .glassCleaner: return "Glass Cleaner"
        case .scoringMachine: return "Bucket Factory"
        }
    }
    public var objective: String {
        switch self {
        case .quickWin: return "Win a quick game."
        case .sharpshooter: return "Make at least two three-pointers and win."
        case .lockdown: return "Record at least two steals and win."
        case .playmaker: return "Record at least two assists and win."
        case .rivalry: return "Beat your featured conference rival."
        case .championship: return "Win a standalone championship showcase."
        case .comeback: return "Erase an eight-point deficit in the final minute and win in regulation."
        case .lastShot: return "Down two with eight seconds left. Win before the horn."
        case .cleanGame: return "Win with no player turnovers."
        case .glassCleaner: return "Grab at least three rebounds and win."
        case .scoringMachine: return "Score at least 12 points and win."
        }
    }
    public var halfSeconds: Int {
        switch self {
        case .quickWin: return 30
        case .sharpshooter,.lockdown,.playmaker,.rivalry: return 45
        case .championship,.comeback,.cleanGame,.glassCleaner,.scoringMachine: return 60
        case .lastShot: return 8
        }
    }
    public var stage: MatchStage { self == .championship ? .nationalFinal : .exhibition }
    public var scenario: ArcadeScenario? {
        switch self {
        case .comeback: return .comeback
        case .lastShot: return .lastShot
        default: return nil
        }
    }
    public var durationLabel: String {
        scenario == nil ? "\(halfSeconds)s halves" : "\(halfSeconds)s remaining"
    }
    public func progress(home:Int,away:Int,box:RecordedGameBox) -> String {
        let stats = totals(box)
        switch self {
        case .sharpshooter: return "\(max(0,stats.points-2*stats.makes-stats.freeThrowsMade))/2 threes"
        case .lockdown: return "\(stats.steals)/2 steals"
        case .playmaker: return "\(stats.assists)/2 assists"
        case .cleanGame: return "\(stats.turnovers) turnovers • target 0"
        case .glassCleaner: return "\(stats.rebounds)/3 rebounds"
        case .scoringMachine: return "\(home)/12 points"
        default: return home > away ? "Victory" : "Win required"
        }
    }
    private func totals(_ box:RecordedGameBox) -> PlayerBox {
        var total = PlayerBox()
        for row in box.home { total.add(row.stats) }
        return total
    }
    public func completed(home:Int,away:Int,box:RecordedGameBox) -> Bool {
        guard home > away else { return false }
        let stats = totals(box)
        switch self {
        case .sharpshooter: return stats.points-2*stats.makes-stats.freeThrowsMade >= 2
        case .lockdown: return stats.steals >= 2
        case .playmaker: return stats.assists >= 2
        case .cleanGame: return stats.turnovers == 0
        case .glassCleaner: return stats.rebounds >= 3
        case .scoringMachine: return home >= 12
        default: return true
        }
    }
}


/// Fixed initial conditions for arcade-only late-game scenarios.
public enum ArcadeScenario: String, CaseIterable {
    case comeback, lastShot
    public var homeScore: Int { self == .comeback ? 52 : 68 }
    public var awayScore: Int { self == .comeback ? 60 : 70 }
    public var seconds: Double { self == .comeback ? 60 : 8 }
}


public enum ArcadeMedal: Int, Codable, CaseIterable, Comparable {
    case bronze = 1, silver = 2, gold = 3
    public static func < (lhs:Self,rhs:Self) -> Bool { lhs.rawValue < rhs.rawValue }
    public var title: String {
        switch self { case .bronze: return "Bronze"; case .silver: return "Silver"; case .gold: return "Gold" }
    }
    public init(difficulty: Difficulty) {
        switch difficulty { case .rookie: self = .bronze; case .standard: self = .silver; case .expert: self = .gold }
    }
}
public struct ArcadeMedalBook: Codable, Equatable {
    public private(set) var best: [String:ArcadeMedal] = [:]
    public init() {}
    public mutating func importLegacy(_ ids:Set<String>) {
        for challenge in ArcadeChallenge.allCases where ids.contains(challenge.id) && best[challenge.id] == nil {
            best[challenge.id] = .bronze
        }
    }
    @discardableResult public mutating func award(_ challenge:ArcadeChallenge,difficulty:Difficulty,home:Int,away:Int,box:RecordedGameBox) -> ArcadeMedal? {
        guard challenge.completed(home:home,away:away,box:box) else { return nil }
        let medal = ArcadeMedal(difficulty:difficulty)
        if let old = best[challenge.id], old >= medal { return nil }
        best[challenge.id] = medal
        return medal
    }
    public var medalPoints: Int {
        ArcadeChallenge.allCases.reduce(0) { $0 + (best[$1.id]?.rawValue ?? 0) }
    }
}


/// Best progress from actual campaign saves, including their simulated results.
/// Separate from on-court achievements and compatible with existing saves.
public enum CampaignAchievement: String, CaseIterable, Identifiable {
    case seasonTen, seasonTwenty, tournamentBid, conferenceTitle, nationalTitle, seasonComplete
    case scoutTen, offerFive, commitment, recruitingClass, signingFive, coachingFifty, coachingHundred, dynastyFive, hallOfFame
    case collegeCommit, collegeDebut, careerHundred, careerFiveHundred, careerThousand, careerAssistHundred, careerReboundHundred, careerStarter, graduate
    public var id: String { rawValue }
    public var category: String {
        switch self {
        case .seasonTen,.seasonTwenty,.tournamentBid,.conferenceTitle,.nationalTitle,.seasonComplete: return "Season & tournaments"
        case .scoutTen,.offerFive,.commitment,.recruitingClass,.signingFive,.coachingFifty,.coachingHundred,.dynastyFive,.hallOfFame: return "Dynasty"
        default: return "Player Career"
        }
    }
    public var title: String {
        switch self {
        case .seasonTen: return "Winning Culture"
        case .seasonTwenty: return "Twenty Wins"
        case .tournamentBid: return "Going Dancing"
        case .conferenceTitle: return "Conference Royalty"
        case .nationalTitle: return "Campus Kings"
        case .seasonComplete: return "Season Survivor"
        case .scoutTen: return "Talent Scout"
        case .offerFive: return "Scholarship Season"
        case .commitment: return "First Commitment"
        case .recruitingClass: return "Class Builder"
        case .signingFive: return "Fab Five"
        case .coachingFifty: return "Bench Boss"
        case .coachingHundred: return "Coaching Century"
        case .dynastyFive: return "Five-Year Plan"
        case .hallOfFame: return "Immortal"
        case .collegeCommit: return "College Bound"
        case .collegeDebut: return "Fresh Face"
        case .careerHundred: return "Century Scorer"
        case .careerFiveHundred: return "Five Hundred Club"
        case .careerThousand: return "Thousand Point Club"
        case .careerAssistHundred: return "Career Playmaker"
        case .careerReboundHundred: return "Career Glass Cleaner"
        case .careerStarter: return "Coach's Trust"
        case .graduate: return "Cap and Gown"
        }
    }
    public var target: Int {
        switch self {
        case .seasonTen,.scoutTen: return 10
        case .seasonTwenty: return 20
        case .offerFive,.signingFive,.dynastyFive: return 5
        case .coachingFifty: return 50
        case .coachingHundred,.careerHundred,.careerAssistHundred,.careerReboundHundred: return 100
        case .careerFiveHundred: return 500
        case .careerThousand: return 1000
        case .careerStarter: return 60
        default: return 1
        }
    }
    public var detail: String {
        switch self {
        case .seasonTen,.seasonTwenty: return "Season wins"
        case .tournamentBid: return "National tournament bid"
        case .conferenceTitle: return "Conference championship"
        case .nationalTitle: return "National championship"
        case .seasonComplete: return "Completed season"
        case .scoutTen: return "Scouted recruits in a class"
        case .offerFive: return "Scholarship offers in a class"
        case .commitment: return "Early recruiting commitment"
        case .recruitingClass,.signingFive: return "Signed recruits in a class"
        case .coachingFifty,.coachingHundred: return "Coaching career wins"
        case .dynastyFive: return "Completed dynasty years"
        case .hallOfFame: return "Hall of Fame entries"
        case .collegeCommit: return "College commitment"
        case .collegeDebut: return "Career games"
        case .careerHundred,.careerFiveHundred,.careerThousand: return "Individual career points"
        case .careerAssistHundred: return "Individual career assists"
        case .careerReboundHundred: return "Individual career rebounds"
        case .careerStarter: return "Coach trust"
        case .graduate: return "Graduation"
        }
    }
}
public struct CampaignAchievementBook: Codable, Equatable {
    public private(set) var best: [String:Int] = [:]
    public init() {}
    public func progress(_ a:CampaignAchievement) -> Int { min(a.target,max(0,best[a.id] ?? 0)) }
    public var unlockedCount: Int { CampaignAchievement.allCases.filter { progress($0) == $0.target }.count }
    @discardableResult public mutating func observe(_ values:[CampaignAchievement:Int]) -> [String] {
        var unlocked:[String] = [], halfway:[String] = []
        for a in CampaignAchievement.allCases {
            guard let value = values[a] else { continue }
            let old = progress(a), next = min(a.target,max(old,value))
            guard next > old else { continue }
            best[a.id] = next
            if next == a.target { unlocked.append("Unlocked • " + a.title) }
            else if a.target >= 3 && old < (a.target+1)/2 && next >= (a.target+1)/2 {
                halfway.append("Progress • \(a.title) \(next)/\(a.target)")
            }
        }
        return unlocked + halfway
    }
    public static func seasonValues(_ s:Season) -> [CampaignAchievement:Int] {
        let wins = s.records()[s.user]?.wins ?? 0
        return [.seasonTen:wins,.seasonTwenty:wins,.tournamentBid:s.nationalSeeds.contains(s.user) ? 1 : 0,
                .conferenceTitle:s.conferenceChampions.values.contains(s.user) ? 1 : 0,
                .nationalTitle:s.champion == s.user ? 1 : 0,.seasonComplete:s.phase == .complete ? 1 : 0]
    }
    public static func dynastyValues(_ d:Dynasty) -> [CampaignAchievement:Int] {
        var values = seasonValues(d.season)
        let signed = d.history.map { $0.signed.count }.max() ?? 0
        values[.scoutTen] = d.board.values.filter(\.scouted).count
        values[.offerFive] = d.board.values.filter(\.offered).count
        values[.commitment] = d.board.values.filter { $0.committedRound != nil }.count
        values[.recruitingClass] = signed; values[.signingFive] = signed
        values[.coachingFifty] = d.careerWins; values[.coachingHundred] = d.careerWins
        values[.dynastyFive] = d.history.count
        values[.hallOfFame] = d.hallOfFame?.count ?? 0
        return values
    }
    public static func careerValues(_ c:PlayerCareer) -> [CampaignAchievement:Int] {
        var values = c.season.map { seasonValues($0) } ?? [:]
        let stats = c.total
        values[.collegeCommit] = c.schoolID == nil ? 0 : 1
        values[.collegeDebut] = c.results.count
        values[.careerHundred] = stats.points; values[.careerFiveHundred] = stats.points; values[.careerThousand] = stats.points
        values[.careerAssistHundred] = stats.assists; values[.careerReboundHundred] = stats.rebounds
        values[.careerStarter] = c.coachTrust; values[.graduate] = c.graduated ? 1 : 0
        return values
    }
}


public struct LeagueTeamSummary: Identifiable, Equatable {
    public let record: TeamRecord
    public let homeWins:Int, homeLosses:Int, awayWins:Int, awayLosses:Int
    public let lastTenWins:Int, lastTenLosses:Int, streak:Int
    public var id: String { record.id }
    public var margin: Double { record.ppg-record.oppg }
}
public enum LeagueStatCategory: String, CaseIterable {
    case scoring = "Points", rebounding = "Rebounds", assists = "Assists", steals = "Steals", threes = "Three-pointers"
    public func total(_ row: RecordedSeasonLine) -> Int {
        let s = row.stats
        switch self {
        case .scoring: return s.points
        case .rebounding: return s.rebounds
        case .assists: return s.assists
        case .steals: return s.steals
        case .threes: return max(0,s.points-2*s.makes-s.freeThrowsMade)
        }
    }
    public func average(_ row: RecordedSeasonLine) -> Double { row.games == 0 ? 0 : Double(total(row))/Double(row.games) }
}
public struct LeagueNewsStory: Identifiable, Equatable {
    public let id: String, round: Int, category: String, headline: String, detail: String
    public init(id:String,round:Int,category:String,headline:String,detail:String) { self.id = id; self.round = round; self.category = category; self.headline = headline; self.detail = detail }
}
extension Season {
    public func teamSummaries(regularOnly:Bool = true) -> [LeagueTeamSummary] {
        let records = records(regularOnly:regularOnly)
        var history:[String:[Bool]] = [:], homeW:[String:Int] = [:], homeL:[String:Int] = [:], awayW:[String:Int] = [:], awayL:[String:Int] = [:]
        for game in games where !regularOnly || game.phase == .regular {
            guard let winner = game.winner else { continue }
            let won = winner == game.home
            history[game.home,default:[]].append(won); history[game.away,default:[]].append(!won)
            if won { homeW[game.home,default:0] += 1; awayL[game.away,default:0] += 1 }
            else { homeL[game.home,default:0] += 1; awayW[game.away,default:0] += 1 }
        }
        return records.values.map { record in
            let results = history[record.id] ?? []
            let ten = results.suffix(10)
            let wins = ten.filter { $0 }.count
            let streak = results.last.map { last in results.reversed().prefix { $0 == last }.count * (last ? 1 : -1) } ?? 0
            return LeagueTeamSummary(record:record,homeWins:homeW[record.id] ?? 0,homeLosses:homeL[record.id] ?? 0,
                awayWins:awayW[record.id] ?? 0,awayLosses:awayL[record.id] ?? 0,
                lastTenWins:wins,lastTenLosses:ten.count-wins,streak:streak)
        }.sorted { $0.id < $1.id }
    }
    public func recordedLeaders(_ category:LeagueStatCategory,conference:String? = nil) -> [RecordedSeasonLine] {
        let ids = conference.map { conference in Set(league.schools.filter { $0.conference == conference }.map(\.id)) }
        return recordedPlayerStats().filter { row in ids?.contains(row.schoolID) ?? true }.sorted { a,b in
            let av = category.average(a), bv = category.average(b)
            return av == bv ? a.id < b.id : av > bv
        }
    }
    /// Deterministic headlines from saved results; never calls external news services.
    public func leagueNews(limit:Int = 30) -> [LeagueNewsStory] {
        guard limit > 0 else { return [] }
        let names = Dictionary(uniqueKeysWithValues:league.schools.map { ($0.id,$0.name) })
        let completed = games.filter { $0.winner != nil }
        var stories:[LeagueNewsStory] = []
        let latest = completed.map(\.round).max() ?? 0
        let priorRanks = Dictionary(uniqueKeysWithValues:rankings(throughRound:latest-1).enumerated().map { ($0.element.id,$0.offset+1) })
        let rivals = Dictionary(uniqueKeysWithValues:league.schools.compactMap { school in league.featuredRival(for:school.id).map { (school.id,$0.id) } })
        for game in completed {
            guard let h = game.homeScore, let a = game.awayScore, let winner = game.winner else { continue }
            let loser = winner == game.home ? game.away : game.home
            let w = names[winner] ?? winner, l = names[loser] ?? loser
            let margin = abs(h-a), stage = game.stage(expanded:isExpanded)
            let headline: String
            let category: String
            if stage == .nationalFinal { headline = "\(w) claims the national crown"; category = "Championship" }
            else if stage == .conferenceFinal { headline = "\(w) wins the \(game.bracket) championship"; category = "Championship" }
            else if game.round == latest, let wr = priorRanks[winner], let lr = priorRanks[loser], lr <= 25, wr-lr >= 10 {
                headline = "\(w) shocks No. \(lr) \(l)"; category = "Upset alert"
            }
            else if game.phase == .national { headline = "\(w) advances past \(l)"; category = "National tournament" }
            else if rivals[winner] == loser || rivals[loser] == winner { headline = "\(w) takes rivalry bragging rights over \(l)"; category = "Rivalry" }
            else if margin <= 3 { headline = "\(w) edges \(l) in a thriller"; category = "Close finish" }
            else if margin >= 20 { headline = "\(w) dominates \(l)"; category = "Statement win" }
            else if game.involves(user) { headline = "\(w) defeats \(l)"; category = "Your program" }
            else { continue }
            stories.append(LeagueNewsStory(id:"game-"+game.id,round:game.round,category:category,headline:headline,
                detail:"\(w) \(max(h,a)) – \(min(h,a)) \(l) • \(game.played ? "Played" : "Simulated")"))
        }
        if !nationalSeeds.isEmpty {
            stories.append(LeagueNewsStory(id:"selection",round:completed.filter { $0.phase == .conference }.map(\.round).max() ?? round,
                category:"Selection",headline:"The national tournament field is set",detail:"\(nationalSeeds.count) teams selected • \(nationalSeeds.contains(user) ? "Your program is in" : "Your program missed the field")"))
        }
        for injury in injuryHistory ?? [] {
            guard injury.schoolID == user else { continue }
            let player = league.school(injury.schoolID)?.roster.first { $0.id == injury.playerID }?.name ?? injury.playerID
            stories.append(LeagueNewsStory(id:"injury-"+injury.id,round:injury.injuredRound,category:"Injury report",headline:"\(player) suffers \(injury.type.rawValue.lowercased())",detail:names[injury.schoolID] ?? injury.schoolID))
        }
        if latest > 0 {
            for movement in rankingMovement().filter({ $0.change >= 5 }).prefix(3) {
                stories.append(LeagueNewsStory(id:"poll-\(latest)-\(movement.id)",round:latest,category:"Poll watch",
                    headline:"\(names[movement.id] ?? movement.id) climbs to No. \(movement.rank)",detail:"Up \(movement.change) spots from the previous round"))
            }
        }
        return Array(stories.sorted { a,b in
            if a.round != b.round { return a.round > b.round }
            let priority = ["Championship":0,"Selection":1,"Upset alert":2,"Poll watch":3,"Rivalry":4,"Your program":5]
            let ap = priority[a.category] ?? 6, bp = priority[b.category] ?? 6
            return ap == bp ? a.id < b.id : ap < bp
        }.prefix(limit))
    }
}


public struct LeagueRankingMovement: Identifiable, Equatable {
    public let id:String, rank:Int, previousRank:Int
    public var change:Int { previousRank-rank }
}
public struct TournamentProjection: Identifiable, Equatable {
    public let id:String, rank:Int, status:String
}
extension Season {
    public func rankingMovement() -> [LeagueRankingMovement] {
        let latest = games.filter { $0.winner != nil }.map(\.round).max() ?? 0
        let prior = Dictionary(uniqueKeysWithValues:rankings(throughRound:latest-1).enumerated().map { ($0.element.id,$0.offset+1) })
        return rankings().prefix(25).enumerated().map {
            LeagueRankingMovement(id:$0.element.id,rank:$0.offset+1,previousRank:prior[$0.element.id] ?? $0.offset+1)
        }
    }
    /// Uses the game's field sizes and automatic-bid rules. Before selection,
    /// current conference leaders stand in for unknown tournament champions.
    public func tournamentProjection() -> [TournamentProjection] {
        let ranked = rankings().map(\.id)
        let fieldSize = isExpanded ? 68 : 16
        if !nationalSeeds.isEmpty {
            return nationalSeeds.enumerated().map { TournamentProjection(id:$0.element,rank:$0.offset+1,status:"Selected") }
        }
        let records = records(regularOnly:true)
        let groups = Dictionary(grouping:league.schools,by:\.conference)
        let auto = Set(league.conferences.compactMap { conf -> String? in
            if let champion = conferenceChampions[conf] { return champion }
            return groups[conf]?.compactMap { records[$0.id] }.sorted {
                if $0.confWins != $1.confWins { return $0.confWins > $1.confWins }
                if $0.pct != $1.pct { return $0.pct > $1.pct }
                return $0.id < $1.id
            }.first?.id
        })
        let atLarge = ranked.filter { !auto.contains($0) }
        let field = auto.union(atLarge.prefix(max(0,fieldSize-auto.count)))
        let projected = ranked.filter { field.contains($0) }
        var result = projected.enumerated().map {
            TournamentProjection(id:$0.element,rank:$0.offset+1,status:auto.contains($0.element) ? "Projected automatic bid" : "Projected at-large")
        }
        result += atLarge.filter { !field.contains($0) }.prefix(4).enumerated().map {
            TournamentProjection(id:$0.element,rank:fieldSize+$0.offset+1,status:"Bubble • first teams out")
        }
        return result
    }
    /// Scoring race, not an official player-of-the-year prediction.
    public func scoringRace() -> [SeasonScoringLine] {
        Array(estimatedScoring().filter { $0.games > 0 }.sorted {
            $0.ppg == $1.ppg ? $0.id < $1.id : $0.ppg > $1.ppg
        }.prefix(10))
    }
}


public struct SchoolPollEntry: Identifiable, Codable, Equatable {
    public let round:Int, rank:Int
    public var id:Int { round }
}
public struct SchoolGameRecord: Identifiable, Codable, Equatable {
    public let id:String, round:Int, opponent:String, scored:Int, allowed:Int
    public var won:Bool { scored > allowed }
    public var margin:Int { scored-allowed }
}
public struct SchoolSeasonArchive: Codable, Equatable, Identifiable {
    public let id:String, wins:Int, losses:Int, finalRank:Int
    public let mostPoints:SchoolGameRecord?, biggestWin:SchoolGameRecord?
    public let rivalryGames:[SchoolGameRecord]
}
extension Season {
    public func schoolGameRecords(_ schoolID:String) -> [SchoolGameRecord] {
        games.compactMap { game in
            guard game.involves(schoolID), let h = game.homeScore, let a = game.awayScore else { return nil }
            let home = game.home == schoolID
            return SchoolGameRecord(id:game.id,round:game.round,opponent:home ? game.away : game.home,scored:home ? h : a,allowed:home ? a : h)
        }
    }
    public func schoolPollHistory(_ schoolID:String) -> [SchoolPollEntry] {
        guard league.school(schoolID) != nil else { return [] }
        let rounds = [0] + Set(games.filter { $0.winner != nil }.map(\.round)).sorted()
        return rounds.compactMap { round in
            guard let index = rankings(throughRound:round).firstIndex(where: { $0.id == schoolID }) else { return nil }
            return SchoolPollEntry(round:round,rank:index+1)
        }
    }
    public func schoolSeasonArchives() -> [SchoolSeasonArchive] {
        let ranks = Dictionary(uniqueKeysWithValues:rankings().enumerated().map { ($0.element.id,$0.offset+1) })
        let records = records()
        var logs:[String:[SchoolGameRecord]] = [:]
        for game in games {
            guard let h = game.homeScore, let a = game.awayScore else { continue }
            logs[game.home,default:[]].append(SchoolGameRecord(id:game.id,round:game.round,opponent:game.away,scored:h,allowed:a))
            logs[game.away,default:[]].append(SchoolGameRecord(id:game.id,round:game.round,opponent:game.home,scored:a,allowed:h))
        }
        return league.schools.map { school in
            let rows = logs[school.id] ?? []
            let rival = league.featuredRival(for:school.id)?.id
            return SchoolSeasonArchive(id:school.id,wins:records[school.id]?.wins ?? 0,losses:records[school.id]?.losses ?? 0,
                finalRank:ranks[school.id] ?? 0,
                mostPoints:rows.max { $0.scored == $1.scored ? $0.id > $1.id : $0.scored < $1.scored },
                biggestWin:rows.filter(\.won).max { $0.margin == $1.margin ? $0.id > $1.id : $0.margin < $1.margin },
                rivalryGames:rows.filter { $0.opponent == rival })
        }
    }
}
