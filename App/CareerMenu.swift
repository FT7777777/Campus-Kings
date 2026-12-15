import SwiftUI
import UIKit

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
    @State private var name = ""
    @State private var position: Position = .pg
    @State private var height = 74
    @State private var focus: TrainingSkill = .shooting
    @State private var activeGame: SeasonGame?
    @State private var showReset = false
    @State private var unreadableSave = false
    @State private var saveError = false
    @State private var resultError = false
    private func matchSettings(_ career: PlayerCareer) -> ExhibitionSettings {
        career.matchSettings(inheriting:gameSettings)
    }
    var body: some View {
        Group {
            if let game = activeGame, let c = career, let season = c.season, let school = c.school,
               let opponent = season.league.school(game.home == school.id ? game.away : game.home) {
                GameView(home:school,away:opponent,settings:matchSettings(c),halfLength:120,stage:game.stage(expanded:season.isExpanded),lockedPlayer:Position.allCases.firstIndex(of:c.position),onCareerFinish:{ h,a,box in
                    guard var updated = career else { return }
                    if updated.record(id:game.id,teamPoints:h,opponentPoints:a,stats:box) { store(updated) }
                    else { resultError = true }
                },onExit:{ activeGame = nil })
                .id(game.id)
            } else {
                VStack(alignment:.leading,spacing:8) {
                    HStack {
                        Button("Back",action:onExit).buttonStyle(.bordered)
                        Text("PLAYER CAREER").font(.title2.bold()).foregroundStyle(.purple)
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
        .onAppear { if career == nil && !saved.isEmpty { do { career = try PlayerCareer.loadSave(saved); unreadableSave = false } catch { unreadableSave = true; saveError = true } } }
        .alert("Career save error",isPresented:$saveError) { Button("OK",role:.cancel) {} } message: { Text("The existing saved data was not overwritten.") }
        .alert("Career result not recorded",isPresented:$resultError) { Button("OK",role:.cancel) {} } message: {
            Text("The final result could not be accepted. Your previous career save remains unchanged. Return to the hub to replay the match.")
        }
        .confirmationDialog("Delete this career and start over?",isPresented:$showReset,titleVisibility:.visible) {
            Button("Delete career",role:.destructive) { career = nil; saved = Data(); unreadableSave = false }
        }
    }
    private func change(_ action:(inout PlayerCareer)->Void) {
        guard var c = career else { return }; action(&c); store(c)
    }
    private func store(_ c:PlayerCareer) { guard let data = try? JSONEncoder().encode(c) else { saveError = true; return }; saved = data; career = c
        var trophies = Set<MatchAchievement>()
        if c.year > 1 || c.season?.phase == .complete { trophies.insert(.careerSeason) }
        if c.graduated { trophies.insert(.careerGraduate) }
        if let season = c.season, season.phase == .complete, season.champion == season.user { trophies.insert(.careerNational) }
        CompletionTrophies.award(trophies)
    }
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
        let portrait = UIDevice.current.userInterfaceIdiom == .phone
        let layout = portrait ? AnyLayout(VStackLayout(alignment:.leading,spacing:10)) : AnyLayout(HStackLayout(alignment:.top,spacing:14))
        return layout {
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
                    if !c.objectives.isEmpty {
                        Text("Season objectives").font(.headline)
                        ForEach(c.objectives) { goal in
                            VStack(alignment:.leading,spacing:3) {
                                HStack {
                                    Label(goal.title,systemImage:goal.completed ? "checkmark.circle.fill" : "circle")
                                        .font(.caption).foregroundStyle(goal.completed ? Color.green : Color.white)
                                    Spacer()
                                    Text("\(goal.progress)/\(goal.target)").font(.caption2.monospacedDigit())
                                }
                                ProgressView(value:Double(min(goal.target,goal.progress)),total:Double(goal.target)).tint(goal.completed ? .green : .purple)
                            }
                        }
                        Text("Objectives track progress; trust may rise or fall with form.").font(.caption2).foregroundStyle(.secondary)
                    }
                    if c.year > 0 {
                        let report = c.scoutingReport
                        VStack(alignment:.leading,spacing:5) {
                            Label("PRO SCOUTING",systemImage:"chart.line.uptrend.xyaxis").font(.caption.bold()).foregroundStyle(.orange)
                            Text(report.projection.rawValue).font(.subheadline.bold())
                            if report.projection == .unscouted {
                                Text("Complete 10 games this season for a scouting grade.").font(.caption2).foregroundStyle(.secondary)
                            } else {
                                Text("Scouting grade: \(report.grade)/100").font(.caption.monospacedDigit())
                                ProgressView(value:Double(report.grade),total:100).tint(.orange)
                            }
                            Text("Strengths: " + (report.strengths.isEmpty ? "Still developing" : report.strengths.joined(separator:", "))).font(.caption2)
                            Text("Development: " + (report.developmentNeeds.isEmpty ? "No major rating gaps" : report.developmentNeeds.joined(separator:", "))).font(.caption2)
                            Text("Fictional projection only; no professional draft or league yet.").font(.caption2).foregroundStyle(.secondary)
                        }.padding(8).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                    }
                    Text("Career totals • \(c.results.count) GP").font(.headline)
                    Text("\(c.total.points) PTS  •  \(c.total.rebounds) REB  •  \(c.total.assists) AST").font(.caption.monospacedDigit())
                    Text("\(c.total.steals) STL  •  \(c.total.turnovers) TO  •  \(c.experience) XP").font(.caption.monospacedDigit())
                    ForEach(c.achievements,id:\.self) { Label($0,systemImage:"trophy.fill").font(.caption).foregroundStyle(.yellow) }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.frame(maxWidth:.infinity)
            Divider()
            ScrollView {
                VStack(alignment:.leading,spacing:8) {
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
                        Text("Season history").font(.headline)
                        ForEach(c.seasonHistory) { line in
                            VStack(alignment:.leading,spacing:3) {
                                Text("Year \(line.year) • \(line.wins)–\(line.games-line.wins) • \(line.games) GP").font(.caption.bold())
                                Text(String(format:"%.1f PPG • %.1f RPG • %.1f APG",line.pointsPerGame,line.reboundsPerGame,line.assistsPerGame))
                                    .font(.caption.monospacedDigit())
                                Text("\(line.played) played • \(line.games-line.played) simulated").font(.caption2).foregroundStyle(.secondary)
                            }.frame(maxWidth:.infinity,alignment:.leading)
                            Divider()
                        }
                        Text("Game log").font(.headline)
                        ForEach(c.results.reversed()) { r in
                            HStack { VStack(alignment:.leading) { Text("Year \(r.year) • \(r.opponent) • \(r.teamPoints > r.opponentPoints ? "W" : "L") \(r.teamPoints)–\(r.opponentPoints)").font(.caption.bold()); Text(r.simulated ? "Simulated" : "Played").font(.caption2).foregroundStyle(.secondary) }; Spacer(); Text("\(r.stats.points) P / \(r.stats.rebounds) R / \(r.stats.assists) A").font(.caption.monospacedDigit()) }
                            Divider()
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.frame(maxWidth:.infinity)
        }
    }
}
