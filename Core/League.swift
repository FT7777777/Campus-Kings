import Foundation

public enum Position: String, CaseIterable, Codable { case pg = "PG", sg = "SG", sf = "SF", pf = "PF", c = "C" }
public enum ClassYear: String, CaseIterable, Codable { case freshman = "FR", sophomore = "SO", junior = "JR", senior = "SR" }
public struct Prospect: Identifiable, Codable, Equatable {
    public let id: String
    public var name: String, number: Int, position: Position, year: ClassYear
    public var height: Int, shooting: Int, speed: Int, defense: Int, potential: Int
    public var overall: Int { (shooting + speed + defense) / 3 }
    public var heightLabel: String { "\(height / 12)'\(height % 12)\"" }
}
public struct School: Identifiable, Codable, Equatable {
    public let id: String
    public var name: String, mascot: String, abbreviation: String, conference: String
    public var primary: UInt32, secondary: UInt32, prestige: Int
    public var roster: [Prospect]
    public var fullName: String { "\(name) \(mascot)" }
    public var starters: [Prospect] { lineup(overrides: [:]) }
    public var overall: Int { starters.map(\.overall).reduce(0,+) / 5 }
    /// Position order is stable; a valid manually selected starter is promoted
    /// ahead of the remaining players, who are ordered by overall and ID.
    public func depthChart(overrides: [String:String] = [:]) -> [Position:[Prospect]] {
        Dictionary(uniqueKeysWithValues: Position.allCases.map { pos in
            var eligible = roster.filter { $0.position == pos }.sorted {
                $0.overall == $1.overall ? $0.id < $1.id : $0.overall > $1.overall
            }
            if let selected = overrides[pos.rawValue],
               let index = eligible.firstIndex(where: { $0.id == selected }) {
                let starter = eligible.remove(at: index)
                eligible.insert(starter, at: 0)
            }
            return (pos, eligible)
        })
    }
    public func lineup(overrides: [String:String]) -> [Prospect] {
        let chart = depthChart(overrides: overrides)
        return Position.allCases.map { chart[$0]!.first! }
    }
    /// All non-starters, grouped by position in depth order.
    public func bench(overrides: [String:String] = [:]) -> [Prospect] {
        let chart = depthChart(overrides: overrides)
        return Position.allCases.flatMap { Array((chart[$0] ?? []).dropFirst()) }
    }
}
public struct League: Codable, Equatable {
    public var schools: [School]
    public var conferences: [String] { Array(Set(schools.map(\.conference))).sorted() }
    public func school(_ id: String) -> School? { schools.first { $0.id == id } }
    /// Expanded universe with the original 32-school generator preserved.
    public static func generateExpanded(seed: UInt64 = 2027) -> League {
        var result = generate(seed:seed)
        let regions = ["Copper Coast","Northern Lakes","Bluewater","High Desert",
            "Pioneer Valley","Great Basin","Red River","Silver Plains",
            "Eastern Ridge","Cedar Country","Sunset Coast","Mountain Westland",
            "Old Dominion Valley","Gulf Highlands","Prairie Coast","Timber Country",
            "Granite Shore","Golden Prairie","Pine Highlands","Midland Rivers",
            "Far North","Canyon Country","Emerald Hills","South Atlantic",
            "Delta Valley","Western Range","Lake Country","Appalachian Foothills"]
        let towns = ["Alder","Beacon","Cobalt","Driftwood","Elm","Fairmont","Glen",
            "Hawthorn","Juniper","Kingsley","Laurel","Morrow"]
        let mascots = ["Ravens","Foxes","Mustangs","Hawks","Wolves","Bears","Otters","Owls",
            "Bison","Falcons","Herons","Condors","Panthers","Stallions","Eagles","Cougars"]
        let colors: [UInt32] = [0x2359A8,0xA92D43,0x247752,0x7648A4,0xAD692D,0x336B78,
            0x454B69,0xAE8A30,0x873F35,0x246F9E,0x516F42,0x744858]
        let first = ["Marcus","Eli","Jordan","Noah","Darius","Isaiah","Jalen","Miles","Adrian","Caleb",
            "Devin","Theo","Malik","Andre","Owen","Jayden","Micah","Luca","Nico","Cameron",
            "Aaron","Tyrese","Julian","Zion","Dante","Bryce"]
        let last = ["Walker","Brooks","Cole","Reed","Bennett","Hayes","Carter","Ellis","Grant","Foster",
            "Price","Hill","Rhodes","Sims","Harris","Banks","Davis","Morris","Ford","Young",
            "Parker","Lewis","Morgan","Wright","Stone","Wells","King","Hughes","Scott","Pierce"]
        let initials = ["A","D","J","M","R","T"]
        let positions: [Position] = [.pg,.sg,.sf,.pf,.c,.pg,.sg,.sf,.pf,.c,.pg,.sf]
        let numbers = [0,1,2,3,4,5,10,11,12,13,14,15,20,21,22,23,24,25,30,31,32,33,34,35,40,41,42,43,44,45,50,51,52,53,54,55]
        var rng = LeagueRNG(seed:seed &+ 0xC4A9B58D)
        let nameCapacity = first.count * last.count * initials.count
        let offset = Int(rng.next() % UInt64(nameCapacity))
        var serial = 0
        var schoolIndex = 0
        // 24 twelve-team conferences + 4 eleven-team conferences, in addition
        // to the original four eight-team conferences: 364 schools total.
        for (regionIndex,region) in regions.enumerated() {
            let count = regionIndex < 24 ? 12 : 11
            for townIndex in 0..<count {
                schoolIndex += 1
                let code = String(format:"X%03d",schoolIndex)
                let name = towns[townIndex] + " " + region
                let prestige = townIndex == 0 ? 5 : rng.int(1...4)
                var available = numbers
                var roster: [Prospect] = []
                for (i,pos) in positions.enumerated() {
                    // 109 is coprime to 4680, giving a collision-free name sequence
                    // without unbounded retry loops. Middle initials distinguish
                    // expanded names from the legacy two-part name pool.
                    let n = (offset + serial * 109) % nameCapacity
                    serial += 1
                    let playerName = first[n % first.count] + " " +
                        initials[(n / first.count) % initials.count] + ". " +
                        last[n / (first.count * initials.count)]
                    let number = available.remove(at:rng.int(0...(available.count-1)))
                    let y = rng.int(0...3), p = Position.allCases.firstIndex(of:pos)!
                    let base = 55 + prestige * 4 + y * 2 + rng.int(-8...8)
                    func cap(_ v:Int) -> Int { min(99,max(35,v)) }
                    let shooting = cap(base + [5,9,3,-4,-8][p] + rng.int(-8...8))
                    let speed = cap(base + [12,8,2,-5,-10][p] + rng.int(-8...8))
                    let defense = cap(base + [-2,0,4,6,8][p] + rng.int(-8...8))
                    let potential = max((shooting+speed+defense)/3,cap(base + rng.int(4...20)))
                    roster.append(Prospect(id:"\(code)-\(i)",name:playerName,number:number,
                        position:pos,year:ClassYear.allCases[y],height:[73,76,79,81,84][p]+rng.int(-2...2),
                        shooting:shooting,speed:speed,defense:defense,potential:potential))
                }
                result.schools.append(School(id:code,name:name,mascot:mascots[(regionIndex+townIndex)%mascots.count],
                    abbreviation:code,conference:region,primary:colors[(regionIndex+townIndex)%colors.count],
                    secondary:0xF5F0E5,prestige:prestige,roster:roster))
            }
        }
        return result
    }
    public static func generate(seed: UInt64 = 2027) -> League {
        let groups: [(String,[(String,String,String,UInt32)])] = [
            ("Atlantic", [("Northbridge","Falcons","NBR",0x2259BC),("Port Sterling","Mariners","PST",0x167E80),("Eastmere","Owls","EMR",0x7047A6),("Harborwick","Breakers","HBW",0x125C82),("Maple Coast","Foxes","MPC",0xBC5924),("Stonehaven","Sentinels","SHV",0x44546D),("Briarfield","Bears","BRF",0x8A3D35),("Crown Point","Royals","CRP",0x713B99)]),
            ("Heartland", [("Ironwood","Bison","IRW",0x83471D),("Prairie Ridge","Mustangs","PRR",0x376C45),("Lakehurst","Lakers","LKH",0x2967B4),("Summit Plains","Hawks","SPL",0xA44336),("Clearfork","Coyotes","CLF",0x6F538D),("Ashford Valley","Wolves","ASV",0x4E697D),("Rivergate","Otters","RVG",0x138580),("Westfield Tech","Engineers","WFT",0x93641F)]),
            ("Pacific", [("Redwood State","Timberwolves","RWS",0xB52D47),("Cascadia Bay","Orcas","CBY",0x24717D),("Sierra Crest","Condors","SCR",0x7848B0),("Pacific Mesa","Roadrunners","PMS",0xBA6827),("Golden Bluff","Bears","GBF",0x886F18),("Seabrook Tech","Tritons","SBT",0x2957A4),("Rainier Valley","Elk","RVY",0x3A7953),("Silver Canyon","Bobcats","SVC",0x626C83)]),
            ("Southern", [("Magnolia State","Herons","MGS",0x6C3986),("Cypress Gulf","Gators","CYG",0x217749),("Pinecrest","Panthers","PNC",0x333E7B),("Oakwater","Ospreys","OKW",0xB35B26),("Blue Ridge Tech","Rams","BRT",0x3567AD),("Sunstone","Scorpions","SUN",0xB04147),("Southport","Sharks","SPT",0x107C8F),("Bayou Heights","Jaguars","BYH",0x775296)])
        ]
        let first = ["Marcus","Eli","Jordan","Noah","Darius","Isaiah","Jalen","Miles","Adrian","Caleb","Devin","Theo","Malik","Andre","Owen","Jayden","Micah","Luca","Nico","Cameron","Aaron","Tyrese","Julian","Zion","Dante","Bryce"]
        let last = ["Walker","Brooks","Cole","Reed","Bennett","Hayes","Carter","Ellis","Grant","Foster","Price","Hill","Rhodes","Sims","Harris","Banks","Davis","Morris","Ford","Young","Parker","Lewis","Morgan","Wright","Stone","Wells","King","Hughes","Scott","Pierce"]
        var random = LeagueRNG(seed: seed), schools: [School] = []
        var usedNames = Set<String>()
        for (conference,entries) in groups { for (name,mascot,code,color) in entries {
            let prestige = random.int(1...5)
            let positions: [Position] = [.pg,.sg,.sf,.pf,.c,.pg,.sg,.sf,.pf,.c,.pg,.sf]
            var roster: [Prospect] = [], numbers = Set<Int>()
            let allowedNumbers = [0,1,2,3,4,5,10,11,12,13,14,15,20,21,22,23,24,25,30,31,32,33,34,35,40,41,42,43,44,45,50,51,52,53,54,55]
            for (i,pos) in positions.enumerated() {
                var playerName = ""; repeat { playerName = first[random.int(0...first.count-1)] + " " + last[random.int(0...last.count-1)] } while !usedNames.insert(playerName).inserted
                var number = 0; repeat { number = allowedNumbers[random.int(0...allowedNumbers.count-1)] } while !numbers.insert(number).inserted
                let yearIndex = random.int(0...3), year = ClassYear.allCases[yearIndex], p = Position.allCases.firstIndex(of: pos)!
                let base = 55 + prestige*4 + yearIndex*2 + random.int(-8...8)
                func cap(_ v:Int)->Int { min(99,max(35,v)) }
                let shooting = cap(base + [5,9,3,-4,-8][p] + random.int(-8...8))
                let speed = cap(base + [12,8,2,-5,-10][p] + random.int(-8...8))
                let defense = cap(base + [-2,0,4,6,8][p] + random.int(-8...8))
                let potential = min(99,max((shooting+speed+defense)/3,base + random.int(4...20)))
                roster.append(Prospect(id:"\(code)-\(i)",name:playerName,number:number,position:pos,year:year,height:[73,76,79,81,84][p]+random.int(-2...2),shooting:shooting,speed:speed,defense:defense,potential:potential))
            }
            schools.append(School(id:code,name:name,mascot:mascot,abbreviation:code,conference:conference,primary:color,secondary:0xF5F0E5,prestige:prestige,roster:roster))
        }}
        return League(schools:schools)
    }
}
private struct LeagueRNG {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 { state &+= 0x9E3779B97F4A7C15; var z = state; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
    mutating func int(_ range: ClosedRange<Int>) -> Int { range.lowerBound + Int(next() % UInt64(range.count)) }
}
public enum ThumbSensitivity: String, Codable, CaseIterable {
    case precision = "Precision", balanced = "Balanced", responsive = "Responsive"
    public var travelMultiplier: Double {
        switch self {
        case .precision: return 1.25
        case .balanced: return 1
        case .responsive: return 0.80
        }
    }
}
public struct ExhibitionSettings: Codable, Equatable {
    public var homeID = "NBR", awayID = "RWS"
    public var depthCharts: [String:[String:String]] = [:]
    public var difficulty: Difficulty? = nil
    public var courtStyle: CourtStyle? = nil
    public var ballReward: CosmeticReward? = nil
    public var courtReward: CosmeticReward? = nil
    public var uniformReward: CosmeticReward? = nil
    public var exhibitionMinutes: Int? = nil
    public var soundEffects: Bool? = nil
    public var crowdAudio: Bool? = nil
    public var haptics: Bool? = nil
    public var leftHanded: Bool? = nil
    public var thumbSensitivity: ThumbSensitivity? = nil
    public var strongerControlContrast: Bool? = nil
    public var quickTapShooting: Bool? = nil
    public var reducedMotion: Bool? = nil
    public var effectiveMinutes: Int { [2,5,10,20].contains(exhibitionMinutes ?? 2) ? exhibitionMinutes ?? 2 : 2 }
    public init() {}
    public mutating func normalize(in league: League) {
        guard let first = league.schools.first else { return }
        if league.school(homeID) == nil { homeID = first.id }
        if league.school(awayID) == nil || homeID == awayID { awayID = league.schools.first { $0.id != homeID }?.id ?? homeID }
    }
}

public enum Difficulty: String, Codable, CaseIterable {
    case rookie = "Rookie", standard = "Standard", expert = "Expert"
    public var opponentRatingOffset: Double { self == .rookie ? -0.09 : self == .expert ? 0.09 : 0 }
}
public enum CourtStyle: String, Codable, CaseIterable {
    case classic = "Classic maple", light = "Light maple", dark = "Dark hardwood", team = "Team colors"
}
public enum LeagueValidationError: LocalizedError {
    case invalid(String)
    public var errorDescription: String? { if case .invalid(let message) = self { return message }; return nil }
}
public struct LeagueArchive: Codable {
    public let version: Int
    public let league: League
    public static let maximumBytes = 8_000_000
    public init(league: League) { version = league.schools.count == 364 ? 2 : 1; self.league = league }
    public static func load(_ data: Data) throws -> League {
        guard data.count <= maximumBytes else { throw LeagueValidationError.invalid("League file exceeds 8 MB.") }
        let archive = try JSONDecoder().decode(Self.self, from: data)
        guard (archive.version == 1 && archive.league.schools.count == 32 && data.count <= 2_000_000)
            || (archive.version == 2 && archive.league.schools.count == 364) else {
            throw LeagueValidationError.invalid("Unsupported league file version or size.")
        }
        try archive.league.validateCustomLeague()
        return archive.league
    }
    public func encode() throws -> Data {
        try league.validateCustomLeague()
        let encoder = JSONEncoder(); encoder.outputFormatting = version == 1 ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
        let data = try encoder.encode(self)
        guard data.count <= (version == 1 ? 2_000_000 : Self.maximumBytes) else { throw LeagueValidationError.invalid("League file exceeds size limit.") }
        return data
    }
}
extension League {
    public func validateCustomLeague() throws {
        func valid(_ s: String, _ max: Int) -> Bool { !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && s.count <= max && !s.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) } }
        func require(_ condition: Bool, _ message: String) throws { if !condition { throw LeagueValidationError.invalid(message) } }
        let expanded = schools.count == 364
        let reference = expanded ? League.generateExpanded() : League.generate()
        let expectedSizes = expanded ? Array(repeating:8,count:4) + Array(repeating:11,count:4) + Array(repeating:12,count:24) : Array(repeating:8,count:4)
        let sizes = conferences.map { c in schools.filter { $0.conference == c }.count }.sorted()
        try require(schools.count == reference.schools.count && Set(schools.map(\.id)) == Set(reference.schools.map(\.id)), "Keep the original school slots and IDs for this league format.")
        try require(sizes == expectedSizes && conferences.allSatisfy { valid($0,30) }, "Keep the conference sizes for this league format.")
        try require(Set(schools.map { $0.abbreviation.uppercased() }).count == schools.count, "School abbreviations must be unique.")
        var ids = Set<String>()
        for s in schools {
            try require(valid(s.name, 40) && valid(s.mascot, 30) && valid(s.abbreviation, 5), "Invalid school name, mascot or abbreviation: \(s.id).")
            try require((1...5).contains(s.prestige) && s.primary <= 0xFFFFFF && s.secondary <= 0xFFFFFF, "Invalid prestige or colors: \(s.name).")
            try require((5...12).contains(s.roster.count) && Position.allCases.allSatisfy { pos in s.roster.contains { $0.position == pos } }, "\(s.name) needs 5–12 players and every position.")
            try require(Set(s.roster.map(\.number)).count == s.roster.count, "Duplicate jersey numbers at \(s.name).")
            for p in s.roster {
                try require(valid(p.id, 60) && p.id != "CAREER-USER" && !p.id.hasPrefix("R-") && !p.id.hasPrefix("W-") && ids.insert(p.id).inserted, "Invalid or duplicate player ID.")
                try require(valid(p.name, 40) && (0...99).contains(p.number) && (65...90).contains(p.height), "Invalid player details at \(s.name).")
                try require([p.shooting,p.speed,p.defense,p.potential].allSatisfy { (35...99).contains($0) }, "Ratings must be between 35 and 99.")
                try require(p.potential >= p.overall, "Potential cannot be below overall: \(p.name).")
            }
        }
    }
    public mutating func renameConference(_ old: String, to new: String) throws {
        guard conferences.contains(old), old == new || !conferences.contains(new) else { throw LeagueValidationError.invalid("Choose a unique conference name.") }
        var copy = self
        for i in copy.schools.indices where copy.schools[i].conference == old { copy.schools[i].conference = new }
        try copy.validateCustomLeague(); self = copy
    }
    public mutating func swapConferences(_ first: String, _ second: String) throws {
        guard let a = schools.firstIndex(where: {$0.id == first}), let b = schools.firstIndex(where: {$0.id == second}), a != b else { throw LeagueValidationError.invalid("Select two different schools.") }
        let old = schools[a].conference; schools[a].conference = schools[b].conference; schools[b].conference = old
    }
}


/// Presentation-only identity; stable across roster changes and save decoding.
public struct SchoolIdentity: Equatable {
    public let founded: Int, capacity: Int, courtPattern: Int
    public let arena: String, tradition: String, mascotSymbol: String
}
extension School {
    public var identity: SchoolIdentity {
        var seed: UInt64 = 14695981039346656037
        for byte in id.utf8 { seed = (seed ^ UInt64(byte)) &* 1099511628211 }
        var rng = LeagueRNG(seed:seed)
        let founded = rng.int(1820...1975)
        let arenas = ["Fieldhouse","Pavilion","Coliseum","Events Center","Arena"]
        let arena = name + " " + arenas[rng.int(0...4)]
        let capacity = rng.int(24...216)*100
        let traditions = ["Rally towels at tip-off.","A victory bell on senior night.",
            "School-color banners before tip-off.","The fight song after rivalry wins.",
            "A mascot parade before home games.","A rolling clap in the final minute."]
        let tradition = traditions[rng.int(0...5)]
        let pattern = rng.int(0...3)
        let symbols = ["falcons":"🦅","hawks":"🦅","eagles":"🦅","ospreys":"🦅","owls":"🦉",
            "foxes":"🦊","bears":"🐻","wolves":"🐺","timberwolves":"🐺","coyotes":"🐺",
            "bison":"🦬","mustangs":"🐎","stallions":"🐎","otters":"🦦","orcas":"🐋",
            "gators":"🐊","panthers":"🐈‍⬛","cougars":"🐈‍⬛","bobcats":"🐈‍⬛","jaguars":"🐆",
            "rams":"🐏","elk":"🦌","sharks":"🦈","scorpions":"🦂","herons":"🐦",
            "condors":"🐦","roadrunners":"🐦","ravens":"🐦","royals":"👑","mariners":"⚓",
            "lakers":"⚓","breakers":"🌊","tritons":"🔱","sentinels":"🛡️","engineers":"⚙️"]
        return SchoolIdentity(founded:founded,capacity:capacity,courtPattern:pattern,arena:arena,
            tradition:tradition,mascotSymbol:symbols[mascot.lowercased()] ?? "🏀")
    }
}
extension League {
    public func featuredRival(for id: String) -> School? {
        guard let school = school(id) else { return nil }
        let peers = schools.filter { $0.conference == school.conference }.sorted { $0.id < $1.id }
        guard peers.count > 1, let i = peers.firstIndex(where: { $0.id == id }) else { return nil }
        return peers[i % 2 == 0 && i + 1 < peers.count ? i + 1 : i - 1]
    }
    /// Fictional analogues of large regional power leagues and mid-major leagues.
    /// Membership and existing conference IDs are unchanged.
    public func conferenceStyle(_ name: String) -> String {
        switch name {
        case "Atlantic": return "Atlantic power league"
        case "Heartland": return "Midwestern power league"
        case "Pacific": return "Western power league"
        case "Southern": return "Southern power league"
        case "Mountain Westland", "South Atlantic", "Northern Lakes", "Copper Coast":
            return "Major regional league"
        default: return "Regional mid-major league"
        }
    }
}


/// Fictional program report cards, not real university rankings.
public enum SchoolGradeCategory: String, CaseIterable {
    case academics = "Academics", campusLife = "Campus life", facilities = "Athletic facilities"
    case fanSupport = "Fan support", development = "Player development", tradition = "Basketball tradition"
    case exposure = "National exposure", location = "Campus setting", housing = "Student housing"
    case careerSupport = "Career support"
}
public struct SchoolGrade: Identifiable, Equatable {
    public let category: SchoolGradeCategory, score: Int
    public var id: String { category.rawValue }
    public var letter: String {
        switch score {
        case 97...: return "A+"
        case 93...96: return "A"
        case 90...92: return "A−"
        case 87...89: return "B+"
        case 83...86: return "B"
        case 80...82: return "B−"
        case 77...79: return "C+"
        case 73...76: return "C"
        case 70...72: return "C−"
        case 67...69: return "D+"
        case 63...66: return "D"
        default: return "D−"
        }
    }
}
extension School {
    public func grade(_ category: SchoolGradeCategory) -> SchoolGrade {
        // A separate stable hash for each category; campus quality is not
        // automatically determined by basketball prestige.
        let key = id + "|" + category.rawValue
        let hash = key.utf8.reduce(UInt64(14695981039346656037)) {
            ($0 ^ UInt64($1)) &* 1099511628211
        }
        var rng = LeagueRNG(seed:hash)
        let score: Int
        switch category {
        case .facilities, .fanSupport, .development, .tradition, .exposure:
            score = min(99, max(60, 57 + prestige*5 + rng.int(-8...21)))
        default:
            score = rng.int(60...99)
        }
        return SchoolGrade(category:category,score:score)
    }
    public var reportCard: [SchoolGrade] {
        SchoolGradeCategory.allCases.map { grade($0) }
    }
}


public enum CosmeticReward: String, Codable, CaseIterable, Identifiable {
    case iceBall, goldBall, midnightBall, neonCourt, royalCourt, blackoutCourt, goldUniform, iceUniform, championBall, legendUniform, platinumCourt
    public var id: String { rawValue }
    public var category: String {
        switch self {
        case .iceBall,.goldBall,.midnightBall,.championBall: return "Basketballs"
        case .neonCourt,.royalCourt,.blackoutCourt,.platinumCourt: return "Court themes"
        case .goldUniform,.iceUniform,.legendUniform: return "Alternate uniforms"
        }
    }
    public var title: String {
        switch self {
        case .iceBall: return "Glacier"
        case .goldBall: return "Golden Crown"
        case .midnightBall: return "Midnight"
        case .neonCourt: return "Neon Nights"
        case .royalCourt: return "Royal Hardwood"
        case .blackoutCourt: return "Blackout"
        case .goldUniform: return "Gold Edition"
        case .iceUniform: return "Ice Edition"
        case .championBall: return "Champion Pearl"
        case .legendUniform: return "Legend Purple"
        case .platinumCourt: return "Platinum Arena"
        }
    }
    public var color: UInt32 {
        switch self {
        case .iceBall,.iceUniform: return 0x68E7FF
        case .goldBall,.goldUniform: return 0xF5C84B
        case .midnightBall: return 0x252942
        case .neonCourt: return 0x24516A
        case .royalCourt: return 0x513178
        case .blackoutCourt: return 0x282B35
        case .championBall: return 0xF2F2F0
        case .legendUniform: return 0xC5A5FF
        case .platinumCourt: return 0x536473
        }
    }
    public var requirement: String {
        switch self {
        case .iceBall: return "Unlock 3 gameplay achievements"
        case .goldBall: return "Win a national championship in a campaign"
        case .midnightBall: return "Earn 9 arcade medal points"
        case .neonCourt: return "Unlock 6 gameplay achievements"
        case .royalCourt: return "Win a conference championship in a campaign"
        case .blackoutCourt: return "Earn 18 arcade medal points"
        case .goldUniform: return "Unlock 15 campaign achievements"
        case .iceUniform: return "Unlock 15 gameplay achievements"
        case .championBall: return "Complete all gameplay achievements"
        case .legendUniform: return "Complete all campaign achievements"
        case .platinumCourt: return "Earn gold in every arcade challenge"
        }
    }
    public func unlocked(gameplay:GameplayAchievementBook,campaign:CampaignAchievementBook,medals:ArcadeMedalBook) -> Bool {
        switch self {
        case .iceBall: return gameplay.unlockedCount >= 3
        case .goldBall: return campaign.progress(.nationalTitle) >= 1
        case .midnightBall: return medals.medalPoints >= 9
        case .neonCourt: return gameplay.unlockedCount >= 6
        case .royalCourt: return campaign.progress(.conferenceTitle) >= 1
        case .blackoutCourt: return medals.medalPoints >= 18
        case .goldUniform: return campaign.unlockedCount >= 15
        case .iceUniform: return gameplay.unlockedCount >= 15
        case .championBall: return gameplay.unlockedCount == GameplayAchievement.allCases.count
        case .legendUniform: return campaign.unlockedCount == CampaignAchievement.allCases.count
        case .platinumCourt: return medals.medalPoints == ArcadeChallenge.allCases.count * 3
        }
    }
}
extension ExhibitionSettings {
    public mutating func validateCosmetics(gameplay:GameplayAchievementBook,campaign:CampaignAchievementBook,medals:ArcadeMedalBook) {
        func allowed(_ reward:CosmeticReward?, category:String) -> CosmeticReward? {
            guard let reward, reward.category == category, reward.unlocked(gameplay:gameplay,campaign:campaign,medals:medals) else { return nil }
            return reward
        }
        ballReward = allowed(ballReward,category:"Basketballs")
        courtReward = allowed(courtReward,category:"Court themes")
        uniformReward = allowed(uniformReward,category:"Alternate uniforms")
    }
}
