import UIKit
import SwiftUI
import SpriteKit

@main struct CampusKingsApp: App {
    var body: some Scene { WindowGroup { root } }
    @ViewBuilder private var root: some View {
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--ci-gameplay-smoke") {
            let league = League.generate()
            GameView(home:league.schools[0],away:league.schools[16],settings:ExhibitionSettings(),halfLength:120) {}
                .preferredColorScheme(.dark)
        } else {
            LeagueMenu()
        }
        #else
        LeagueMenu()
        #endif
    }
}

final class MatchController: ObservableObject {
    @Published var hud = HUD()
    @Published var achievementNotice: String? = nil
    private var achievementBook = (try? JSONDecoder().decode(GameplayAchievementBook.self,from:UserDefaults.standard.data(forKey:"gameplay.achievements.v1") ?? Data())) ?? GameplayAchievementBook()
    let court: CourtScene
    let home: School, away: School
    let leftHanded: Bool
    let thumbSensitivity: ThumbSensitivity
    let strongerControlContrast: Bool
    let quickTapShooting: Bool
    let hapticControls: Bool
    init(home: School, away: School, settings: ExhibitionSettings, halfLength: Double = 120, lockedPlayer: Int? = nil, stage: MatchStage = .exhibition, visitorVenue: Bool = false, scenario: ArcadeScenario? = nil) { self.home = home; self.away = away; leftHanded = settings.leftHanded ?? false; thumbSensitivity = settings.thumbSensitivity ?? .balanced; strongerControlContrast = settings.strongerControlContrast ?? false; quickTapShooting = settings.quickTapShooting ?? true; hapticControls = settings.haptics ?? true; court = CourtScene(size: CGSize(width: 940,height: 500), home: home, away: away, homeLineup: settings.depthCharts[home.id] ?? [:], awayLineup: settings.depthCharts[away.id] ?? [:], halfLength: halfLength, lockedPlayer:lockedPlayer, difficulty:settings.difficulty ?? .standard, courtStyle:settings.courtStyle ?? .classic, settings:settings, stage:stage, visitorVenue:visitorVenue, scenario:scenario); hud.seconds = Int(scenario?.seconds ?? halfLength); if let scenario { hud.home = scenario.homeScore; hud.away = scenario.awayScore; hud.half = 2; hud.shot = min(30,Int(scenario.seconds)) }; hud.status = "\(home.name) ball"; court.scaleMode = UIDevice.current.userInterfaceIdiom == .phone ? .resizeFill : .aspectFit; court.onHUD = { [weak self] value in self?.receive(value) } }
    private func receive(_ value: HUD) {
        if value.achievement != hud.achievement {
            let old = achievementBook
            let notices = achievementBook.observe(value.achievement)
            if achievementBook != old, let data = try? JSONEncoder().encode(achievementBook) {
                UserDefaults.standard.set(data,forKey:"gameplay.achievements.v1")
            }
            if let first = notices.first {
                achievementNotice = first + (notices.count > 1 ? " +\(notices.count-1) more" : "")
            }
        }
        if value.finished && !hud.finished {
            let key = "lifetime.matches.v1"
            var lifetime = (try? JSONDecoder().decode(LifetimeMatchRecord.self,from:UserDefaults.standard.data(forKey:key) ?? Data())) ?? LifetimeMatchRecord()
            lifetime.record(value.achievement,home:value.home,away:value.away)
            if let data = try? JSONEncoder().encode(lifetime) { UserDefaults.standard.set(data,forKey:key) }
        }
        if hapticControls, !value.paused, !value.finished, UIDevice.current.userInterfaceIdiom == .phone {
            let wasInWindow = hud.meter.map { abs($0-0.68) <= 0.045 } ?? false
            let inWindow = value.meter.map { abs($0-0.68) <= 0.045 } ?? false
            if inWindow && !wasInWindow { UISelectionFeedbackGenerator().selectionChanged() }
        }
        if hud != value { hud = value }
    }
    func reset() { court.resetMatch() }
}
struct HUD: Equatable {
    var home = 0, away = 0, half = 1, seconds = 120, shot = 30, makes = 0, attempts = 0, turnovers = 0
    var status = "Northbridge ball", offense = true, finished = false, paused = true
    var stamina = 100, homeFouls = 0, awayFouls = 0, freeThrows = 0, ftMade = 0, ftAttempts = 0, steals = 0
    var meter: Double? = nil
    var feedback = ""
    var canShoot = true, canPass = true, canDefend = false
    var careerStats = PlayerBox(), requestPass = false
    var canCallScreen = false, canRollPass = false
    var screenPhase: ScreenPhase? = nil
    var homeTimeouts = 4, timeoutActive = false, canCallTimeout = true
    var broadcastBreak: String? = "STARTING LINEUPS"
    var canCrossover = false
    var closeRangeShot = false
    var canAlleyOop = false
    var prefersSpin = false
    var heat = 0
    var buzzerTeam: Team? = nil
    var achievement = MatchAchievementSnapshot()
    var stealReady = false
    var shotOpenness = ""
    var canSwitchPlayer = false
    var canPumpFake = false
    var clock: String { String(format: "%d:%02d",seconds/60,seconds%60) }
    var period: String { half <= 2 ? "H\(half)" : "OT\(half-2)" }
}
struct GameView: View {
    @StateObject private var model: MatchController
    let onExit: () -> Void
    let onFinish: ((Int,Int) -> Void)?
    let onBoxFinish: ((Int,Int,RecordedGameBox) -> Void)?
    let onCareerFinish: ((Int,Int,PlayerBox) -> Void)?
    let lockedPlayer: Int?
    let stage: MatchStage
    let challengeObjective: String?
    let arcadeChallenge: ArcadeChallenge?
    let arcadeDifficulty: Difficulty
    init(home: School, away: School, settings: ExhibitionSettings, halfLength: Double = 120, stage: MatchStage = .exhibition, visitorVenue: Bool = false, onFinish: ((Int,Int) -> Void)? = nil, onBoxFinish: ((Int,Int,RecordedGameBox) -> Void)? = nil, lockedPlayer: Int? = nil, onCareerFinish: ((Int,Int,PlayerBox) -> Void)? = nil, challengeObjective: String? = nil, scenario: ArcadeScenario? = nil, arcadeChallenge: ArcadeChallenge? = nil, onExit: @escaping () -> Void) { _model = StateObject(wrappedValue: MatchController(home: home, away: away, settings: settings, halfLength: halfLength, lockedPlayer:lockedPlayer, stage:stage, visitorVenue:visitorVenue, scenario:scenario)); self.stage = stage; self.onExit = onExit; self.onFinish = onFinish; self.onBoxFinish = onBoxFinish; self.lockedPlayer = lockedPlayer; self.onCareerFinish = onCareerFinish; self.challengeObjective = challengeObjective; self.arcadeChallenge = arcadeChallenge; self.arcadeDifficulty = settings.difficulty ?? .standard }
    @State private var stick = CGSize.zero
    @GestureState private var thumbDragging = false
    @GestureState private var guardHeld = false
    @GestureState private var passHeld = false
    @GestureState private var shotHeld = false
    @State private var shooting = false
    @State private var shotCancel = false
    @State private var passAim = CGSize.zero
    @State private var moveAim = CGSize.zero
    @State private var sprinting = false
    @State private var showingBoxScore = false
    @State private var showingPlaybook = false
    var body: some View {
        GeometryReader { proxy in
            let portrait = UIDevice.current.userInterfaceIdiom == .phone && proxy.size.height > proxy.size.width
            let compact = proxy.size.height < 500
            if portrait {
                ZStack {
                    SpriteView(scene:model.court,options:[.ignoresSiblingOrder])
                        .ignoresSafeArea()
                    VStack(spacing:4) {
                        compactPhoneScoreboard
                        achievementOverlay
                        Spacer(minLength:0)
                        if !model.hud.paused && !model.hud.finished {
                            portraitControls
                        }
                    }.padding(.top,2)
                    if model.hud.paused || model.hud.finished {
                        pauseOverlay(compact:compact)
                            .frame(maxHeight:proxy.size.height*0.72)
                            .padding(.horizontal,12)
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                VStack(spacing:compact ? 4 : 10) {
                    scoreboard(portrait:false)
                    ZStack {
                        SpriteView(scene:model.court,options:[.ignoresSiblingOrder]).frame(maxWidth:.infinity,maxHeight:.infinity)
                        pauseOverlay(compact:compact)
                    }.clipShape(RoundedRectangle(cornerRadius:8))
                        .overlay(alignment:.top) { achievementOverlay }
                        .padding(.horizontal,4).layoutPriority(2)
                    HStack(spacing:10) {
                        if !model.leftHanded { joystick(size:compact ? 76 : 106); sprintControl } else { actionControls }
                        matchStatus(compact:compact,portrait:false)
                        if model.leftHanded { sprintControl; joystick(size:compact ? 76 : 106) } else { actionControls }
                    }.padding(.horizontal,12).padding(.bottom,compact ? 2 : 10)
                }.padding(.top,4)
            }
        }.background(Color(red:0.045,green:0.065,blue:0.10)).foregroundStyle(.white).preferredColorScheme(.dark)
        .statusBarHidden(UIDevice.current.userInterfaceIdiom == .phone)
        .sheet(isPresented:$showingBoxScore) {
            MatchBoxScore(court:model.court,homeName:model.home.name,awayName:model.away.name,
                canManage:lockedPlayer == nil && !model.hud.finished)
        }
        .sheet(isPresented:$showingPlaybook) { MatchPlaybookView(court:model.court) }
        .task(id:model.achievementNotice) {
            guard model.achievementNotice != nil else { return }
            try? await Task.sleep(nanoseconds:3_000_000_000)
            if !Task.isCancelled { model.achievementNotice = nil }
        }
        .onDisappear { model.court.setInput(.zero); model.court.setSprint(false); model.court.setGuard(false); model.court.cancelShotInput(); model.court.stopAudio() }
        .onChange(of:model.hud.paused) { _, paused in if paused { stick = .zero; passAim = .zero; moveAim = .zero; shooting = false; shotCancel = false; sprinting = false } }
        .onChange(of:model.hud.finished) { _, finished in if finished { onFinish?(model.hud.home,model.hud.away); onBoxFinish?(model.hud.home,model.hud.away,RecordedGameBox(home:model.court.boxScore(for:.home),away:model.court.boxScore(for:.away))); onCareerFinish?(model.hud.home,model.hud.away,model.court.careerStats) } }
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.willResignActiveNotification)) { _ in model.court.pauseIfActive(); stick = .zero; shooting = false; sprinting = false }
    }
    private var compactPhoneScoreboard: some View {
        HStack(spacing:5) {
            compactPhoneTeam(model.home,score:model.hud.home,possesses:model.hud.offense,fouls:model.hud.homeFouls)
            VStack(spacing:2) {
                Text("\(model.hud.period)  \(model.hud.clock)")
                    .font(.system(size:15,weight:.heavy,design:.monospaced))
                    .lineLimit(1).minimumScaleFactor(0.72)
                Text(model.hud.freeThrows > 0 ? "FT \(model.hud.freeThrows) LEFT" : "SHOT \(model.hud.shot)")
                    .font(.system(size:10,weight:.bold,design:.monospaced))
                    .foregroundStyle(model.hud.freeThrows == 0 && model.hud.shot <= 5 ? Color.red : Color.orange)
                    .lineLimit(1).minimumScaleFactor(0.75)
            }.frame(minWidth:70,maxWidth:95)
            compactPhoneTeam(model.away,score:model.hud.away,possesses:!model.hud.offense,fouls:model.hud.awayFouls)
            if lockedPlayer == nil {
                Button { model.court.callTimeout() } label: {
                    VStack(spacing:1) {
                        Text("TO").font(.system(size:9,weight:.heavy))
                        Text("\(model.hud.homeTimeouts)").font(.system(size:15,weight:.bold,design:.monospaced))
                    }.frame(width:44,height:44)
                }.buttonStyle(.plain)
                    .disabled(!model.hud.canCallTimeout || model.hud.finished || model.hud.broadcastBreak != nil)
                    .accessibilityLabel("Call timeout, \(model.hud.homeTimeouts) remaining")
            }
            Button { model.court.togglePause() } label: {
                Image(systemName:model.hud.paused ? "play.fill" : "pause.fill")
                    .font(.system(size:16,weight:.bold)).frame(width:44,height:44)
            }.buttonStyle(.plain)
                .accessibilityLabel(model.hud.paused ? "Resume" : "Pause")
        }
        .padding(.horizontal,8)
        .frame(height:44)
        .background(.black.opacity(model.strongerControlContrast ? 0.48 : 0.16),in:RoundedRectangle(cornerRadius:10))
        .shadow(color:.black.opacity(0.9),radius:1,x:0,y:1)
        .padding(.horizontal,8)
    }
    private func compactPhoneTeam(_ school:School,score:Int,possesses:Bool,fouls:Int) -> some View {
        HStack(spacing:4) {
            Capsule().fill(Color(teamHex:school.primary)).frame(width:4,height:30)
            VStack(alignment:.leading,spacing:1) {
                HStack(spacing:3) {
                    Text(school.abbreviation).font(.system(size:10,weight:.heavy)).lineLimit(1).minimumScaleFactor(0.7)
                    if possesses && !model.hud.finished {
                        Circle().fill(.orange).frame(width:6,height:6).accessibilityLabel("Possession")
                    }
                }
                HStack(alignment:.firstTextBaseline,spacing:3) {
                    Text("\(score)").font(.system(size:19,weight:.heavy,design:.monospaced)).lineLimit(1).minimumScaleFactor(0.7)
                    Text("F\(fouls)").font(.system(size:8,weight:.semibold,design:.monospaced)).foregroundStyle(.white.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.75)
                }
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
            .accessibilityElement(children:.combine)
    }
    private func scoreboard(portrait:Bool) -> some View {
                HStack(spacing: portrait ? 4 : 12) {
                    teamScore(portrait ? model.home.abbreviation : model.home.name.uppercased(),model.hud.home,Color(teamHex:model.home.primary),possession:model.hud.offense && !model.hud.finished,fouls:model.hud.homeFouls)
                    VStack(spacing: 2) {
                        Text(stage.rawValue.uppercased()).font(.system(size:8,weight:.heavy)).lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(stage.isChampionship ? Color.orange : Color.secondary)
                        Text("\(model.hud.period)  \(model.hud.clock)").font(.system(size:portrait ? 15 : 17,weight:.heavy,design:.monospaced)).lineLimit(1).minimumScaleFactor(0.7)
                        Text(model.hud.freeThrows > 0 ? "FT \(model.hud.freeThrows) LEFT" : "SHOT \(model.hud.shot)").font(.system(size:portrait ? 11 : 12,weight:.semibold,design:.monospaced)).lineLimit(1).minimumScaleFactor(0.75).foregroundStyle(model.hud.shot <= 5 ? Color.red : Color.orange)
                    }.frame(minWidth:portrait ? 72 : 100,maxWidth:.infinity)
                    teamScore(portrait ? model.away.abbreviation : model.away.name.uppercased(),model.hud.away,Color(teamHex:model.away.primary),possession:!model.hud.offense && !model.hud.finished,fouls:model.hud.awayFouls)
                    if lockedPlayer == nil {
                        Button { model.court.callTimeout() } label: {
                            VStack(spacing:2) {
                                Text(portrait ? "TO" : "TIMEOUT").font(.system(size:9,weight:.heavy))
                                Text("\(model.hud.homeTimeouts)").font(.headline.monospacedDigit())
                            }.frame(width:portrait ? 44 : 60,height:44)
                        }.buttonStyle(.plain).disabled(!model.hud.canCallTimeout || model.hud.finished || model.hud.broadcastBreak != nil)
                        .accessibilityLabel("Call timeout, \(model.hud.homeTimeouts) remaining")
                    }
                    Button { model.court.togglePause() } label: { Image(systemName: model.hud.paused ? "play.fill" : "pause.fill").frame(width:44,height:44) }.accessibilityLabel(model.hud.paused ? "Resume" : "Pause")
                }.padding(portrait ? 2 : 5).frame(height:portrait ? 54 : 64)
                    .background(Color.black.opacity(portrait ? 0 : 0.72),in:RoundedRectangle(cornerRadius:14))
                    .shadow(color:.black.opacity(0.9),radius:2,x:0,y:1).padding(.horizontal,8)
                    .layoutPriority(1)
    }
    @ViewBuilder private var achievementOverlay: some View {
        if let notice = model.achievementNotice {
            Label(notice,systemImage:"trophy.fill").font(.caption.bold())
                .foregroundStyle(.yellow).padding(9)
                .background(.black.opacity(0.88),in:RoundedRectangle(cornerRadius:10))
                .padding(4).allowsHitTesting(false)
        }
    }
    @ViewBuilder private func pauseOverlay(compact:Bool) -> some View {
                    if model.hud.paused || model.hud.finished {
                        ScrollView {
                        VStack(spacing:12) {
                            Text(model.hud.finished ? "FINAL" : model.hud.broadcastBreak ?? (model.hud.timeoutActive ? "TEAM TIMEOUT" : "PAUSED")).font(.headline.bold())
                            if model.hud.broadcastBreak == "STARTING LINEUPS" {
                                Text(stage.rawValue.uppercased()).font(.caption.bold()).foregroundStyle(.orange)
                                if let challengeObjective { Text(challengeObjective).font(.subheadline.bold()).foregroundStyle(.pink) }
                                matchdayPreview
                                lineupPreview
                                if UIDevice.current.userInterfaceIdiom == .phone {
                                    VStack(alignment:.leading,spacing:4) {
                                        Label("Drag to move • drag farther to sprint",systemImage:"move.3d")
                                        Label(model.quickTapShooting ? "Tap shoot • hold for timing • swipe down to cancel" : "Tap to fake • hold to shoot • swipe down to cancel",systemImage:"basketball")
                                        Label("Swipe pass or switch to aim",systemImage:"hand.draw")
                                        Label("Hold guard • steal when green",systemImage:"shield")
                                    }.font(.caption2).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)
                                }
                            }
                            if model.hud.finished {
                                if let team = model.hud.buzzerTeam {
                                    Label((team == .home ? model.home.name : model.away.name) + " • BUZZER BEATER!",systemImage:"clock.badge.checkmark")
                                        .font(.headline.bold()).foregroundStyle(.orange)
                                }
                                finalRecognition
                                if let challenge = arcadeChallenge {
                                    let box = RecordedGameBox(home:model.court.boxScore(for:.home),away:model.court.boxScore(for:.away))
                                    let passed = challenge.completed(home:model.hud.home,away:model.hud.away,box:box)
                                    VStack(spacing:4) {
                                        Label(passed ? "CHALLENGE COMPLETE!" : "CHALLENGE INCOMPLETE",systemImage:passed ? "medal.fill" : "arrow.clockwise")
                                            .font(.headline.bold()).foregroundStyle(passed ? Color.yellow : Color.orange)
                                        Text(challenge.progress(home:model.hud.home,away:model.hud.away,box:box)).font(.caption)
                                        if passed { Text(ArcadeMedal(difficulty:arcadeDifficulty).title + " medal result").font(.caption.bold()).foregroundStyle(.yellow) }
                                    }.padding(8).frame(maxWidth:.infinity)
                                        .background(Color.white.opacity(0.08),in:RoundedRectangle(cornerRadius:10))
                                }
                            }
                            if model.hud.broadcastBreak == "HALFTIME" || model.hud.finished { teamComparison }
                            Text(model.hud.status).font(.headline)
                            if model.hud.timeoutActive { Text("Energy recovered • \(model.hud.homeTimeouts) timeouts left • Set rotations and tactics").font(.caption).foregroundStyle(.orange) }
                            HStack {
                                Button("Box score & rotations") { showingBoxScore = true }.buttonStyle(.bordered)
                                if lockedPlayer == nil && !model.hud.finished { Button("Playbook") { showingPlaybook = true }.buttonStyle(.bordered) }
                            }
                            if !model.hud.finished { Button(model.hud.broadcastBreak == "STARTING LINEUPS" ? "Tip off" : model.hud.broadcastBreak == "HALFTIME" ? "Start second half" : model.hud.timeoutActive ? "End timeout" : "Resume") { model.court.togglePause() }.buttonStyle(.borderedProminent) }
                            if onFinish == nil && onBoxFinish == nil && onCareerFinish == nil { Button("Rematch") { model.reset(); stick = .zero; shooting = false; sprinting = false }.buttonStyle(.bordered) }
                            Button(onFinish == nil && onBoxFinish == nil && onCareerFinish == nil ? "Return to teams" : (model.hud.finished ? "Return to hub" : "Abandon match"), action:onExit).buttonStyle(.bordered)
                        }.padding(compact ? 8 : 16).frame(maxWidth:480)
                        }.frame(maxWidth:500).background(.black.opacity(0.92),in:RoundedRectangle(cornerRadius:12)).padding(4)
                    }
    }
    private var portraitControls: some View {
                    VStack(spacing:6) {
                        floatingMatchStatus
                            .frame(maxWidth:.infinity,alignment:.leading)
                            .allowsHitTesting(false)
                        HStack(spacing:8) {
                            if !model.leftHanded { Spacer(minLength:0) }
                            HStack(spacing:8) {
                                if model.leftHanded { joystick(size:100,autoSprint:true) }
                                phoneActions
                                if !model.leftHanded { joystick(size:100,autoSprint:true) }
                            }.padding(4)
                            if model.leftHanded { Spacer(minLength:0) }
                        }
                    }.padding(.horizontal,10).padding(.bottom,4).fixedSize(horizontal:false,vertical:true)
    }
    // Only live essentials occupy the court. Full statistics remain in Box Score.
    private var floatingMatchStatus: some View {
        VStack(alignment:.leading,spacing:3) {
            if let challengeObjective {
                Text(challengeObjective).font(.caption2.bold()).foregroundStyle(.white).lineLimit(2)
            }
            HStack(spacing:8) {
                Text(model.hud.status).font(.caption2.bold()).lineLimit(1)
                Spacer(minLength:0)
                Text("ENERGY \(model.hud.stamina)%").font(.system(size:10,weight:.bold,design:.monospaced))
                if !model.hud.shotOpenness.isEmpty {
                    Text(model.hud.shotOpenness).font(.system(size:9,weight:.heavy)).foregroundStyle(model.hud.shotOpenness == "OPEN" ? Color.green : model.hud.shotOpenness == "CONTESTED" ? Color.red : Color.yellow)
                }
                if model.hud.heat > 0 {
                    Image(systemName:"flame.fill").foregroundStyle(.orange)
                }
            }
            if let meter = model.hud.meter {
                GeometryReader { g in
                    ZStack(alignment:.leading) {
                        Capsule().fill(.black.opacity(0.25))
                        Capsule().fill(abs(meter-0.68) <= 0.045 ? Color.green : Color.orange)
                            .frame(width:g.size.width*CGFloat(meter))
                        Rectangle().fill(.green).frame(width:4).offset(x:g.size.width*0.68-2)
                    }
                }.frame(height:7).accessibilityLabel("Shot timing meter")
            } else if !model.hud.feedback.isEmpty {
                Text(model.hud.feedback).font(.caption2.bold()).foregroundStyle(.white).lineLimit(1)
            }
        }.foregroundStyle(.white)
            .shadow(color:.black.opacity(0.95),radius:2,x:0,y:1)
    }
    private func controlSurface(_ tint:Color,enabled:Bool) -> some View {
        let phone = UIDevice.current.userInterfaceIdiom == .phone
        return RoundedRectangle(cornerRadius:12)
            .fill(tint.opacity(enabled ? (phone ? (model.strongerControlContrast ? 0.42 : 0.14) : 0.85) : 0.06))
            .overlay(RoundedRectangle(cornerRadius:12)
                .strokeBorder(tint.opacity(enabled ? 0.85 : 0.20),lineWidth:model.strongerControlContrast && phone ? 2.5 : 1.5))
    }
    private func matchStatus(compact:Bool,portrait:Bool) -> some View {
        VStack(alignment:.leading,spacing:4) {
                        if let challengeObjective { Text(challengeObjective).font(.caption2.bold()).foregroundStyle(.pink).lineLimit(2) }
                        Text(model.hud.status).font(.caption.bold()).lineLimit(2)
                        if model.hud.heat > 0 {
                            Label(model.hud.heat == 3 ? "ON FIRE!" : "HEAT \(model.hud.heat)/3",systemImage:"flame.fill")
                                .font(.caption2.bold()).foregroundStyle(.orange)
                        }
                        if let phase = model.hud.screenPhase { Text(phase.rawValue).font(.caption2.bold()).foregroundStyle(.purple) }
                        if lockedPlayer != nil { Text("PTS \(model.hud.careerStats.points)  REB \(model.hud.careerStats.rebounds)  AST \(model.hud.careerStats.assists)  STL \(model.hud.careerStats.steals)").font(.system(size:10,design:.monospaced)).foregroundStyle(.orange) }; Text("FG \(model.hud.makes)/\(model.hud.attempts)  FT \(model.hud.ftMade)/\(model.hud.ftAttempts)  TO \(model.hud.turnovers)").font(.system(size:10,design:.monospaced)).foregroundStyle(.secondary)
                        Text("FOULS \(model.hud.homeFouls)–\(model.hud.awayFouls)   ENERGY \(model.hud.stamina)%").font(.system(size:10,design:.monospaced)).foregroundStyle(.secondary)
                        if let meter = model.hud.meter {
                            GeometryReader { g in
                                ZStack(alignment:.leading) {
                                    Capsule().fill(.white.opacity(0.14))
                                    Capsule().fill(abs(meter-0.68) <= 0.045 ? Color.green : Color.orange).frame(width:g.size.width*CGFloat(meter))
                                    Rectangle().fill(.green).frame(width:4).offset(x:g.size.width*0.68-2)
                                }
                            }.frame(height:7).accessibilityLabel("Shot timing meter")
                        } else if !model.hud.feedback.isEmpty { Text(model.hud.feedback).font(.caption2).foregroundStyle(.orange).lineLimit(1) }
                        if !compact && !portrait { Text("Hold SHOOT, release at green • Hold sprint to run").font(.caption2).foregroundStyle(.secondary) }
                    }.frame(maxWidth:.infinity,alignment:.leading)
    }
    private var phoneActions: some View {
        VStack(spacing:5) {
            HStack(spacing:5) {
                if model.hud.offense {
                    phonePassControl
                    shootControl
                    phoneAux("LOB",icon:"arrow.up.right",enabled:lockedPlayer == nil && model.hud.canAlleyOop) { model.court.alleyOop() }
                } else {
                    phoneSwitchControl
                    action(model.hud.stealReady ? "STEAL!" : "STEAL",color:model.hud.stealReady ? .green : .orange,enabled:model.hud.canDefend && model.hud.stealReady) { model.court.defend() }
                    Color.clear.frame(width:44,height:44).allowsHitTesting(false)
                }
            }
            HStack(spacing:5) {
                if model.hud.offense {
                    action(model.hud.canRollPass ? "ROLL" : "SCREEN",color:.purple,enabled:lockedPlayer == nil && (model.hud.canCallScreen || model.hud.canRollPass)) {
                        if model.hud.canRollPass { model.court.passToRoller() } else { model.court.callScreen() }
                    }
                    phoneMoveControl
                    phoneAux("FAKE",icon:"arrow.uturn.up",enabled:model.hud.canPumpFake) { model.court.pumpFake() }
                } else {
                    // Hold to shade the ball; release or drag the joystick to take over.
                    guardControl
                    Color.clear.frame(width:64,height:44).allowsHitTesting(false)
                    Color.clear.frame(width:44,height:44).allowsHitTesting(false)
                }
            }
        }
    }
    private var phoneSwitchControl: some View {
        let enabled = model.hud.canSwitchPlayer && !model.hud.paused && !model.hud.finished
        return Text("SWITCH").font(.system(size:11,weight:.heavy))
            .frame(width:64,height:44)
            .background(controlSurface(.blue,enabled:enabled))
            .foregroundStyle(enabled ? Color.white : Color.gray)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onEnded { value in
                guard enabled else { return }
                let dx = Double(value.translation.width), dy = Double(-value.translation.height)
                model.court.switchPlayer(aim:hypot(dx,dy) > 12 ? Vec(dx,dy).unit : nil)
            })
            .accessibilityLabel("Tap to switch defender near ball, swipe toward a defender")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if enabled { model.court.switchPlayer() } }
    }
    private var guardControl: some View {
        Text(guardHeld ? "GUARDING" : "GUARD").font(.system(size:10,weight:.heavy))
            .frame(width:64,height:44)
            .background(controlSurface(guardHeld ? .green : .cyan,enabled:model.hud.canDefend))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0)
                .updating($guardHeld) { _, active, _ in active = true }
                .onChanged { _ in model.court.setGuard(model.hud.canDefend) }
                .onEnded { _ in model.court.setGuard(false) })
            .onChange(of:guardHeld) { _, held in if !held { model.court.setGuard(false) } }
            .onDisappear { model.court.setGuard(false) }
            .accessibilityLabel("Hold to guard ball handler")
    }
    private func phoneAux(_ title:String,icon:String,enabled:Bool,perform:@escaping () -> Void) -> some View {
        Button(action:perform) {
            VStack(spacing:1) {
                Image(systemName:icon).font(.system(size:12,weight:.bold))
                Text(title).font(.system(size:9,weight:.heavy))
            }.frame(width:44,height:44)
                .background(controlSurface(Color.purple,enabled:enabled))
        }.buttonStyle(.plain).disabled(!enabled || model.hud.paused || model.hud.finished)
        .foregroundStyle(enabled ? Color.white : Color.gray)
    }
    private var phoneMoveControl: some View {
        let enabled = model.hud.canCrossover && !model.hud.paused && !model.hud.finished
        let sideways = abs(moveAim.width) > 12 && abs(moveAim.width) > abs(moveAim.height)*1.2
        return Text(sideways ? "SPIN" : "CROSS").font(.system(size:11,weight:.heavy))
            .frame(width:64,height:44)
            .background(controlSurface(Color.cyan,enabled:enabled)).shadow(color:.black.opacity(0.65),radius:1,x:0,y:1)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged { value in
                if enabled { moveAim = value.translation }
            }.onEnded { value in
                moveAim = .zero
                guard enabled else { return }
                let dx = Double(value.translation.width), dy = Double(-value.translation.height)
                model.court.crossover(aim:hypot(dx,dy) > 12 ? Vec(dx,dy).unit : nil)
            })
            .accessibilityLabel("Tap to cross, swipe sideways to spin")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if enabled { model.court.crossover() } }
    }
    private var phonePassControl: some View {
        let enabled = model.hud.canPass && !model.hud.paused && !model.hud.finished
        return ZStack {
            Text(model.hud.requestPass ? "CALL" : "PASS").font(.system(size:11,weight:.heavy))
            if hypot(passAim.width,passAim.height) > 12 {
                Image(systemName:"arrow.up").rotationEffect(.radians(atan2(Double(passAim.width),Double(-passAim.height))))
                    .font(.system(size:16,weight:.bold)).offset(y:-17)
            }
        }.frame(width:64,height:44)
            .background(controlSurface(Color.blue,enabled:enabled)).shadow(color:.black.opacity(0.65),radius:1,x:0,y:1)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).updating($passHeld) { _, active, _ in active = true }.onChanged { value in
                if enabled {
                    passAim = value.translation
                    let dx = Double(value.translation.width), dy = Double(-value.translation.height)
                    model.court.previewPass(hypot(dx,dy) > 12 ? Vec(dx,dy).unit : nil)
                }
            }.onEnded { value in
                passAim = .zero
                model.court.clearPassPreview()
                guard enabled else { return }
                let dx = Double(value.translation.width), dy = Double(-value.translation.height)
                model.court.pass(aim:hypot(dx,dy) > 12 ? Vec(dx,dy).unit : nil)
            })
            .onChange(of:passHeld) { _, held in if !held { passAim = .zero; model.court.clearPassPreview() } }
            .onDisappear { model.court.clearPassPreview() }
            .accessibilityLabel(model.hud.requestPass ? "Call for ball" : "Tap to pass, or swipe toward teammate")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if enabled { model.court.pass() } }
    }
    private var actionControls: some View {
        VStack(spacing:5) {
                        HStack(spacing:6) {
                            action(model.hud.requestPass ? "CALL" : "PASS",color:.blue,enabled:model.hud.canPass) { model.court.pass() }
                            shootControl
                        }
                        HStack(spacing:6) {
                            if lockedPlayer == nil && model.hud.offense {
                                action(model.hud.canRollPass ? "ROLL PASS" : model.hud.canAlleyOop && model.hud.screenPhase == nil ? "LOB" : "SCREEN",color:.purple,enabled:model.hud.canCallScreen || model.hud.canRollPass || (model.hud.canAlleyOop && model.hud.screenPhase == nil)) {
                                    if model.hud.canRollPass { model.court.passToRoller() }
                                    else if model.hud.canAlleyOop && model.hud.screenPhase == nil { model.court.alleyOop() }
                                    else { model.court.callScreen() }
                                }
                            } else {
                                action("SWITCH",color:.gray,enabled:model.hud.canDefend && lockedPlayer == nil) { model.court.switchPlayer() }
                            }
                            if model.hud.offense {
                                action(model.hud.prefersSpin ? "SPIN" : "CROSS",color:.cyan,enabled:model.hud.canCrossover && (!model.hud.prefersSpin || model.hud.stamina >= 40)) { model.court.crossover() }
                                    .accessibilityLabel(model.hud.prefersSpin ? "Spin move" : "Crossover")
                            } else {
                                action("STEAL",color:.red,enabled:model.hud.canDefend) { model.court.defend() }
                            }
                        }
                    }
    }
    private var shootControl: some View {
        let phone = UIDevice.current.userInterfaceIdiom == .phone
        return ZStack(alignment:.bottom) {
            Text(shotCancel ? "CANCEL" : shooting ? "RELEASE" : model.hud.closeRangeShot ? "FINISH" : "SHOOT")
                .font(.system(size:11,weight:.heavy))
                .frame(maxWidth:.infinity,maxHeight:.infinity)
            if shooting, let meter = model.hud.meter {
                GeometryReader { g in
                    ZStack(alignment:.leading) {
                        Capsule().fill(.black.opacity(0.55))
                        Capsule().fill(abs(meter-0.68) <= 0.045 ? Color.green : Color.orange).frame(width:g.size.width*CGFloat(meter))
                        Rectangle().fill(.green).frame(width:3).offset(x:g.size.width*0.68-1.5)
                    }
                }.frame(height:5).padding(.horizontal,5).padding(.bottom,4)
            }
        }.frame(width:64,height:44)
            .background(controlSurface(Color.orange,enabled:model.hud.canShoot)).shadow(color:.black.opacity(0.65),radius:1,x:0,y:1)
            .foregroundStyle(model.hud.canShoot ? Color.white : Color.gray)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).updating($shotHeld) { _, active, _ in active = true }.onChanged { value in
                guard model.hud.canShoot, !model.hud.paused, !model.hud.finished else { return }
                if !shooting { shooting = true; shotCancel = false; model.court.beginShot() }
                shotCancel = phone && value.translation.height > 32
            }.onEnded { _ in
                if shooting {
                    shooting = false
                    if shotCancel { model.court.cancelShotInput() }
                    else { model.court.releaseShot(quickTap:phone && model.quickTapShooting) }
                }
                shotCancel = false
            })
            .onChange(of:shotHeld) { _, held in if !held && shooting { shooting = false; shotCancel = false; model.court.cancelShotInput() } }
            .onDisappear { if shooting { shooting = false; shotCancel = false; model.court.cancelShotInput() } }
            .accessibilityLabel(phone && model.quickTapShooting ? "Tap to shoot, hold for timing, swipe down to cancel" : "Tap to fake, hold and release to shoot")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.court.shoot() }
    }
    private var sprintControl: some View {
        Text("RUN").font(.system(size:10,weight:.heavy)).frame(width:44,height:44)
            .background(Color.green.opacity(sprinting ? 0.85 : 0.28),in:RoundedRectangle(cornerRadius:8))
            .gesture(DragGesture(minimumDistance:0).onChanged { _ in
                guard !model.hud.paused, !model.hud.finished else { return }; sprinting = true; model.court.setSprint(true)
            }.onEnded { _ in sprinting = false; model.court.setSprint(false) })
            .accessibilityLabel("Hold to sprint")
    }
    private func teamScore(_ name:String,_ score:Int,_ color:Color,possession:Bool,fouls:Int)->some View {
        HStack(spacing:6) {
            RoundedRectangle(cornerRadius:2).fill(color).frame(width:4,height:38)
            VStack(alignment:.leading,spacing:2) {
                Text(name).font(.system(size:10,weight:.heavy)).lineLimit(1).minimumScaleFactor(0.65)
                HStack(spacing:4) {
                    Text("\(score)").font(.system(size:23,weight:.heavy,design:.monospaced)).lineLimit(1).minimumScaleFactor(0.7)
                    if possession { Image(systemName:"basketball.fill").font(.system(size:10)).foregroundStyle(.orange).accessibilityLabel("Possession") }
                    Spacer(minLength:0)
                    Text("PF \(fouls)").font(.system(size:9,design:.monospaced)).lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(.secondary)
                }
            }
        }.padding(5).frame(maxWidth:.infinity).frame(height:50).background(Color.black.opacity(UIDevice.current.userInterfaceIdiom == .phone ? 0 : 0.35),in:RoundedRectangle(cornerRadius:8))
    }
    private var matchdayPreview: some View {
        VStack(spacing:9) {
            Label(model.court.venueTitle,systemImage:"building.columns.fill")
                .font(.caption.bold()).multilineTextAlignment(.center)
            if stage.isNeutralVenue {
                Text("NEUTRAL SITE • POSTSEASON").font(.caption2.bold()).foregroundStyle(.orange)
            }
            HStack(spacing:10) {
                matchdaySchool(model.home)
                Text("VS").font(.caption.bold()).foregroundStyle(.secondary)
                matchdaySchool(model.away)
            }
            let h = model.home.starters, a = model.away.starters
            scoutingRow("SHOOTING",home:h.map(\.shooting).reduce(0,+)/5,away:a.map(\.shooting).reduce(0,+)/5)
            scoutingRow("DEFENSE",home:h.map(\.defense).reduce(0,+)/5,away:a.map(\.defense).reduce(0,+)/5)
            scoutingRow("SPEED",home:h.map(\.speed).reduce(0,+)/5,away:a.map(\.speed).reduce(0,+)/5)
        }.padding(10).background(.white.opacity(0.07),in:RoundedRectangle(cornerRadius:12))
    }
    private func matchdaySchool(_ school:School) -> some View {
        VStack(spacing:4) {
            Text(school.identity.mascotSymbol).font(.system(size:30)).accessibilityHidden(true)
            Text(school.abbreviation).font(.headline.bold())
            Text(school.mascot).font(.caption2.bold()).lineLimit(1)
            Text("OVR " + String(school.overall)).font(.caption.bold().monospacedDigit())
        }.padding(8).frame(maxWidth:.infinity)
            .background(Color(teamHex:school.primary).opacity(0.55),in:RoundedRectangle(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(Color(teamHex:school.secondary),lineWidth:1))
    }
    private func scoutingRow(_ title:String,home:Int,away:Int) -> some View {
        HStack(spacing:8) {
            Text(String(home)).frame(width:24)
            GeometryReader { g in
                Capsule().fill(.white.opacity(0.10))
                    .overlay(alignment:.trailing) { Capsule().fill(Color(teamHex:model.home.primary)).frame(width:g.size.width*CGFloat(home)/100) }
            }.frame(height:6)
            Text(title).font(.system(size:9,weight:.heavy)).frame(width:66)
            GeometryReader { g in
                Capsule().fill(.white.opacity(0.10))
                    .overlay(alignment:.leading) { Capsule().fill(Color(teamHex:model.away.primary)).frame(width:g.size.width*CGFloat(away)/100) }
            }.frame(height:6)
            Text(String(away)).frame(width:24)
        }.font(.caption2.bold().monospacedDigit())
    }
    private var lineupPreview: some View {
        HStack(alignment:.top,spacing:12) {
            ForEach(Team.allCases,id:\.self) { team in
                VStack(alignment:.leading,spacing:3) {
                    Text(team == .home ? model.home.name : model.away.name).font(.caption.bold()).lineLimit(1)
                    ForEach(model.court.boxScore(for:team).filter { $0.active }) { row in
                        Text("\(Position.allCases[row.slot%5].rawValue)  #\(row.number) \(row.name)")
                            .font(.system(size:10)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        }
    }
    private var finalRecognition: some View {
        let winner = model.hud.home > model.hud.away ? model.home : model.away
        return VStack(spacing:5) {
            if model.hud.home == model.hud.away {
                Text("TIE GAME • CHALLENGE INCOMPLETE").font(.headline.bold()).foregroundStyle(.orange)
            } else if stage.isChampionship {
                HStack(spacing:12) {
                    Text(winner.identity.mascotSymbol).font(.system(size:36)).accessibilityHidden(true)
                    Image(systemName:"trophy.fill").font(.system(size:38)).foregroundStyle(.yellow)
                    Text(winner.identity.mascotSymbol).font(.system(size:36)).accessibilityHidden(true)
                }.padding(10).frame(maxWidth:.infinity)
                    .background(Color(teamHex:winner.primary),in:RoundedRectangle(cornerRadius:10))
                    .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(Color(teamHex:winner.secondary),lineWidth:2))
                Text(stage.celebrationTitle ?? "CHAMPIONS!").font(.headline.bold()).foregroundStyle(.yellow)
                Text(winner.fullName.uppercased()).font(.caption.bold()).multilineTextAlignment(.center)
                Text("CHAMPIONSHIP BANNER EARNED").font(.caption2.bold()).foregroundStyle(.yellow)
            } else {
                Text(winner.name + " wins").font(.headline.bold())
            }
            if model.hud.home != model.hud.away, let row = model.court.playerOfGame() {
                HStack(spacing:8) {
                    Image(systemName:"star.fill").foregroundStyle(.orange)
                    VStack(alignment:.leading,spacing:2) {
                        Text("PLAYER OF THE GAME").font(.caption2.bold()).foregroundStyle(.orange)
                        Text("#\(row.number) \(row.name)").font(.caption.bold())
                        Text("PTS \(row.stats.points)  REB \(row.stats.rebounds)  AST \(row.stats.assists)  STL \(row.stats.steals)").font(.caption2.monospacedDigit())
                    }
                }.padding(6).frame(maxWidth:.infinity,alignment:.leading).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:6))
            }
        }
    }
    private var teamComparison: some View {
        let h = model.court.teamTotals(for:.home), a = model.court.teamTotals(for:.away)
        return VStack(spacing:3) {
            HStack {
                Text(model.home.abbreviation).font(.caption.bold())
                Spacer()
                Text("\(model.hud.home) – \(model.hud.away)").font(.title3.bold().monospacedDigit())
                Spacer()
                Text(model.away.abbreviation).font(.caption.bold())
            }
            comparisonRow("\(h.makes)/\(h.attempts)","Field goals","\(a.makes)/\(a.attempts)")
            comparisonRow("\(h.freeThrowsMade)/\(h.freeThrowsAttempted)","Free throws","\(a.freeThrowsMade)/\(a.freeThrowsAttempted)")
            comparisonRow("\(h.rebounds)","Rebounds","\(a.rebounds)")
            comparisonRow("\(h.assists)","Assists","\(a.assists)")
            comparisonRow("\(h.turnovers)","Turnovers","\(a.turnovers)")
            comparisonRow("\(h.steals)","Steals","\(a.steals)")
        }.padding(6).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:6))
    }
    private func comparisonRow(_ h:String,_ label:String,_ a:String)->some View {
        HStack {
            Text(h).frame(maxWidth:.infinity)
            Text(label).foregroundStyle(.secondary).frame(width:100)
            Text(a).frame(maxWidth:.infinity)
        }.font(.caption2.monospacedDigit())
    }
    private func action(_ name:String,color:Color,enabled:Bool,perform:@escaping ()->Void)->some View {
        Button(action:perform) { Text(name).font(.system(size:11,weight:.heavy)).frame(width:64,height:44).background(controlSurface(color,enabled:enabled)).shadow(color:.black.opacity(0.65),radius:1,x:0,y:1) }.buttonStyle(.plain).disabled(!enabled || model.hud.paused || model.hud.finished).foregroundStyle(enabled ? .white : .gray)
    }
    private func joystick(size:CGFloat,autoSprint:Bool = false)->some View {
        ZStack {
            Circle().fill(.white.opacity(0.09)).overlay(Circle().stroke(.white.opacity(0.28),lineWidth:2))
            if autoSprint { Circle().strokeBorder(Color.green.opacity(sprinting ? 0.9 : 0.3),style:StrokeStyle(lineWidth:3,dash:[5,4])).padding(5) }
            Image(systemName:"plus").foregroundStyle(.white.opacity(0.2))
            Circle().fill(.white.opacity(autoSprint ? 0.24 : 0.65))
                .overlay(Circle().strokeBorder(.white.opacity(0.72),lineWidth:1.5))
                .frame(width:size*0.36,height:size*0.36).offset(stick)
        }.frame(width:size,height:size).contentShape(Circle())
        .gesture(DragGesture(minimumDistance:0,coordinateSpace:.local)
            .updating($thumbDragging) { _, active, _ in active = true }
            .onChanged { v in
                guard !model.hud.paused, !model.hud.finished else { return }
                let radius = size*0.32
                if autoSprint {
                    let result = ThumbControl.movement(Vec(Double(v.translation.width),Double(-v.translation.height)),radius:Double(radius)*model.thumbSensitivity.travelMultiplier,wasSprinting:sprinting)
                    stick = CGSize(width:CGFloat(result.input.x)*radius,height:-CGFloat(result.input.y)*radius)
                    model.court.setInput(result.input)
                    sprinting = result.sprint; model.court.setSprint(sprinting)
                } else {
                    let x = v.location.x-size/2, y = v.location.y-size/2
                    let divisor = max(radius,hypot(x,y)); stick = CGSize(width:x/divisor*radius,height:y/divisor*radius)
                    model.court.setInput(Vec(Double(x/divisor),Double(-y/divisor)))
                }
            }.onEnded { _ in stick = .zero; model.court.setInput(.zero); if autoSprint { sprinting = false; model.court.setSprint(false) } })
        .onChange(of:thumbDragging) { _, active in
            if !active { stick = .zero; model.court.setInput(.zero); if autoSprint { sprinting = false; model.court.setSprint(false) } }
        }.accessibilityLabel(autoSprint ? "Movement joystick, drag from touch point, drag farther to sprint" : "Movement joystick")
    }
}

private struct MatchBoxScore: View {
    let court: CourtScene
    let homeName: String, awayName: String
    let canManage: Bool
    @Environment(\.dismiss) private var dismiss
    @State private var team: Team = .home
    @State private var rows: [Game.BoxScoreRow] = []
    @State private var pending: [Int:String] = [:]
    @State private var feedback = ""
    @State private var automatic = true
    private func refresh() {
        rows = court.boxScore(for:team)
        pending = court.pendingSubstitutions
        automatic = court.automaticHomeRotations
    }
    var body: some View {
        NavigationStack {
            VStack(alignment:.leading,spacing:8) {
                Picker("Team",selection:$team) {
                    Text(homeName).tag(Team.home)
                    Text(awayName).tag(Team.away)
                }.pickerStyle(.segmented)
                HStack {
                    Text("Starter points: \(rows.filter { $0.started }.reduce(0) { $0 + $1.stats.points })")
                    Spacer()
                    Text("Bench points: \(rows.filter { !$0.started }.reduce(0) { $0 + $1.stats.points })")
                }.font(.caption.bold())
                if canManage && team == .home {
                    Toggle("Automatic home rotations",isOn:Binding(get:{automatic},set:{ value in
                        court.setAutomaticHomeRotations(value); refresh()
                    })).font(.caption)
                    Text("Select a reserve to substitute at the next possession reset. Play resumes from the pause menu.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if !feedback.isEmpty { Text(feedback).font(.caption).foregroundStyle(.orange) }
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:8) {
                        ForEach(rows) { row in
                            HStack {
                                VStack(alignment:.leading,spacing:3) {
                                    HStack {
                                        Text("#\(row.number) \(row.name)").font(.headline)
                                        if row.stats.fouls >= 5 {
                                            Text(row.active ? "5+ FOULS" : "FOULED OUT").font(.caption2.bold()).foregroundStyle(.red)
                                        } else if row.stats.fouls >= 2 {
                                            Text("\(row.stats.fouls) PF").font(.caption2.bold()).foregroundStyle(.orange)
                                        }
                                    }
                                    Text(row.started ? "Original starter" : "Original reserve").font(.caption2).foregroundStyle(.secondary)
                                    Text("\(Position.allCases[row.slot % 5].rawValue) • \(row.active ? "On court" : "Bench") • Energy \(row.energy)% • \(row.seconds/60):\(String(format:"%02d",row.seconds%60))")
                                        .font(.caption).foregroundStyle(.secondary)
                                    Text("PTS \(row.stats.points)   REB \(row.stats.rebounds)   AST \(row.stats.assists)   STL \(row.stats.steals)")
                                        .font(.caption.monospacedDigit())
                                    Text("FG \(row.stats.makes)/\(row.stats.attempts)   FT \(row.stats.freeThrowsMade)/\(row.stats.freeThrowsAttempted)   TO \(row.stats.turnovers)   PF \(row.stats.fouls)")
                                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if canManage && team == .home && !row.active && row.stats.fouls < 5, let id = row.rosterID {
                                    if pending[row.slot] == id {
                                        Button("Cancel") { court.cancelSubstitution(slot:row.slot); feedback = "Request canceled."; refresh() }
                                            .buttonStyle(.bordered)
                                    } else {
                                        Button("Sub in") {
                                            let accepted = court.requestSubstitution(slot:row.slot,rosterID:id)
                                            refresh()
                                            feedback = accepted ? (pending[row.slot] == id ? "Substitution queued." : "Substitution made.") : "Substitution unavailable."
                                        }.buttonStyle(.borderedProminent)
                                    }
                                }
                            }.padding(8).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                        }
                    }
                }
            }.padding().navigationTitle("Box score & rotations").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
                .onAppear { refresh() }
                .onChange(of:team) { _, _ in feedback = ""; refresh() }
        }.preferredColorScheme(.dark)
    }
}

private struct MatchPlaybookView: View {
    let court: CourtScene
    @Environment(\.dismiss) private var dismiss
    @State private var offense: OffensivePlaybook = .balanced
    @State private var defense: DefensivePlaybook = .man
    @State private var failed = false
    var body: some View {
        NavigationStack {
            Form {
                Section("Offense") {
                    Picker("Formation",selection:$offense) {
                        ForEach(OffensivePlaybook.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                    }
                    switch offense {
                    case .balanced: Text("Traditional wings and two interior players.")
                    case .spread: Text("Spread teammates around the perimeter to open driving lanes.")
                    case .highLow: Text("Place a forward at the high post and a center near the rim.")
                    }
                }
                Section("Defense") {
                    Picker("Formation",selection:$defense) {
                        ForEach(DefensivePlaybook.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                    }
                    switch defense {
                    case .man: Text("Each teammate follows their assigned opponent.")
                    case .zone: Text("Two high defenders and three low defenders protect areas and shift toward the ball.")
                    case .pressure: Text("Tighter man coverage and faster pursuit, at the cost of additional stamina.")
                    case .fullCourtPress: Text("Pressure the opponent in the backcourt, trap near the sideline and force quicker passes. Uses extra energy and can leave an opponent open.")
                    }
                }
                Text("Changes affect AI teammate movement when you resume; you still control the selected player.").font(.caption)
                if failed { Text("Pause an active team-controlled match to change tactics.").foregroundStyle(.red) }
            }
            .navigationTitle("Coaching playbook")
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Apply") {
                        if court.setPlaybook(offense:offense,defense:defense) { dismiss() }
                        else { failed = true }
                    }
                }
            }
        }
        .onAppear { offense = court.homeOffense; defense = court.homeDefense }
    }
}
