import SwiftUI
struct SeasonMenu: View {
    let league: League, settings: ExhibitionSettings
    let onExit: () -> Void
    @AppStorage private var saved: Data
    init(league:League, settings:ExhibitionSettings, onExit:@escaping () -> Void) {
        self.league = league; self.settings = settings; self.onExit = onExit
        _saved = AppStorage(wrappedValue:Data(), league.schools.count == 364 ? "season.save.expanded.v2" : "season.save.v1")
    }
    @AppStorage("season.half.minutes") private var minutes = 10
    @State private var season: Season?
    @State private var awardNotice: String?
    @State private var team = "NBR"
    @State private var enableInjuries = true
    @State private var active: SeasonGame?
    @State private var tab = 0
    @State private var phonePage = 0
    @State private var conference = "Atlantic"
    @State private var reset = false
    @State private var saveError = false
    @State private var unreadableSave = false
    var body: some View {
        Group {
            if let s = season, let g = active, let home = s.availableSchool(s.user), let away = s.availableSchool(g.home == s.user ? g.away:g.home) {
                GameView(home:home,away:away,settings:settings,halfLength:Double(minutes*60),stage:g.stage(expanded:s.league.schools.count > 32),visitorVenue:g.phase == .regular && g.home != s.user,onBoxFinish:{ h,a,box in
                    guard var current = season else { return }
                    if current.record(id:g.id,userPoints:h,opponentPoints:a,userBox:box) { commit(current) }
                    else if current.record(id:g.id,userPoints:h,opponentPoints:a) {
                        commit(current); saveError = true
                    }
                }) { active = nil }.id(g.id)
            } else if let s = season {
                dashboard(s)
            } else { setup }
        }.background(Color(red:0.045,green:0.065,blue:0.10)).preferredColorScheme(.dark)
        .modifier(CampaignAwardNotice(notice:$awardNotice))
        .onAppear { team = settings.homeID; if !saved.isEmpty { if let decoded = try? Season.loadSave(saved) { season = decoded; awardNotice = CampaignAwards.observe(CampaignAchievementBook.seasonValues(decoded)); conference = decoded.league.school(decoded.user)?.conference ?? "Atlantic" } else { unreadableSave = true; saveError = true } } }
        .alert("Start a new season?",isPresented:$reset) { Button("Cancel",role:.cancel) {}; Button("Delete season",role:.destructive) { season = nil; saved = Data(); unreadableSave = false } } message: { Text("This replaces your current season save.") }
        .alert("Season save error",isPresented:$saveError) { Button("OK",role:.cancel) {} } message: { Text("Season data could not be read or written. Existing save data has not been intentionally overwritten.") }
    }
    private func commit(_ s:Season) { guard let data = try? JSONEncoder().encode(s) else { saveError = true; return }; saved = data; season = s; if let notice = CampaignAwards.observe(CampaignAchievementBook.seasonValues(s)) { awardNotice = notice } }
    private func name(_ id:String,_ s:Season) -> String { s.league.school(id)?.name ?? id }
    private var setup: some View {
        ScrollView { VStack(alignment:.leading,spacing:12) {
            Button("Back to exhibition",action:onExit).buttonStyle(.bordered)
            Text("SEASON MODE").font(.largeTitle.bold()); Text("2026–27 • 26 games • \(league.schools.count) schools").foregroundStyle(.orange)
            SchoolSelectionButton(league:league,selection:$team,label:"Your school")
            Picker("Playable half length",selection:$minutes) { ForEach([2,5,10,20],id:\.self) { Text("\($0) min").tag($0) } }.pickerStyle(.segmented)
            Toggle("Enable injuries",isOn:$enableInjuries)
            Text("Simulated results use full-game scoring. Short played games may lower scoring averages.").font(.caption).foregroundStyle(.secondary)
            if unreadableSave { Button("Discard unreadable save",role:.destructive) { reset = true }.buttonStyle(.bordered) } else { Button("Start season") { let s = Season(league:league,user:team,seed:UInt64.random(in:1...UInt64.max),injuriesEnabled:enableInjuries); conference = s.league.school(s.user)?.conference ?? "Atlantic"; commit(s) }.buttonStyle(.borderedProminent) }
        }.frame(maxWidth:500,alignment:.leading).padding(20).frame(maxWidth:.infinity) }
    }
    private func dashboard(_ s:Season) -> some View {
        CampaignSplit(page:$phonePage,overviewTitle:"Season hub",detailTitle:"League & games",sidebarFraction:0.33) {
            ScrollView { VStack(alignment:.leading,spacing:8) {
                Button("Exhibition",action:onExit).buttonStyle(.bordered)
                Text(name(s.user,s)).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.6)
                Text("2026–27  •  \(s.phase.rawValue)").font(.caption).foregroundStyle(.orange)
                Text(s.label).font(.headline)
                if let r = s.records()[s.user] { Text("\(r.wins)–\(r.losses)  •  \(r.confWins)–\(r.confLosses) CONF").font(.caption.monospacedDigit()) }
                if let g = s.next {
                    Text("\(g.home == s.user ? "vs" : "at") \(name(g.home == s.user ? g.away:g.home,s))").font(.subheadline.bold())
                    Button("Play game") { active = g }.buttonStyle(.borderedProminent).tint(.orange)
                } else if s.phase != .complete { Text("No remaining user game this round.").font(.caption).foregroundStyle(.secondary) }
                if s.phase != .complete {
                    Button(s.next == nil ? "Advance round" : "Simulate round") { var copy = s; copy.simulateRound(depthCharts:settings.depthCharts); commit(copy) }.buttonStyle(.borderedProminent)
                    Button("Sim to end of season") { var copy = s; while copy.phase != .complete { copy.simulateRound(depthCharts:settings.depthCharts) }; commit(copy) }.buttonStyle(.bordered)
                } else if let champ = s.champion { Label("Champion: \(name(champ,s))",systemImage:"trophy.fill").font(.headline).foregroundStyle(.orange) }
                Picker("Half length",selection:$minutes) { ForEach([2,5,10,20],id:\.self) { Text("\($0)m").tag($0) } }.pickerStyle(.menu)
                Text("Results auto-save locally. Abandoned games are not recorded.").font(.caption2).foregroundStyle(.secondary)
                Button("New season",role:.destructive) { reset = true }.font(.caption)
            }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,8) }
        } detail: {
            VStack(alignment:.leading,spacing:6) {
                Picker("View",selection:$tab) { Text("Schedule").tag(0); Text("Standings").tag(1); Text("Top 25").tag(2); Text("Brackets").tag(3); Text("Injuries").tag(4); Text("Awards").tag(5); Text("Played stats").tag(6); Text("League center").tag(7) }.pickerStyle(.menu)
                if tab == 1 { Picker("Conference",selection:$conference) { ForEach(s.league.conferences,id:\.self) { Text($0).tag($0) } }.pickerStyle(.menu) }
                ScrollView { LazyVStack(alignment:.leading,spacing:4) {
                    if tab == 0 { ForEach(s.games.filter { $0.involves(s.user) }) { g in gameRow(g,s) } }
                    else if tab == 1 { ForEach(s.standings(conference)) { r in recordRow(r,s,rank:nil) } }
                    else if tab == 2 { ForEach(Array(s.rankings().prefix(25).enumerated()),id:\.offset) { pair in recordRow(pair.element,s,rank:pair.offset+1) } }
                    else if tab == 4 { CampaignInjuryReport(season:s) }
                    else if tab == 5 { CampaignHonorsView(honors:s.seasonHonors(),league:s.league) }
                    else if tab == 6 { RecordedStatsView(season:s) }
                    else if tab == 7 { LeagueCenterView(season:s) }
                    else {
                        if s.nationalSeeds.isEmpty { Text("National field will be selected after the conference finals.").font(.caption).foregroundStyle(.secondary) }
                        ForEach(s.league.conferences,id:\.self) { c in
                            Text(c + (s.conferenceChampions[c].map { " • Champion: " + name($0,s) } ?? "")).font(.caption.bold()).foregroundStyle(.orange)
                            ForEach(s.games.filter { $0.phase == .conference && $0.bracket == c }) { g in gameRow(g,s) }
                        }
                        Text("NATIONAL TOURNAMENT").font(.caption.bold()).foregroundStyle(.orange)
                        ForEach(s.games.filter { $0.phase == .national }) { g in gameRow(g,s) }
                    }
                } }
            }.padding(.vertical,8).frame(maxWidth:.infinity)
        }.padding(.horizontal,12)
        .onChange(of:tab) { _, _ in phonePage = 1 }
    }
    private func gameRow(_ g:SeasonGame,_ s:Season) -> some View {
        HStack(spacing:6) {
            Text(g.phase == .regular ? "W\(g.round)" : "R\(g.phase == .conference ? g.round-26:g.round-(s.isExpanded ? 30 : 29))").font(.caption2.monospacedDigit()).frame(width:30)
            Text("\(name(g.away,s)) @ \(name(g.home,s))").font(.caption).lineLimit(1).minimumScaleFactor(0.7)
            Spacer(minLength:2)
            if let h = g.homeScore, let a = g.awayScore { Text("\(a)–\(h)" + (g.played ? " P" : "")).font(.caption.monospacedDigit()).foregroundStyle(g.involves(s.user) ? (g.winner == s.user ? Color.green:Color.red):Color.white) } else { Text("—").foregroundStyle(.secondary) }
        }.padding(6).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:5))
    }
    private func recordRow(_ r:TeamRecord,_ s:Season,rank:Int?) -> some View {
        HStack(spacing:6) { if let rank = rank { Text("\(rank)").frame(width:24) }; Text(name(r.id,s)).fontWeight(r.id == s.user ? .bold:.regular).foregroundStyle(r.id == s.user ? Color.orange:Color.white).lineLimit(1); Spacer(minLength:2); Text("\(r.wins)-\(r.losses)").frame(width:45); Text("\(r.confWins)-\(r.confLosses)").frame(width:45); Text(String(format:"%.1f / %.1f",r.ppg,r.oppg)).frame(width:92) }.font(.caption.monospacedDigit()).padding(6).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:5))
    }
}

struct CampaignInjuryReport: View {
    let season: Season
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            Text("INJURY REPORT").font(.headline)
            if !season.injuriesAreEnabled { Text("Injuries are disabled for this campaign.").font(.caption) }
            else {
                let history = (season.injuryHistory ?? []).filter { $0.schoolID == season.user }.reversed()
                if history.isEmpty { Text("No injuries reported.").font(.caption).foregroundStyle(.secondary) }
                ForEach(Array(history)) { injury in
                    let player = season.league.school(injury.schoolID)?.roster.first { $0.id == injury.playerID }
                    let active = season.injury(for:injury.playerID)?.id == injury.id
                    VStack(alignment:.leading,spacing:3) {
                        Text(player?.name ?? injury.playerID).font(.subheadline.bold())
                        Text("\(injury.type.rawValue) • Round \(injury.injuredRound)").font(.caption)
                        Text(active ? (injury.type == .majorKnee ? "Out for season" : "Out • Expected return round \(injury.returnRound)") : "Inactive / season ended")
                            .font(.caption2).foregroundStyle(active ? Color.orange : Color.secondary)
                    }.padding(6).frame(maxWidth:.infinity,alignment:.leading).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
                }
            }
        }
    }
}

struct CampaignHonorsView: View {
    let honors: SeasonHonors?
    let league: League
    var body: some View {
        VStack(alignment:.leading,spacing:8) {
            Text("SEASON HONORS").font(.headline)
            if let honors {
                Label("National champion: " + (league.school(honors.champion)?.fullName ?? honors.champion),systemImage:"trophy.fill")
                    .font(.headline).foregroundStyle(.orange)
                Text("Runner-up: " + (league.school(honors.runnerUp)?.fullName ?? honors.runnerUp)).font(.caption)
                Text("Scoring combines recorded player box scores where available with estimates for simulated and older games. Awards also consider team success.").font(.caption2).foregroundStyle(.secondary)
                ForEach(honors.awards) { award in
                    VStack(alignment:.leading,spacing:3) {
                        Text(award.title).font(.caption.bold()).foregroundStyle(.orange)
                        Text(award.player.name + " • " + (league.school(award.player.schoolID)?.name ?? award.player.schoolID)).font(.subheadline.bold())
                        Text(String(format:"%.1f estimated PPG • %d eligible games",award.player.ppg,award.player.games)).font(.caption2)
                    }.padding(6).frame(maxWidth:.infinity,alignment:.leading).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
                }
                Text("National scoring leaders (mixed data)").font(.headline)
                ForEach(Array(honors.scoringLeaders.enumerated()),id:\.offset) { entry in
                    HStack {
                        Text("#\(entry.offset+1)  " + entry.element.name).font(.caption)
                        Spacer()
                        Text(String(format:"%.1f PPG",entry.element.ppg)).font(.caption.monospacedDigit())
                    }
                }
            } else {
                Text("Complete the national tournament to unlock season awards.").font(.caption)
            }
        }.padding(6)
    }
}

struct RecordedStatsView: View {
    let season: Season
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            Text("PLAYED GAME STATISTICS").font(.headline)
            Text("\(season.recordedBoxCount) games with saved box scores • Simulated games excluded").font(.caption2).foregroundStyle(.secondary)
            let lines = season.recordedPlayerStats()
            if lines.isEmpty { Text("Complete a playable match to record individual statistics.").font(.caption) }
            ForEach(lines) { row in
                VStack(alignment:.leading,spacing:3) {
                    Text(row.name + " • " + (season.league.school(row.schoolID)?.name ?? row.schoolID)).font(.subheadline.bold())
                    Text("\(row.games) GP • \(row.stats.points) PTS • \(row.stats.rebounds) REB • \(row.stats.assists) AST • \(row.stats.steals) STL").font(.caption)
                    Text("FG \(row.stats.makes)/\(row.stats.attempts) • FT \(row.stats.freeThrowsMade)/\(row.stats.freeThrowsAttempted) • \(row.seconds/60) MIN").font(.caption2)
                }.padding(6).frame(maxWidth:.infinity,alignment:.leading).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
            }
        }.padding(6)
    }
}


struct LeagueCenterView: View {
    let season: Season
    var recruitingNews: [LeagueNewsStory] = []
    var dynastyHistory: [DynastyYear] = []
    @State private var archiveSchool: String? = nil
    @State private var section = 0
    @State private var conference = "All"
    @State private var metric: LeagueStatCategory = .scoring
    private var selectedConference: String? { conference == "All" ? nil : conference }
    private var schoolIDs: Set<String> { Set(season.league.schools.filter { conference == "All" || $0.conference == conference }.map(\.id)) }
    private func name(_ id:String) -> String { season.league.school(id)?.name ?? id }
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            Text("LEAGUE CENTER").font(.headline.bold()).foregroundStyle(.orange)
            Picker("League section",selection:$section) {
                Text("News").tag(0); Text("Standings").tag(1); Text("Teams").tag(2); Text("Players").tag(3); Text("Poll & bracket").tag(4); Text("Award races").tag(5); Text("School records").tag(6)
            }.pickerStyle(.menu)
            if (1...3).contains(section) {
                Picker("Conference",selection:$conference) {
                    Text("All conferences").tag("All")
                    ForEach(season.league.conferences,id:\.self) { Text($0).tag($0) }
                }.pickerStyle(.menu)
            }
            if section == 0 {
                let stories = (recruitingNews + season.leagueNews()).sorted { a,b in a.round == b.round ? a.id < b.id : a.round > b.round }
                Text("Campus Wire • Generated from your fictional league results").font(.caption).foregroundStyle(.secondary)
                if stories.isEmpty { Text("The season is about to tip off. Results and headlines will appear here.").font(.caption).foregroundStyle(.secondary) }
                ForEach(stories) { story in
                    VStack(alignment:.leading,spacing:5) {
                        Text("\(story.category.uppercased()) • ROUND \(story.round)").font(.caption2.bold()).foregroundStyle(.cyan)
                        Text(story.headline).font(.subheadline.bold())
                        Text(story.detail).font(.caption).foregroundStyle(.secondary)
                    }.padding(10).frame(maxWidth:.infinity,alignment:.leading)
                        .background(Color.white.opacity(0.07),in:RoundedRectangle(cornerRadius:9))
                }
            } else if section == 1 {
                let summaries = Dictionary(uniqueKeysWithValues:season.teamSummaries().map { ($0.id,$0) })
                ForEach(conference == "All" ? season.league.conferences : [conference],id:\.self) { conf in
                    Text(conf).font(.subheadline.bold()).foregroundStyle(.orange)
                    ForEach(Array(season.standings(conf).enumerated()),id:\.element.id) { row in
                        if let summary = summaries[row.element.id] {
                            VStack(alignment:.leading,spacing:4) {
                                HStack {
                                    Text("\(row.offset+1). \(name(summary.id))").font(.subheadline.bold())
                                    Spacer()
                                    Text("\(summary.record.wins)–\(summary.record.losses)").font(.caption.monospacedDigit())
                                }
                                Text("CONF \(summary.record.confWins)–\(summary.record.confLosses) • HOME \(summary.homeWins)–\(summary.homeLosses) • AWAY \(summary.awayWins)–\(summary.awayLosses)").font(.caption2.monospacedDigit())
                                Text("LAST 10 \(summary.lastTenWins)–\(summary.lastTenLosses) • STREAK \(summary.streak == 0 ? "—" : (summary.streak > 0 ? "W" : "L") + String(abs(summary.streak)))").font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                            }.padding(8).frame(maxWidth:.infinity,alignment:.leading).background(Color.white.opacity(0.07),in:RoundedRectangle(cornerRadius:7))
                        }
                    }
                }
            } else if section == 2 {
                let teams = season.teamSummaries(regularOnly:false).filter { schoolIDs.contains($0.id) && $0.record.count > 0 }.sorted { a,b in a.margin == b.margin ? a.id < b.id : a.margin > b.margin }
                Text("Team statistics • All completed games • Sorted by scoring margin").font(.caption).foregroundStyle(.secondary)
                if teams.isEmpty { Text("No games completed yet.").font(.caption) }
                ForEach(teams) { team in
                    VStack(alignment:.leading,spacing:4) {
                        Text(name(team.id)).font(.subheadline.bold())
                        Text(String(format:"PPG %.1f • OPP %.1f • DIFF %+.1f",team.record.ppg,team.record.oppg,team.margin)).font(.caption.monospacedDigit())
                        Text("\(team.record.count) games • \(team.record.points) scored • \(team.record.allowed) allowed").font(.caption2).foregroundStyle(.secondary)
                    }.padding(8).frame(maxWidth:.infinity,alignment:.leading).background(Color.white.opacity(0.07),in:RoundedRectangle(cornerRadius:7))
                }
            } else if section == 4 {
                Text("TOP 25 • Movement since previous round").font(.caption.bold()).foregroundStyle(.orange)
                ForEach(season.rankingMovement()) { row in
                    HStack {
                        Text("\(row.rank). \(name(row.id))").font(.caption.bold())
                        Spacer()
                        Text(row.change == 0 ? "—" : row.change > 0 ? "▲ \(row.change)" : "▼ \(abs(row.change))")
                            .font(.caption.bold()).foregroundStyle(row.change == 0 ? Color.secondary : row.change > 0 ? Color.green : Color.red)
                    }.padding(6).background(Color.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
                }
                Text(season.nationalSeeds.isEmpty ? "BRACKET WATCH • PROJECTED FIELD" : "OFFICIAL IN-GAME FIELD").font(.caption.bold()).foregroundStyle(.orange)
                Text("Projections use current conference leaders and rankings, not guaranteed bids.").font(.caption2).foregroundStyle(.secondary)
                ForEach(season.tournamentProjection()) { row in
                    HStack {
                        Text("\(row.rank). \(name(row.id))").font(.caption.bold())
                        Spacer()
                        Text(row.status).font(.caption2).foregroundStyle(row.status.hasPrefix("Bubble") ? Color.orange : Color.secondary)
                    }.padding(6)
                }
            } else if section == 5 {
                Text("NATIONAL SCORING RACE").font(.caption.bold()).foregroundStyle(.orange)
                Text("Includes simulation estimates. Scoring race is not a finalized award vote.").font(.caption2).foregroundStyle(.secondary)
                let race = season.scoringRace()
                if race.isEmpty { Text("No results yet.").font(.caption) }
                ForEach(Array(race.enumerated()),id:\.element.id) { row in
                    HStack {
                        Text("\(row.offset+1). \(row.element.name)").font(.caption.bold())
                        Spacer()
                        Text(name(row.element.schoolID)).font(.caption2)
                        Text(String(format:"%.1f PPG",row.element.ppg)).font(.caption.monospacedDigit())
                    }.padding(8).background(Color.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
                }
                if season.phase == .complete { CampaignHonorsView(honors:season.seasonHonors(),league:season.league) }
            } else if section == 6 {
                let selected = archiveSchool ?? season.user
                SchoolSelectionButton(league:season.league,selection:Binding(get:{selected},set:{archiveSchool = $0}),label:"School")
                if let school = season.league.school(selected) {
                    SchoolArchivePanel(season:season,school:school,history:dynastyHistory)
                }
            } else {
                Picker("Statistic",selection:$metric) { ForEach(LeagueStatCategory.allCases,id:\.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.menu)
                Text("Recorded box scores only • \(season.recordedBoxCount) games").font(.caption).foregroundStyle(.secondary)
                let leaders = season.recordedLeaders(metric,conference:selectedConference)
                if leaders.isEmpty { Text("Play a game to populate recorded player statistics.").font(.caption) }
                ForEach(Array(leaders.prefix(50).enumerated()),id:\.element.id) { row in
                    HStack {
                        VStack(alignment:.leading,spacing:3) {
                            Text("\(row.offset+1). \(row.element.name)").font(.subheadline.bold())
                            Text("\(name(row.element.schoolID)) • \(row.element.games) GP").font(.caption2).foregroundStyle(.secondary)
                        }
                        Spacer()
                        VStack(alignment:.trailing) {
                            Text(String(format:"%.1f / game",metric.average(row.element))).font(.caption.bold())
                            Text("\(metric.total(row.element)) total").font(.caption2)
                        }
                    }.padding(8).background(Color.white.opacity(0.07),in:RoundedRectangle(cornerRadius:7))
                }
                if metric == .scoring {
                    Text("ALL-LEAGUE SCORING • INCLUDES SIMULATION ESTIMATES").font(.caption.bold()).foregroundStyle(.orange)
                    let estimates = season.estimatedScoring().filter { schoolIDs.contains($0.schoolID) }.sorted { a,b in a.ppg == b.ppg ? a.id < b.id : a.ppg > b.ppg }
                    ForEach(Array(estimates.prefix(25))) { row in
                        HStack { Text(row.name).font(.caption); Spacer(); Text(name(row.schoolID)).font(.caption2); Text(String(format:"%.1f",row.ppg)).font(.caption.monospacedDigit()) }
                    }
                }
            }
        }
    }
}


private struct SchoolArchivePanel: View {
    let season:Season
    let school:School
    let history:[DynastyYear]
    @State private var showPoll = false
    private func name(_ id:String) -> String { season.league.school(id)?.name ?? id }
    private func result(_ row:SchoolGameRecord) -> String {
        "\(row.won ? "W" : "L") \(row.scored)–\(row.allowed) vs \(name(row.opponent))"
    }
    var body: some View {
        let rows = season.schoolGameRecords(school.id)
        let previous = history.compactMap { year in
            year.schoolArchives?.first { $0.id == school.id }.map { (year.year,$0) }
        }
        let rivals = season.league.featuredRival(for:school.id)
        let rivalry = rows.filter { $0.opponent == rivals?.id }
        let archivedRivalry = previous.flatMap { entry in entry.1.rivalryGames.filter { $0.opponent == rivals?.id } }
        let series = archivedRivalry + rivalry
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text(school.identity.mascotSymbol).font(.largeTitle)
                VStack(alignment:.leading) {
                    Text(school.fullName).font(.headline.bold())
                    Text(school.conference + " • School records").font(.caption)
                }
            }.padding(10).frame(maxWidth:.infinity,alignment:.leading)
                .background(Color(teamHex:school.primary).opacity(0.55),in:RoundedRectangle(cornerRadius:10))
            Text("CURRENT SEASON").font(.caption.bold()).foregroundStyle(.orange)
            Text("\(rows.filter(\.won).count)–\(rows.filter { !$0.won }.count) • \(rows.count) games").font(.subheadline.bold())
            if let high = rows.max(by:{ $0.scored < $1.scored }) { Text("Most points: " + result(high)).font(.caption) }
            if let win = rows.filter(\.won).max(by:{ $0.margin < $1.margin }) { Text("Biggest win: +\(win.margin) • " + result(win)).font(.caption) }
            if let rival = rivals {
                Text("RIVALRY • \(rival.name.uppercased())").font(.caption.bold()).foregroundStyle(.orange)
                Text("Recorded series: \(series.filter(\.won).count)–\(series.filter { !$0.won }.count)").font(.subheadline.bold())
                if series.isEmpty { Text("No recorded rivalry games yet.").font(.caption).foregroundStyle(.secondary) }
                ForEach(rivalry.reversed()) { row in Text("Round \(row.round) • " + result(row)).font(.caption) }
                ForEach(Array(previous.reversed()),id:\.0) { entry in
                    ForEach(entry.1.rivalryGames.filter { $0.opponent == rival.id }) { row in
                        Text("\(entry.0) • Round \(row.round) • " + result(row)).font(.caption2)
                    }
                }
            }
            Text("DYNASTY HISTORY").font(.caption.bold()).foregroundStyle(.orange)
            let national = history.filter { $0.champion == school.id }.map(\.year)
            let conference = history.filter { $0.conferenceTitleSchools?.contains(school.id) ?? false }.map(\.year)
            Text("Archived national titles: \(national.count) • Conference titles: \(conference.count)").font(.caption)
            if previous.isEmpty { Text("Season records are archived after advancing a completed dynasty year. Older saves may lack detailed archives.").font(.caption2).foregroundStyle(.secondary) }
            ForEach(Array(previous.reversed()),id:\.0) { entry in
                VStack(alignment:.leading,spacing:3) {
                    Text("\(entry.0) • \(entry.1.wins)–\(entry.1.losses) • Final ranking #\(entry.1.finalRank)").font(.caption.bold())
                    if let high = entry.1.mostPoints { Text("Most points: " + result(high)).font(.caption2) }
                    if let win = entry.1.biggestWin { Text("Biggest win: +\(win.margin) • " + result(win)).font(.caption2) }
                }.padding(6)
            }
            DisclosureGroup("Current-season poll history",isExpanded:$showPoll) {
                if showPoll {
                    ForEach(season.schoolPollHistory(school.id).reversed()) { entry in
                        HStack {
                            Text(entry.round == 0 ? "Preseason" : "Round \(entry.round)")
                            Spacer()
                            Text("#\(entry.rank)").monospacedDigit()
                        }.font(.caption)
                    }
                }
            }.font(.subheadline.bold())
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}


/// A narrow phone gets one full-width scrollable panel at a time.
/// Wider iPad layouts retain both independently scrollable panes.
struct CampaignSplit<Overview:View,Detail:View>: View {
    @Binding var page:Int
    let overviewTitle:String, detailTitle:String
    let sidebarFraction:CGFloat
    private let overview:Overview
    private let detail:Detail
    init(page:Binding<Int>,overviewTitle:String,detailTitle:String,sidebarFraction:CGFloat,
         @ViewBuilder overview:() -> Overview,@ViewBuilder detail:() -> Detail) {
        _page = page
        self.overviewTitle = overviewTitle
        self.detailTitle = detailTitle
        self.sidebarFraction = sidebarFraction
        self.overview = overview()
        self.detail = detail()
    }
    var body: some View {
        GeometryReader { geo in
            if geo.size.width < 600 {
                VStack(spacing:6) {
                    Picker("Campaign navigation",selection:$page) {
                        Text(overviewTitle).tag(0)
                        Text(detailTitle).tag(1)
                    }.pickerStyle(.segmented).padding(.vertical,4)
                    if page == 0 {
                        overview.frame(maxWidth:.infinity,maxHeight:.infinity)
                    } else {
                        detail.frame(maxWidth:.infinity,maxHeight:.infinity)
                    }
                }
            } else {
                HStack(alignment:.top,spacing:12) {
                    overview.frame(width:geo.size.width*sidebarFraction)
                    detail.frame(maxWidth:.infinity)
                }
            }
        }
    }
}
