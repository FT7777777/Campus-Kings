import SwiftUI

struct DynastyMenu: View {
    let league: League, settings: ExhibitionSettings
    let onExit: () -> Void
    @AppStorage private var saved: Data
    init(league:League, settings:ExhibitionSettings, onExit:@escaping () -> Void) {
        self.league = league; self.settings = settings; self.onExit = onExit
        _saved = AppStorage(wrappedValue:Data(), league.schools.count == 364 ? "dynasty.save.expanded.v2" : "dynasty.save.v1")
    }
    @AppStorage("dynasty.half.minutes") private var minutes = 10
    @State private var dynasty: Dynasty?
    @State private var awardNotice: String?
    @State private var team = "NBR"
    @State private var enableInjuries = true
    @State private var active: SeasonGame?
    @State private var tab = 0
    @State private var phonePage = 0
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    private var managementActions: AnyLayout { horizontalSizeClass == .compact ? AnyLayout(VStackLayout(alignment:.leading,spacing:5)) : AnyLayout(HStackLayout(spacing:6)) }
    @State private var position = "All"
    @State private var targetsOnly = false
    @State private var recruitQuery = ""
    @State private var minimumStars = 1
    @State private var reset = false
    @State private var error = false
    @State private var unreadable = false
    @State private var proposedJob: CoachJobOffer? = nil
    var body: some View {
        Group {
            if let d = dynasty, let g = active, let home = d.season.availableSchool(d.school.id), let opponent = d.season.availableSchool(g.home == d.season.user ? g.away:g.home) {
                GameView(home:home,away:opponent,settings:settings,halfLength:Double(minutes*60),stage:g.stage(expanded:d.season.league.schools.count > 32),visitorVenue:g.phase == .regular && g.home != d.season.user,onBoxFinish:{ h,a,box in
                    guard var current = dynasty else { return }
                    if current.record(id:g.id,userPoints:h,opponentPoints:a,userBox:box) { commit(current) }
                    else if current.record(id:g.id,userPoints:h,opponentPoints:a) {
                        commit(current); error = true
                    }
                }) { active = nil }.id("\(d.year)-\(g.id)")
            } else if let d = dynasty, d.needsCoachingJob { recoveryDashboard(d) }
            else if let d = dynasty { dashboard(d) }
            else { setup }
        }.background(Color(red:0.045,green:0.065,blue:0.10)).preferredColorScheme(.dark)
        .modifier(CampaignAwardNotice(notice:$awardNotice))
        .onAppear { team = settings.homeID; if !saved.isEmpty { if let d = try? Dynasty.loadSave(saved) { dynasty = d; awardNotice = CampaignAwards.observe(CampaignAchievementBook.dynastyValues(d)) } else { unreadable = true; error = true } } }
        .alert("Delete dynasty?",isPresented:$reset) { Button("Cancel",role:.cancel) {}; Button("Delete save",role:.destructive) { dynasty = nil; saved = Data(); unreadable = false; tab = 0 } } message: { Text("All dynasty history and recruiting progress will be lost. Exhibition and season saves are unaffected.") }
        .alert("Accept coaching job?",isPresented:Binding(get:{proposedJob != nil},set:{if !$0 { proposedJob = nil }})) {
            Button("Cancel",role:.cancel) { proposedJob = nil }
            Button("Accept job") {
                if let offer = proposedJob { change { _ = $0.acceptCoachingOffer(offer.id) }; tab = 7; phonePage = 1 }
                proposedJob = nil
            }
        } message: { Text("Your career history and league rosters carry over. Regional recruiting pipelines and assistant hires do not carry over to your new program.") }
        .alert("Dynasty save error",isPresented:$error) { Button("OK",role:.cancel) {} } message: { Text("The save could not be read or encoded. Existing saved data was not intentionally replaced.") }
    }
    private func commit(_ d:Dynasty) { guard let data = try? JSONEncoder().encode(d) else { error = true; return }; saved = data; dynasty = d; if let notice = CampaignAwards.observe(CampaignAchievementBook.dynastyValues(d)) { awardNotice = notice } }
    private func change(_ action:(inout Dynasty)->Void) { guard var d = dynasty else { return }; action(&d); commit(d) }
    private var setup: some View {
        ScrollView { VStack(alignment:.leading,spacing:12) {
            Button("Main menu",action:onExit).buttonStyle(.bordered)
            Text("DYNASTY MODE").font(.largeTitle.bold()); Text("Build a program. Recruit. Repeat.").foregroundStyle(.orange)
            SchoolSelectionButton(league:league,selection:$team,label:"Your school")
            Picker("Half length",selection:$minutes) { ForEach([2,5,10,20],id:\.self) { Text("\($0) min").tag($0) } }.pickerStyle(.segmented)
            Toggle("Enable injuries",isOn:$enableInjuries)
            if unreadable { Button("Discard unreadable save",role:.destructive) { reset = true }.buttonStyle(.bordered) }
            else { Button("Start coaching") { commit(Dynasty(league:league,user:team,seed:UInt64.random(in:1...UInt64.max),injuriesEnabled:enableInjuries)) }.buttonStyle(.borderedProminent) }
            Text("One local dynasty save. Scholarships and player development resolve at the end of each season.").font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth:480,alignment:.leading).padding(20).frame(maxWidth:.infinity) }
    }
    private func dashboard(_ d:Dynasty) -> some View {
        CampaignSplit(page:$phonePage,overviewTitle:"Coach hub",detailTitle:"Management",sidebarFraction:0.31) {
            ScrollView { VStack(alignment:.leading,spacing:8) {
                Button("Main menu",action:onExit).buttonStyle(.bordered)
                Text(d.school.name).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.6)
                Text("\(d.year)–\(String((d.year+1)%100)) • \(d.school.prestige)/5 prestige").font(.caption).foregroundStyle(.orange)
                Text(d.season.label).font(.headline)
                if let r = d.season.records()[d.school.id] { Text("Season \(r.wins)–\(r.losses)").font(.caption) }
                Text("Career \(d.careerWins)–\(d.careerLosses)").font(.caption)
                Text("Job security: \(d.jobStanding.rawValue)").font(.caption.bold()).foregroundStyle(d.jobStanding == .secure ? Color.green : Color.orange)
                if !d.availableCoachingOffers.isEmpty {
                    Button("\(d.availableCoachingOffers.count) coaching job offers") { tab = 7; phonePage = 1 }.buttonStyle(.borderedProminent).tint(.purple)
                }
                if let g = d.season.next {
                    Text("\(g.home == d.school.id ? "vs" : "at") \(d.season.league.school(g.home == d.school.id ? g.away:g.home)?.name ?? "Opponent")").font(.subheadline.bold())
                    Button("Play game") { active = g }.buttonStyle(.borderedProminent).tint(.orange)
                }
                if d.season.phase != .complete {
                    Button(d.season.next == nil ? "Advance round" : "Simulate round") { change { $0.advanceRound(depthCharts:settings.depthCharts) } }.buttonStyle(.borderedProminent)
                    Button("Sim to offseason") { change { $0.finishSeason(depthCharts:settings.depthCharts) } }.buttonStyle(.bordered)
                } else {
                    Text("Champion: \(d.season.league.school(d.season.champion ?? "")?.name ?? "—")").font(.caption.bold()).foregroundStyle(.orange)
                    if d.market?.opened != true {
                        Button("Open transfer portal") { change { _ = $0.openPortal() }; tab = 5; phonePage = 1 }.buttonStyle(.borderedProminent).tint(.orange)
                    } else {
                        Button("Sign class & next year") { change { _ = $0.advanceYear() }; tab = 7; phonePage = 1 }.buttonStyle(.borderedProminent).tint(.green)
                    }
                    Text("Review retention, portal and scholarships before advancing.").font(.caption2).foregroundStyle(.secondary)
                }
                Picker("Half length",selection:$minutes) { ForEach([2,5,10,20],id:\.self) { Text("\($0)m").tag($0) } }.pickerStyle(.menu)
                Text("Progress auto-saves after each action.").font(.caption2).foregroundStyle(.secondary)
                Button("Delete dynasty",role:.destructive) { reset = true }.font(.caption)
            }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,8) }
        } detail: {
            VStack(alignment:.leading,spacing:6) {
                Picker("Section",selection:$tab) { Text("Schedule").tag(0); Text("Recruit").tag(1); Text("Roster").tag(2); Text("History").tag(3); Text("Top 25").tag(4); Text("Portal / NIL").tag(5); Text("Signing classes").tag(6); Text("Coach career").tag(7); Text("Coaching staff").tag(8); Text("Injuries").tag(9); Text("Awards").tag(10); Text("Played stats").tag(11); Text("Record book").tag(12); Text("Legacy").tag(13); Text("School grades").tag(14); Text("League center").tag(15); Text("Recruiting wire").tag(16) }.pickerStyle(.menu)
                if tab == 1 { recruitingHeader(d) }
                if tab == 5 { portalHeader(d) }
                ScrollView { LazyVStack(alignment:.leading,spacing:5) {
                    if tab == 0 { ForEach(d.season.games.filter{$0.involves(d.school.id)}) { g in
                        HStack { Text("R\(g.round)").font(.caption2); Text("\(g.home == d.school.id ? "vs" : "at") \(d.season.league.school(g.home == d.school.id ? g.away:g.home)?.name ?? "—")").font(.caption); Spacer(); if let h = g.homeScore, let a = g.awayScore { Text("\(a)–\(h)").foregroundStyle(g.winner == d.school.id ? Color.green:Color.red) } else { Text("—") } }.padding(6).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:5))
                    } }
                    else if tab == 1 { ForEach(d.recruits.filter { (position == "All" || $0.player.position.rawValue == position) && (!targetsOnly || d.board[$0.id] != nil) && $0.stars >= minimumStars && (recruitQuery.isEmpty || $0.player.name.localizedCaseInsensitiveContains(recruitQuery) || $0.region.localizedCaseInsensitiveContains(recruitQuery)) }) { r in recruitRow(r,d) } }
                    else if tab == 2 {
                        Text("Redshirts: \(d.season.redshirts.count) • Preseason only; at least eight active players and all five positions required.").font(.caption2).foregroundStyle(.secondary)
                        ForEach(d.school.roster) { p in rosterRow(p,d) }
                    }
                    else if tab == 5 { ForEach(d.market?.candidates ?? []) { p in portalRow(p,d) } }
                    else if tab == 6 {
                        signingClasses(d)
                    }
                    else if tab == 7 { coachingDashboard(d) }
                    else if tab == 8 { staffDashboard(d) }
                    else if tab == 9 { CampaignInjuryReport(season:d.season) }
                    else if tab == 11 { RecordedStatsView(season:d.season) }
                    else if tab == 12 { DynastyRecordBook(dynasty:d) }
                    else if tab == 13 { legacyDashboard(d) }
                    else if tab == 14 { SchoolReportCard(school:d.school) }
                    else if tab == 16 { RecruitingWireView(dynasty:d) }
                    else if tab == 15 {
                        LeagueCenterView(season:d.season,recruitingNews:d.recruitingWire(),dynastyHistory:d.history)
                    }
                    else if tab == 10 {
                        if d.season.phase == .complete { CampaignHonorsView(honors:d.season.seasonHonors(),league:d.season.league) }
                        else { CampaignHonorsView(honors:d.history.last?.honors,league:d.season.league) }
                        Text("Championship history").font(.headline)
                        ForEach(d.history.reversed()) { year in
                            VStack(alignment:.leading,spacing:3) {
                                Text("\(year.year)–\((year.year+1)%100) • " + (d.season.league.school(year.champion)?.name ?? year.champion)).font(.subheadline.bold())
                                if let winner = year.honors?.awards.first(where: { $0.id == "national-poy" }) {
                                    Text("Player of the Year: " + winner.player.name).font(.caption2)
                                }
                            }
                        }
                    }
                    else if tab == 3 { if d.history.isEmpty { Text("Complete your first offseason to see career history.").font(.caption) }; ForEach(d.history.reversed()) { y in historyRow(y,d) } }
                    else { ForEach(Array(d.season.rankings().prefix(25).enumerated()),id:\.offset) { pair in HStack { Text("\(pair.offset+1)."); Text(d.season.league.school(pair.element.id)?.name ?? pair.element.id); Spacer(); Text("\(pair.element.wins)–\(pair.element.losses)") }.font(.caption).padding(6) } }
                } }
            }.padding(.vertical,8).frame(maxWidth:.infinity)
        }.padding(.horizontal,12)
        .onChange(of:tab) { _, _ in phonePage = 1 }
    }
    private func staffDashboard(_ d:Dynasty) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Text("COACHING STAFF").font(.headline)
            Text("Annual staff budget: $\(d.assistantSpending)K / $\(Dynasty.assistantBudget)K").font(.subheadline.bold())
            ProgressView(value:Double(d.assistantSpending),total:Double(Dynasty.assistantBudget)).tint(.orange)
            Text("Hire or release assistants in preseason before playing or recruiting. Skills improve after each completed season. Assistant hires reset when you change universities.").font(.caption2).foregroundStyle(.secondary)
            ForEach(AssistantRole.allCases.filter { $0 != .medical || d.season.injuriesAreEnabled },id:\.self) { role in
                VStack(alignment:.leading,spacing:5) {
                    Text(role.rawValue).font(.subheadline.bold()).foregroundStyle(.orange)
                    if let coach = d.assistant(for:role) {
                        HStack {
                            Text(coach.name).font(.headline)
                            Spacer()
                            Button("Release",role:.destructive) { change { _ = $0.releaseAssistant(role) } }
                                .buttonStyle(.bordered).disabled(!d.canManageStaff)
                        }
                        Text("Skill \(coach.skill)/95 • $\(coach.salaryThousands)K / year").font(.caption)
                    } else {
                        Text("Vacant").font(.caption).foregroundStyle(.secondary)
                        ForEach(d.assistantCandidates(for:role)) { candidate in
                            HStack {
                                VStack(alignment:.leading) {
                                    Text(candidate.name).font(.subheadline)
                                    Text("Skill \(candidate.skill) • $\(candidate.salaryThousands)K").font(.caption2)
                                }
                                Spacer()
                                Button("Hire") { change { _ = $0.hireAssistant(candidate.id,role:role) } }
                                    .buttonStyle(.bordered).disabled(!d.canManageStaff || candidate.salaryThousands > d.assistantFunds)
                            }
                        }
                    }
                    switch role {
                    case .recruiting: Text("Recruiting bonus: +\(d.recruitingStaffBonus) interest").font(.caption2)
                    case .development: Text("Offseason player growth bonus: +\(d.developmentStaffBonus)").font(.caption2)
                    case .scouting: Text("Initial scouting uncertainty: ±\(d.scoutingStaffRadius)").font(.caption2)
                    case .medical: Text("Round injury risk: \(d.season.injuryRiskPercent)% • Ordinary recovery shortened by up to \(d.season.rehabilitationBonus) rounds").font(.caption2)
                    }
                }.padding(8).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
            }
        }.padding(6)
    }
    private func recoveryDashboard(_ d:Dynasty) -> some View {
        ScrollView {
            VStack(alignment:.leading,spacing:12) {
                Button("Main menu",action:onExit).buttonStyle(.bordered)
                Text("COACHING CAREER • DISMISSED").font(.title2.bold()).foregroundStyle(.orange)
                Text("Your contract at \(d.school.name) has ended. Your career is not over. Accept a recovery offer to return to the bench.").font(.subheadline)
                Text("Reputation: \(d.reputation)/100 • Career: \(d.careerWins)–\(d.careerLosses)").font(.caption)
                ForEach(d.availableCoachingOffers) { offer in
                    VStack(alignment:.leading,spacing:4) {
                        HStack {
                            Text(d.season.league.school(offer.id)?.fullName ?? offer.id).font(.headline)
                            Spacer()
                            Button("Review offer") { proposedJob = offer }.buttonStyle(.borderedProminent).tint(.purple)
                        }
                        Text("\(offer.prestige)★ prestige • $\(offer.contract.salaryThousands)K / year • 3 seasons").font(.caption)
                        Text("Previous record: \(offer.previousWins)–\(offer.previousLosses) • Target \(offer.contract.targetWins) wins").font(.caption2)
                    }.padding(10).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                }
                Button("Delete dynasty",role:.destructive) { reset = true }.font(.caption)
            }.frame(maxWidth:640,alignment:.leading).padding(16).frame(maxWidth:.infinity)
        }
    }
    private func coachingDashboard(_ d:Dynasty) -> some View {
        let contract = d.contract
        return VStack(alignment:.leading,spacing:8) {
            Text("HEAD COACH • " + d.school.name).font(.headline)
            Text("Contract: \(contract.startYear)–\(contract.endYear+1) • $\(contract.salaryThousands)K per season").font(.subheadline.bold())
            Text("Reputation \(d.reputation)/100 • \(d.jobStanding.rawValue)").font(.caption)
            ProgressView(value:Double(d.reputation),total:100).tint(.orange)
            Text("Athletic director expectations").font(.headline)
            Text("Regular-season wins: \(d.regularSeasonWins) / \(contract.targetWins)").font(.caption)
            ProgressView(value:Double(min(d.regularSeasonWins,contract.targetWins)),total:Double(max(1,contract.targetWins))).tint(.green)
            Text(contract.expectsNationalBid ? "National tournament qualification required" : "National tournament qualification is a bonus").font(.caption)
            Text("Salary is fictional. Repeated severe underperformance may result in dismissal when a contract expires.").font(.caption2).foregroundStyle(.secondary)
            Divider()
            Text("Coaching carousel").font(.headline)
            if d.availableCoachingOffers.isEmpty {
                Text("Job offers appear after the offseason and must be accepted before playing or recruiting in the new season.").font(.caption2).foregroundStyle(.secondary)
            } else {
                ForEach(d.availableCoachingOffers) { offer in
                    VStack(alignment:.leading,spacing:4) {
                        HStack {
                            Text(d.season.league.school(offer.id)?.fullName ?? offer.id).font(.subheadline.bold())
                            Spacer()
                            Button("Review offer") { proposedJob = offer }.buttonStyle(.borderedProminent).tint(.purple)
                        }
                        Text("\(offer.prestige)★ prestige • $\(offer.contract.salaryThousands)K / year • 3 seasons").font(.caption)
                        Text("Previous record: \(offer.previousWins)–\(offer.previousLosses) • Win target: \(offer.contract.targetWins)").font(.caption2)
                    }.padding(6).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
                }
            }
            if let moves = d.coachingMoves, !moves.isEmpty {
                Text("Career moves").font(.headline)
                ForEach(moves.reversed()) { move in
                    Text("\(move.year): \(d.season.league.school(move.fromSchool)?.name ?? move.fromSchool) → \(d.season.league.school(move.toSchool)?.name ?? move.toSchool)").font(.caption)
                }
            }
            Divider()
            Text("Annual performance reviews").font(.headline)
            ForEach(d.history.reversed()) { year in
                if let review = year.coachReview {
                    VStack(alignment:.leading,spacing:4) {
                        Text("\(review.year) • \(d.season.league.school(review.schoolID)?.name ?? review.schoolID) • \(review.standing.rawValue)").font(.subheadline.bold())
                        Text("\(review.regularWins) wins / \(review.targetWins) target • Reputation \(review.reputation)").font(.caption)
                        Text((review.nationalBid ? "National bid" : "No national bid") + (review.renewed ? " • Contract extended" : "")).font(.caption2)
                    }.padding(6).frame(maxWidth:.infinity,alignment:.leading).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
                }
            }
        }.padding(6)
    }
    @ViewBuilder private func signingClasses(_ d:Dynasty) -> some View {
        if let classes = d.lastSigningClasses {
            Text("Previous offseason • National signing class rankings").font(.headline)
            if let rank = d.lastRecruitingRank {
                Text("Your program: #\(rank) of \(classes.count)").font(.subheadline.bold()).foregroundStyle(.orange)
            }
            Text("Based on actual freshman signings, weighted by stars and overall. Transfers and walk-ons excluded.").font(.caption2).foregroundStyle(.secondary)
            ForEach(Array(classes.enumerated()),id:\.element.id) { entry in
                let row = entry.element
                VStack(alignment:.leading,spacing:3) {
                    HStack {
                        Text("#\(entry.offset+1)").font(.caption.monospacedDigit())
                        Text(d.season.league.school(row.id)?.name ?? row.id).font(.subheadline.bold())
                        Spacer()
                        Text("\(row.score) pts").font(.caption.monospacedDigit())
                    }
                    Text("\(row.signings) signed • \(row.fiveStars) five-star • \(row.fourStars) four-star • \(row.threeStars) three-star").font(.caption2)
                }.padding(6).background(row.id == d.season.user ? Color.orange.opacity(0.15) : Color.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
            }
        } else {
            Text("Complete an offseason to see national recruiting class rankings.").font(.caption)
        }
    }
    private func recruitingHeader(_ d:Dynasty) -> some View {
        VStack(alignment:.leading,spacing:4) {
            HStack { Text("\(d.points)/100 points").foregroundStyle(.orange); Spacer(); Text("\(d.availableOffers) offers left • \(d.returningCount) returning") }.font(.caption.bold())
            HStack { Picker("Position",selection:$position) { Text("All").tag("All"); ForEach(Position.allCases,id:\.rawValue) { Text($0.rawValue).tag($0.rawValue) } }.pickerStyle(.menu); Toggle("Targets only",isOn:$targetsOnly).toggleStyle(.switch).font(.caption) }
            HStack {
                TextField("Search recruits or regions",text:$recruitQuery).textFieldStyle(.roundedBorder).font(.caption)
                Picker("Minimum stars",selection:$minimumStars) { ForEach(1...5,id:\.self) { Text("\($0)+★").tag($0) } }.pickerStyle(.menu)
            }
            Text("\(d.recruits.count) national recruits • \(d.earlyCommitmentCount) own • \(d.aiCommitments?.count ?? 0) rival commitments").font(.caption2).foregroundStyle(.secondary)
            if let pipelines = d.pipelines, !pipelines.isEmpty {
                Text("Pipelines: " + pipelines.keys.sorted().map { "\($0) L\(pipelines[$0] ?? 0)" }.joined(separator:" • "))
                    .font(.caption2).foregroundStyle(.orange).lineLimit(2)
            }
            Text("Scout 10 • Evaluate 20 • Contact 20 • Visit 30 • Offers free • NIL available: $\(d.nilRemaining)K • Early commitments from week 8; remaining signings in offseason.").font(.caption2).foregroundStyle(.secondary)
        }
    }
    private func recruitRow(_ r:Recruit,_ d:Dynasty) -> some View {
        let e = d.effort(r.id)
        return VStack(alignment:.leading,spacing:5) {
            HStack { Text(r.player.name).font(.subheadline.bold()); Spacer(); Text(String(repeating:"★",count:r.stars)).foregroundStyle(.orange).font(.caption) }
            Text("\(r.player.position.rawValue) • \(r.region) • \(r.player.heightLabel) • Interest \(d.interest(r))%").font(.caption2)
            if d.pipelineLevel(for:r.region) > 0 {
                Text("Regional pipeline L\(d.pipelineLevel(for:r.region)) • +\(d.pipelineBonus(for:r.region)) interest")
                    .font(.caption2).foregroundStyle(.green)
            }
            let hs = r.highSchoolStats
            Text(String(format:"HS averages: %.1f PPG • %.1f RPG • %.1f APG • %.1f SPG",hs.points,hs.rebounds,hs.assists,hs.steals))
                .font(.caption2).foregroundStyle(.secondary)
            if e.offered || e.scouted {
                ForEach(d.competitors(for:r)) { competitor in
                    let name = d.season.league.school(competitor.id)?.name ?? competitor.id
                    Text("Competing offer: \(name) • Interest \(competitor.interest)%")
                        .font(.caption2).foregroundStyle(d.interest(r) >= competitor.interest ? Color.green : Color.orange)
                }
            }
            if let commitment = d.aiCommitment(r.id) {
                Label("Committed to \(d.season.league.school(commitment.schoolID)?.name ?? commitment.schoolID) • Week \(commitment.round)",systemImage:"lock.fill").font(.caption.bold()).foregroundStyle(.orange)
            }
            if let week = e.committedRound {
                Label("Committed to \(d.school.name) • Week \(week)",systemImage:"checkmark.seal.fill")
                    .font(.caption.bold()).foregroundStyle(.green)
            }
            if e.scouted {
                Text("Priority: \(r.priority.rawValue)").font(.caption2).foregroundStyle(.orange)
                let grade = d.school.grade(r.campusPreference)
                Text("Campus preference: \(r.campusPreference.rawValue) • Your grade \(grade.letter) • +\(r.campusFitBonus(at:d.school)) interest")
                    .font(.caption2).foregroundStyle(.mint)
                Text("OVR \(scoutingLabel(r,r.player.overall,d)) • POT \(scoutingLabel(r,r.player.potential,d)) • SHO \(scoutingLabel(r,r.player.shooting,d)) • SPD \(scoutingLabel(r,r.player.speed,d)) • DEF \(scoutingLabel(r,r.player.defense,d))")
                    .font(.caption2).foregroundStyle(.secondary)
                Text("Target interest \(d.signingTarget(r))% • \(e.fullyEvaluated == true ? "Fully evaluated" : "Estimated ratings")")
                    .font(.caption2).foregroundStyle(.secondary)
                if e.fullyEvaluated != true {
                    Button("Evaluate prospect (20 pts)") { change { _ = $0.evaluate(r.id) } }
                        .font(.caption2).buttonStyle(.bordered).disabled(d.points < 20)
                }
            }
            if let week = e.visitRound {
                Text(e.visitBonus.map { "Campus visit completed • +\($0) interest" } ?? "Campus visit scheduled • Week \(week)")
                    .font(.caption2).foregroundStyle(.green)
            } else if e.scouted && e.offered && e.committedRound == nil {
                Button("Schedule campus visit (30 pts)") { change { _ = $0.scheduleVisit(r.id) } }
                    .font(.caption2).buttonStyle(.bordered).disabled(d.nextVisitRound(for:r.id) == nil)
            }
            nilControls(r.id,d).disabled(d.aiCommitment(r.id) != nil)
            HStack(spacing:5) {
                Button(e.scouted ? "Scouted" : "Scout") { change { _ = $0.scout(r.id) } }.disabled(e.scouted || d.points < 10)
                Button("Contact \(e.contact)/200") { change { _ = $0.contact(r.id) } }.disabled(d.points < 20 || e.contact >= 200 || e.committedRound != nil)
                Button(e.committedRound != nil ? "Committed" : e.offered ? "Withdraw" : "Offer") { change { if e.offered { $0.withdraw(r.id) } else { _ = $0.offer(r.id) } } }.disabled(e.committedRound != nil || (!e.offered && d.availableOffers == 0)).tint(e.offered ? .green:.blue)
            }.font(.caption2).buttonStyle(.bordered).disabled(d.aiCommitment(r.id) != nil)
        }.padding(6).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
    }
    private func scoutingLabel(_ recruit:Recruit,_ rating:Int,_ dynasty:Dynasty) -> String {
        guard let range = dynasty.scoutingRange(for:recruit,rating:rating) else { return "?" }
        return range.lowerBound == range.upperBound ? String(range.lowerBound) : "\(range.lowerBound)–\(range.upperBound)"
    }
    private func nilControls(_ id:String,_ d:Dynasty) -> some View {
        let amount = d.nilPledge(id)
        return HStack(spacing:6) {
            Text("NIL $\(amount)K").font(.caption2).foregroundStyle(.orange)
            Button("−$10K") { change { _ = $0.setNIL(id,amount:amount-10) } }.disabled(amount == 0)
            Button("+$10K") { change { _ = $0.setNIL(id,amount:amount+10) } }.disabled(amount >= 60 || d.nilRemaining < 10)
        }.font(.caption2).buttonStyle(.bordered)
    }
    private func rosterRow(_ p:Prospect,_ d:Dynasty) -> some View {
        VStack(alignment:.leading,spacing:4) {
            HStack { Text("#\(p.number) \(p.name)").font(.subheadline.bold()); Spacer(); Text("OVR \(p.overall) / POT \(p.potential)").font(.caption) }
            Text("\(p.position.rawValue) • \(p.year.rawValue) • \(p.heightLabel)").font(.caption2)
            if d.isRedshirting(p.id) {
                Label(d.season.medicalRedshirts.contains(p.id) ? "Medical redshirt • Eligibility preserved" : "Redshirt • Eligibility preserved",systemImage:"graduationcap.fill").font(.caption.bold()).foregroundStyle(.green)
                if d.canManageRedshirts {
                    Button("Cancel redshirt") { change { _ = $0.setRedshirt(p.id,enabled:false) } }.font(.caption2).buttonStyle(.bordered)
                }
            } else if d.hasUsedRedshirt(p.id) {
                Text("Redshirt year used").font(.caption2).foregroundStyle(.secondary)
            } else if p.year != .senior && d.canManageRedshirts {
                Button("Redshirt this season") { change { _ = $0.setRedshirt(p.id,enabled:true) } }.font(.caption2).buttonStyle(.bordered)
            }
            if let injury = d.season.injury(for:p.id) {
                Text(injury.type == .majorKnee ? "OUT FOR SEASON • " + injury.type.rawValue : "OUT • \(injury.type.rawValue) • Return round \(injury.returnRound)").font(.caption.bold()).foregroundStyle(.orange)
            }
            if d.canMedicalRedshirt(p.id) {
                Text("\(d.season.eligibleGames(for:p.id)) eligible games • Medical redshirt available").font(.caption2).foregroundStyle(.orange)
                Button("Grant medical redshirt") { change { _ = $0.medicalRedshirt(p.id) } }.font(.caption2).buttonStyle(.bordered)
            }
            if p.year != .senior {
                Text("Happiness \(d.happiness(p))% • " + (d.atRisk(p) ? "Transfer risk" : "Likely staying") + (d.school.starters.contains(where:{$0.id == p.id}) ? " • Projected starter" : " • Projected reserve")).font(.caption).foregroundStyle(d.atRisk(p) ? Color.orange : Color.green)
                managementActions { nilControls(p.id,d); Button("Meet (10 pts)") { change { _ = $0.meetPlayer(p.id) } }.disabled(d.points < 10 || d.market?.meetings.contains(p.id) == true).font(.caption2).buttonStyle(.bordered) }
            } else { Text("Graduating").font(.caption2).foregroundStyle(.secondary) }
        }.padding(6).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
    }
    private func portalHeader(_ d:Dynasty) -> some View {
        VStack(alignment:.leading,spacing:5) {
            Text("NIL reserved $\(d.nilSpent)K / $\(d.nilBudget)K • $\(d.nilRemaining)K free").font(.caption.bold()).foregroundStyle(.orange)
            Text("\(d.availableOffers) shared scholarship slots • \(d.school.roster.filter{d.atRisk($0)}.count) at risk").font(.caption)
            Text("Use Roster to retain players and Recruit to allocate NIL to freshmen. All pledges are fictional and reset yearly.").font(.caption2).foregroundStyle(.secondary)
            if d.market?.opened != true { Text("Portal opens after the national championship.").font(.caption) }
            else { Text("\(d.market?.candidates.count ?? 0) candidates • Offers settle when you advance the year.").font(.caption) }
        }
    }
    private func portalRow(_ p:PortalPlayer,_ d:Dynasty) -> some View {
        let offered = d.market?.offers.contains(p.id) == true
        return VStack(alignment:.leading,spacing:4) {
            HStack { Text(p.player.name).font(.subheadline.bold()); Spacer(); Text("OVR \(p.player.overall)").font(.caption) }
            Text("\(p.player.position.rawValue) • \(p.player.year.rawValue) • From \(d.season.league.school(p.source)?.name ?? p.source)").font(.caption2)
            Text("Interest \(d.portalInterest(p))% / Target \(p.targetInterest)%").font(.caption).foregroundStyle(d.portalInterest(p) >= p.targetInterest ? Color.green : Color.orange)
            managementActions { nilControls(p.id,d); Button(offered ? "Withdraw" : "Offer") { change { if offered { $0.withdrawTransfer(p.id) } else { _ = $0.offerTransfer(p.id) } } }.disabled(!offered && d.availableOffers == 0).font(.caption2).buttonStyle(.bordered) }
        }.padding(6).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
    }
    private func legacyDashboard(_ d:Dynasty) -> some View {
        VStack(alignment:.leading,spacing:8) {
            Text("PROGRAM LEGACY • " + d.school.name).font(.headline)
            Text("National titles: \(d.nationalTitleYears(schoolID:d.school.id).count)").font(.subheadline.bold()).foregroundStyle(.orange)
            Text(d.nationalTitleYears(schoolID:d.school.id).map(String.init).joined(separator:", ")).font(.caption)
            Text("Conference titles: \(d.conferenceTitleYears(schoolID:d.school.id).count)").font(.subheadline.bold())
            Text(d.conferenceTitleYears(schoolID:d.school.id).map(String.init).joined(separator:", ")).font(.caption)
            Text("Retired numbers").font(.headline)
            Text(d.retiredNumbers(schoolID:d.school.id).isEmpty ? "None yet" : d.retiredNumbers(schoolID:d.school.id).map { "#\($0)" }.joined(separator:" • ")).font(.caption)
            Text("National Hall of Fame").font(.headline)
            Text("Graduates qualify with a national Player of the Year award, two All-American seasons, or 2,000 recorded points. Retire an available jersey at your own school during preseason.").font(.caption2).foregroundStyle(.secondary)
            let entries = (d.hallOfFame ?? []).reversed()
            if entries.isEmpty { Text("No inductees yet.").font(.caption) }
            ForEach(Array(entries)) { entry in
                VStack(alignment:.leading,spacing:4) {
                    Text(entry.name + " • #" + String(entry.number)).font(.subheadline.bold())
                    Text((d.season.league.school(entry.schoolID)?.name ?? entry.schoolID) + " • \(entry.inductionYear)").font(.caption)
                    Text("National POY \(entry.nationalAwards) • All-American seasons \(entry.allAmericanSeasons) • Recorded PTS \(entry.recordedPoints)").font(.caption2)
                    if entry.schoolID == d.school.id {
                        if d.retiredNumbers(schoolID:entry.schoolID).contains(entry.number) {
                            Text("Number retired").font(.caption.bold()).foregroundStyle(.orange)
                        } else {
                            Button("Retire jersey") { change { _ = $0.retireJersey(entry.id) } }.buttonStyle(.bordered).disabled(!d.canRetireJersey(entry.id))
                        }
                    }
                }.padding(6).frame(maxWidth:.infinity,alignment:.leading).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
            }
        }.padding(6)
    }
    private func historyRow(_ y:DynastyYear,_ d:Dynasty) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text("\(y.year)–\(String((y.year+1)%100)) • \(y.wins)–\(y.losses) • Prestige \(y.prestige)/5").font(.headline)
            Text("Champion: \(d.season.league.school(y.champion)?.name ?? y.champion)" + (y.conferenceChampion ? " • Conference champion" : "")).font(.caption).foregroundStyle(.orange)
            Text("Graduated: \(y.graduates.joined(separator:", "))").font(.caption2)
            Text("Signed: \(y.signed.isEmpty ? "None" : y.signed.joined(separator:", "))").font(.caption2).foregroundStyle(.green)
            Text("Missed: \(y.missed.isEmpty ? "None" : y.missed.joined(separator:", "))").font(.caption2)
            Text("Walk-ons: \(y.walkOns.count)").font(.caption2)
            if let players = y.redshirtedPlayers, !players.isEmpty { Text("Redshirted: \(players.joined(separator:", "))").font(.caption2).foregroundStyle(.green) }
            if let players = y.medicalRedshirtedPlayers, !players.isEmpty { Text("Medical redshirts: \(players.joined(separator:", "))").font(.caption2).foregroundStyle(.orange) }
            if let rank = y.recruitingRank { Text("National signing class: #\(rank)").font(.caption.bold()).foregroundStyle(.orange) }
            if let winner = y.honors?.awards.first(where: { $0.id == "national-poy" }) { Text("National Player of the Year: " + winner.player.name).font(.caption2) }
            if let review = y.coachReview { Text("Coach review: \(review.standing.rawValue) • Reputation \(review.reputation)").font(.caption2) }
            if let report = y.marketReport {
                Text("NIL reserved: $\(report.nilSpent)K").font(.caption2)
                Text("Transfers in: \(report.arrived.joined(separator:", "))").font(.caption2).foregroundStyle(.green)
                Text("Transfers out: \(report.departed.joined(separator:", "))").font(.caption2).foregroundStyle(.orange)
                Text("Missed: \(report.missed.joined(separator:", ")) • Retention support: \(report.retained.joined(separator:", "))").font(.caption2)
            }
        }.padding(8).frame(maxWidth:.infinity,alignment:.leading).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
    }
}

private struct DynastyRecordBook: View {
    let dynasty: Dynasty
    @State private var national = false
    @State private var category: CareerStatCategory = .points
    var body: some View {
        VStack(alignment:.leading,spacing:8) {
            Text("CAREER RECORD BOOK").font(.headline)
            Picker("Scope",selection:$national) {
                Text("University").tag(false)
                Text("National").tag(true)
            }.pickerStyle(.segmented)
            Picker("Statistic",selection:$category) {
                ForEach(CareerStatCategory.allCases,id:\.self) { stat in Text(stat.rawValue).tag(stat) }
            }.pickerStyle(.menu)
            Text(national ? "All programs" : dynasty.school.fullName).font(.subheadline.bold()).foregroundStyle(.orange)
            Text("Recorded playable games only • \(dynasty.recordedCareerSeasons) seasons with box scores. Simulated games and earlier seasons without recorded box scores are excluded.").font(.caption2).foregroundStyle(.secondary)
            let rows = dynasty.careerRecords(schoolID:national ? nil : dynasty.school.id,category:category).prefix(50)
            if rows.isEmpty { Text("Play a completed game to begin the record book.").font(.caption) }
            ForEach(Array(rows.enumerated()),id:\.offset) { entry in
                let row = entry.element
                HStack {
                    Text("#\(entry.offset+1)").font(.caption.monospacedDigit()).frame(width:34)
                    VStack(alignment:.leading,spacing:2) {
                        Text(row.name).font(.subheadline.bold())
                        Text(row.schools.sorted().map { dynasty.season.league.school($0)?.name ?? $0 }.joined(separator:", ")).font(.caption2)
                        Text("\(row.games) GP • \(row.seasons.count) seasons").font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(category.value(row))").font(.headline.monospacedDigit()).foregroundStyle(.orange)
                }.padding(6).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
            }
        }.padding(6)
    }
}


private struct RecruitingWireView: View {
    let dynasty:Dynasty
    @State private var position = "All"
    @State private var region = "All"
    @State private var commitmentsOnly = false
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            Text("RECRUITING WIRE").font(.headline.bold()).foregroundStyle(.orange)
            Text("\(dynasty.year) class • \(dynasty.recruits.count) prospects • \(dynasty.earlyCommitmentCount) commitments to your school").font(.caption)
            ForEach(dynasty.recruitingWire()) { story in
                VStack(alignment:.leading,spacing:4) {
                    Text(story.category.uppercased()).font(.caption2.bold()).foregroundStyle(.mint)
                    Text(story.headline).font(.subheadline.bold())
                    Text(story.detail).font(.caption2).foregroundStyle(.secondary)
                }.padding(9).frame(maxWidth:.infinity,alignment:.leading)
                    .background(Color.white.opacity(0.07),in:RoundedRectangle(cornerRadius:8))
            }
            Text("NATIONAL PROSPECT RANKINGS").font(.caption.bold()).foregroundStyle(.orange)
            HStack {
                Picker("Position",selection:$position) {
                    Text("All positions").tag("All")
                    ForEach(Position.allCases,id:\.rawValue) { Text($0.rawValue).tag($0.rawValue) }
                }.pickerStyle(.menu)
                Picker("Region",selection:$region) {
                    Text("All regions").tag("All")
                    ForEach(dynasty.season.league.conferences,id:\.self) { Text($0).tag($0) }
                }.pickerStyle(.menu)
            }
            Toggle("Your commitments only",isOn:$commitmentsOnly).font(.caption)
            let rows = dynasty.prospectRankings().filter { row in
                (position == "All" || row.recruit.player.position.rawValue == position) &&
                (region == "All" || row.recruit.region == region) &&
                (!commitmentsOnly || dynasty.board[row.id]?.committedRound != nil)
            }
            Text("Showing top \(min(100,rows.count)) of \(rows.count) matching recruits. National rank stays unchanged by filters.").font(.caption2).foregroundStyle(.secondary)
            if rows.isEmpty { Text("No matching recruits.").font(.caption) }
            ForEach(Array(rows.prefix(100))) { row in
                VStack(alignment:.leading,spacing:4) {
                    HStack {
                        Text("#\(row.nationalRank)").font(.caption.monospacedDigit()).foregroundStyle(.orange)
                        Text(row.recruit.player.name).font(.subheadline.bold())
                        Spacer()
                        Text(String(repeating:"★",count:row.recruit.stars)).font(.caption).foregroundStyle(.yellow)
                    }
                    Text("\(row.recruit.player.position.rawValue) #\(row.positionRank) • \(row.recruit.region) #\(row.regionalRank)").font(.caption2)
                    if let commitment = dynasty.aiCommitment(row.id) {
                        Label("Committed to \(dynasty.season.league.school(commitment.schoolID)?.name ?? commitment.schoolID) • Week \(commitment.round)",systemImage:"lock.fill").font(.caption2.bold()).foregroundStyle(.orange)
                    } else if let week = dynasty.board[row.id]?.committedRound {
                        Label("Committed • Week \(week)",systemImage:"checkmark.seal.fill").font(.caption2.bold()).foregroundStyle(.green)
                    } else {
                        Text("Uncommitted to your program • Interest \(dynasty.interest(row.recruit))%").font(.caption2).foregroundStyle(.secondary)
                    }
                }.padding(8).frame(maxWidth:.infinity,alignment:.leading)
                    .background(Color.white.opacity(0.06),in:RoundedRectangle(cornerRadius:7))
            }
        }
    }
}
