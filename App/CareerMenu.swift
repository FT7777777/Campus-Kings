import SwiftUI

struct CareerMenu: View {
    let league: League
    let gameSettings: ExhibitionSettings
    let onExit: () -> Void
    @AppStorage private var saved: Data
    init(league:League, gameSettings:ExhibitionSettings, onExit:@escaping () -> Void) {
        self.league = league; self.gameSettings = gameSettings; self.onExit = onExit
        _saved = AppStorage(wrappedValue:Data(), league.schools.count == 364 ? "career.save.expanded.v2" : "career.save.v1")
    }
    @State private var career: PlayerCareer?
    @State private var awardNotice: String?
    @State private var name = ""
    @State private var position: Position = .pg
    @State private var height = 74
    @State private var focus: TrainingSkill = .shooting
    @State private var activeGame: SeasonGame?
    @State private var showReset = false
    @State private var unreadableSave = false
    @State private var saveError = false
    @State private var resultError = false
    @State private var showingLeagueCenter = false
    @State private var phonePage = 1
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var gameLogYear: Int?
    @State private var gameLogSource: CareerGameSource = .all
    @State private var gameLogOutcome: CareerGameOutcome = .all
    @State private var gameLogOpponent = ""
    @FocusState private var opponentSearchFocused: Bool
    @State private var gameLogOrder: CareerGameOrder = .newest
    private func clearGameLogFilters() {
        gameLogYear = nil
        gameLogSource = .all
        gameLogOutcome = .all
        gameLogOpponent = ""
        opponentSearchFocused = false
    }
    private func matchSettings(_ career: PlayerCareer) -> ExhibitionSettings {
        career.matchSettings(inheriting:gameSettings)
    }
    var body: some View {
        Group {
            if let game = activeGame, let c = career, let season = c.season, let school = c.school,
               let opponent = season.league.school(game.home == school.id ? game.away : game.home) {
                GameView(home:school,away:opponent,settings:matchSettings(c),halfLength:120,stage:game.stage(expanded:season.isExpanded),visitorVenue:game.phase == .regular && game.home != school.id,lockedPlayer:Position.allCases.firstIndex(of:c.position),onCareerFinish:{ h,a,box in
                    guard var updated = career else { return }
                    if updated.record(id:game.id,teamPoints:h,opponentPoints:a,stats:box) { store(updated) }
                    else { resultError = true }
                },onExit:{ activeGame = nil })
                .id(game.id)
            } else {
                VStack(alignment:.leading,spacing:8) {
                    HStack {
                        Button("Back",action:onExit).buttonStyle(.bordered)
                        Text("PLAYER CAREER").font(.headline.bold()).foregroundStyle(.purple).lineLimit(1).minimumScaleFactor(0.65)
                        Spacer()
                        if career != nil { Button("New career",role:.destructive) { showReset = true }.buttonStyle(.bordered) }
                    }
                    if let c = career { hub(c) } else if unreadableSave {
                        Text("Your existing career save could not be read. It has not been overwritten.")
                        Button("Discard unreadable save",role:.destructive) { showReset = true }.buttonStyle(.bordered)
                        Spacer()
                    } else { creator }
                }.padding(12)
            }
        }.background(Color(red:0.045,green:0.065,blue:0.10)).preferredColorScheme(.dark)
        .modifier(CampaignAwardNotice(notice:$awardNotice))
        .onAppear { if career == nil && !saved.isEmpty { do { career = try PlayerCareer.loadSave(saved); if let career { awardNotice = CampaignAwards.observe(CampaignAchievementBook.careerValues(career)) }; unreadableSave = false } catch { unreadableSave = true; saveError = true } } }
        .sheet(isPresented:$showingLeagueCenter) {
            if let season = career?.season {
                NavigationStack { ScrollView { LeagueCenterView(season:season).padding() }
                    .navigationTitle("League Center").toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { showingLeagueCenter = false } } } }
            }
        }
        .alert("Career save error",isPresented:$saveError) { Button("OK",role:.cancel) {} } message: { Text("The existing saved data was not overwritten.") }
        .alert("Career result not recorded",isPresented:$resultError) { Button("OK",role:.cancel) {} } message: {
            Text("The final result could not be accepted. Your previous career save remains unchanged. Return to the hub to replay the match.")
        }
        .confirmationDialog("Delete this career and start over?",isPresented:$showReset,titleVisibility:.visible) {
            Button("Delete career",role:.destructive) { career = nil; clearGameLogFilters(); gameLogOrder = .newest; saved = Data(); unreadableSave = false }
        }
    }
    private func change(_ action:(inout PlayerCareer)->Void) {
        guard var c = career else { return }; action(&c); store(c)
    }
    private func store(_ c:PlayerCareer) { guard let data = try? JSONEncoder().encode(c) else { saveError = true; return }; saved = data; career = c; if let notice = CampaignAwards.observe(CampaignAchievementBook.careerValues(c)) { awardNotice = notice } }
    private var creator: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                Text("Create your prospect").font(.title3.bold())
                TextField("Player name",text:$name).textFieldStyle(.roundedBorder)
                Picker("Position",selection:$position) { ForEach(Position.allCases,id:\.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                Stepper("Height: \(height/12)'\(height%12)\"",value:$height,in:65...88)
                Picker("Specialty",selection:$focus) { ForEach(TrainingSkill.allCases,id:\.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                Button("Start recruiting") { store(PlayerCareer(name:name,position:position,height:height,focus:focus,seed:UInt64.random(in:1...UInt64.max))) }.buttonStyle(.borderedProminent).tint(.purple)
            }.frame(maxWidth:550).padding(8)
        }.frame(maxWidth:.infinity)
    }
    private func hub(_ c:PlayerCareer) -> some View {
        CampaignSplit(page:$phonePage,overviewTitle:"My player",detailTitle:"Games & offers",sidebarFraction:0.48) {
            ScrollView {
                VStack(alignment:.leading,spacing:8) {
                    Text(c.name).font(.title2.bold()); Text("\(c.position.rawValue) • \(c.height/12)'\(c.height%12)\" • \(c.overall) OVR").foregroundStyle(.orange)
                    Text(c.graduated ? "Graduated" : c.year == 0 ? "High school prospect • \(c.stars) stars" : "\(ClassYear.allCases[c.year-1].rawValue) • \(c.school?.fullName ?? "")").font(.caption)
                    if c.year > 0 {
                        VStack(alignment:.leading,spacing:4) {
                            Text("COACH TRUST • \(c.coachTrust)/100").font(.caption.bold()).foregroundStyle(.orange)
                            ProgressView(value:Double(c.coachTrust),total:100).tint(.orange)
                            Text(c.role.rawValue + " • ~\(c.role.simulatedMinutes) simulated min/game").font(.caption.bold())
                            Text("Production and positional competition affect simulated opportunities. Played games still use full player control.").font(.caption2).foregroundStyle(.secondary)
                        }.padding(8).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                    }
                    Text("Training • \(c.workouts) available").font(.headline)
                    ForEach(TrainingSkill.allCases,id:\.self) { skill in
                        HStack {
                            Text(skill.rawValue); Spacer(); Text("\(c.rating(skill))").monospacedDigit()
                            Button("+1") { change { _ = $0.train(skill) } }.buttonStyle(.bordered).disabled(c.workouts == 0 || c.graduated || (skill == .shooting ? c.shooting : skill == .speed ? c.speed : c.defense) >= 99)
                        }
                    }
                    if c.year > 0 {
                        Text("Attribute upgrades • \(c.availableExperience) XP").font(.headline)
                        ForEach(TrainingSkill.allCases,id:\.self) { skill in
                            HStack {
                                Text(skill.rawValue).font(.caption)
                                Spacer()
                                Button("+1 • \(c.upgradeCost(skill)) XP") { change { _ = $0.spendExperience(on:skill) } }
                                    .buttonStyle(.bordered).font(.caption2)
                                    .disabled(c.graduated || c.rating(skill) >= 99 || c.availableExperience < c.upgradeCost(skill))
                            }
                        }
                        Text("XP is earned from game results; higher attributes cost more to improve.").font(.caption2).foregroundStyle(.secondary)
                    }
                    Text("Career totals • \(c.results.count) GP").font(.headline)
                    Text("\(c.total.points) PTS  •  \(c.total.rebounds) REB  •  \(c.total.assists) AST").font(.caption.monospacedDigit())
                    Text("\(c.total.steals) STL  •  \(c.total.turnovers) TO  •  \(c.experience) XP").font(.caption.monospacedDigit())
                    let history = c.seasonSummaries
                    if !history.isEmpty {
                        DisclosureGroup("Year-by-year stats") {
                            ForEach(history.reversed()) { season in
                                VStack(alignment:.leading,spacing:3) {
                                    Text("Year \(season.year) • \(season.wins)–\(season.losses) record").font(.subheadline.bold())
                                    Text("Per game: \(season.pointsPerGame, specifier:"%.1f") points • \(season.reboundsPerGame, specifier:"%.1f") rebounds • \(season.assistsPerGame, specifier:"%.1f") assists")
                                        .font(.caption.monospacedDigit())
                                    Text("\(season.playedGames) played • \(season.simulatedGames) simulated").font(.caption2).foregroundStyle(.secondary)
                                    if let best = season.bestScoringGame {
                                        Text("Scoring high: \(best.stats.points) vs. \(best.opponent) (\(best.simulated ? "Simulated" : "Played"))")
                                            .font(.caption)
                                    }
                                }
                                .frame(maxWidth:.infinity,alignment:.leading)
                                .padding(.vertical,4)
                                .accessibilityElement(children:.combine)
                            }
                        }
                    }
                    ForEach(c.achievements,id:\.self) { Label($0,systemImage:"trophy.fill").font(.caption).foregroundStyle(.yellow) }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.frame(maxWidth:.infinity)
        } detail: {
            ScrollView {
                LazyVStack(alignment:.leading,spacing:8) {
                    if c.schoolID == nil {
                        Text("Scholarship offers").font(.headline)
                        ForEach(c.offers(in:league)) { offer in
                            if let school = league.school(offer.id) {
                                HStack { VStack(alignment:.leading) { Text(school.fullName).font(.subheadline.bold()); Text("\(offer.prestige)★ prestige • \(offer.projectedStarter ? "Strong lineup fit" : "Development fit")").font(.caption).foregroundStyle(.secondary) }; Spacer(); Button("Commit") { change { _ = $0.commit(to:offer.id,in:league) } }.buttonStyle(.borderedProminent).tint(.purple) }
                                Divider()
                            }
                        }
                    } else if let season = c.season {
                        Text(c.graduated ? "Career complete" : "Year \(c.year) • \(season.label)").font(.headline)
                        if let record = season.records()[season.user] { Text("Team record: \(record.wins)–\(record.losses)").font(.caption) }
                        if !c.graduated {
                            if let game = season.next {
                                let opponent = season.league.school(game.home == season.user ? game.away:game.home)
                                Text("Next: \(opponent?.fullName ?? "Opponent")").font(.title3.bold())
                                Button("Play as \(c.name)") { activeGame = game }.buttonStyle(.borderedProminent).tint(.purple)
                                Text("CALL requests a pass. You control only your player.").font(.caption).foregroundStyle(.secondary)
                            }
                            if season.phase == .complete { Button(c.year == 4 ? "Graduate" : "Advance to next year") { change { _ = $0.advanceYear() } }.buttonStyle(.borderedProminent) }
                            else { Button(season.next == nil ? "Advance league round" : "Simulate round") { change { $0.advanceRound() } }.buttonStyle(.bordered) }
                        }
                        Button("League center • news, standings & stats") { showingLeagueCenter = true }.buttonStyle(.bordered)
                        let logYears = Set(c.results.map(\.year)).sorted()
                        let activeYear = gameLogYear.flatMap { logYears.contains($0) ? $0 : nil }
                        let opponentQuery = gameLogOpponent.trimmingCharacters(in:.whitespacesAndNewlines)
                        let isFiltered = activeYear != nil || gameLogSource != .all || gameLogOutcome != .all || !opponentQuery.isEmpty
                        let logHeader = typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment:.leading,spacing:8))
                            : AnyLayout(HStackLayout(spacing:8))
                        logHeader {
                            Text("Game log").font(.headline).accessibilityAddTraits(.isHeader)
                            if !typeSize.isAccessibilitySize { Spacer(minLength:0) }
                            if !logYears.isEmpty {
                                Menu {
                                    if logYears.count > 1 {
                                        Picker("Career year", selection: $gameLogYear) {
                                            Text("All years").tag(nil as Int?)
                                            ForEach(logYears,id:\.self) { year in
                                                Text("Year \(year)").tag(Optional(year))
                                            }
                                        }
                                    }
                                    Picker("Game source", selection: $gameLogSource) {
                                        ForEach(CareerGameSource.allCases,id:\.self) { source in
                                            Text(source.rawValue).tag(source)
                                        }
                                    }
                                    Picker("Game result", selection: $gameLogOutcome) {
                                        ForEach(CareerGameOutcome.allCases,id:\.self) { outcome in
                                            Text(outcome.rawValue).tag(outcome)
                                        }
                                    }
                                    Picker("Sort game log", selection: $gameLogOrder) {
                                        ForEach(CareerGameOrder.allCases,id:\.self) { order in
                                            Text(order.rawValue).tag(order)
                                        }
                                    }
                                    if isFiltered {
                                        Button("Clear filters", action:clearGameLogFilters)
                                    }
                                } label: {
                                    Label(activeYear.map { "Year \($0)" } ?? (isFiltered ? "Filtered" : "Filter & sort"),
                                          systemImage:"line.3.horizontal.decrease.circle")
                                        .frame(minHeight:44)
                                }
                                .accessibilityLabel("Filter career game log")
                                .accessibilityValue("\(activeYear.map { "Year \($0)" } ?? "All years"), \(gameLogSource.rawValue), \(gameLogOutcome.rawValue), \(gameLogOrder.rawValue)")
                            }
                        }
                        if !logYears.isEmpty {
                            HStack(spacing:4) {
                                TextField("Search opponents", text:$gameLogOpponent)
                                    .textFieldStyle(.roundedBorder)
                                    .autocorrectionDisabled()
                                    .focused($opponentSearchFocused)
                                    .submitLabel(.done)
                                    .onSubmit { opponentSearchFocused = false }
                                    .accessibilityLabel("Search career game opponents")
                                if !gameLogOpponent.isEmpty {
                                    Button { gameLogOpponent = "" } label: {
                                        Image(systemName:"xmark.circle.fill").frame(width:44,height:44)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Clear opponent search")
                                }
                            }
                        }
                        let entries = c.gameLog(inYear:activeYear, source:gameLogSource, outcome:gameLogOutcome,
                                                opponent:opponentQuery, order:gameLogOrder)
                        if gameLogOrder != .newest { Text(gameLogOrder.rawValue).font(.caption).foregroundStyle(.secondary) }
                        if isFiltered {
                            VStack(alignment:.leading,spacing:3) {
                                if gameLogSource != .all { Text(gameLogSource.rawValue) }
                                if gameLogOutcome != .all { Text(gameLogOutcome.rawValue) }
                                Text("Showing \(entries.count) of \(c.results.count) games")
                                if !entries.isEmpty {
                                    let record = CareerGameRecord(games: entries)
                                    if record.ties > 0 {
                                        Text("Matching record: \(record.wins)–\(record.losses)–\(record.ties)")
                                            .accessibilityLabel("Matching record: \(record.wins) wins, \(record.losses) losses, \(record.ties) ties")
                                    } else {
                                        Text("Matching record: \(record.wins)–\(record.losses)")
                                            .accessibilityLabel("Matching record: \(record.wins) wins, \(record.losses) losses")
                                    }
                                }
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityElement(children:.combine)
                        }
                        if entries.isEmpty {
                            Text(c.results.isEmpty ? "Played and simulated games will appear here." : "No games match these filters.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if !c.results.isEmpty {
                                Button("Clear game log filters", action:clearGameLogFilters)
                                    .buttonStyle(.bordered)
                            }
                        }
                        ForEach(entries) { r in
                            VStack(alignment:.leading,spacing:8) {
                                CareerGameLogRow(result:r, showsMargin:gameLogOrder == .closest)
                                Divider().accessibilityHidden(true)
                            }
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
            .scrollDismissesKeyboard(.interactively)
            .frame(maxWidth:.infinity)
        }
    }
}

private struct CareerGameLogRow: View {
    let result: CareerResult
    let showsMargin: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment:.leading,spacing:4))
            : AnyLayout(HStackLayout(alignment:.top,spacing:12))
        let won = result.teamPoints > result.opponentPoints
        layout {
            VStack(alignment:.leading,spacing:2) {
                Text("Year \(result.year) • \(result.opponent)").font(.caption.bold())
                Text(result.simulated ? "Simulated" : "Played")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth:.infinity,alignment:.leading)
            VStack(alignment:.leading,spacing:2) {
                Text("\(won ? "W" : "L") \(result.teamPoints)–\(result.opponentPoints)")
                    .font(.caption.bold())
                    .accessibilityLabel("\(won ? "Win" : "Loss"), \(result.teamPoints) to \(result.opponentPoints)")
                if showsMargin && result.scoreMargin > 0 {
                    Text(result.scoreMargin == 1 ? "Decided by 1 point" : "Decided by \(result.scoreMargin) points")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Text("\(result.stats.points) P / \(result.stats.rebounds) R / \(result.stats.assists) A")
                    .font(.caption.monospacedDigit())
                    .accessibilityLabel("\(result.stats.points) points, \(result.stats.rebounds) rebounds, \(result.stats.assists) assists")
                Text("\(result.stats.steals) STL / \(result.stats.turnovers) TO")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(result.stats.steals) steals, \(result.stats.turnovers) turnovers")
            }
        }
        .accessibilityElement(children:.combine)
    }
}
