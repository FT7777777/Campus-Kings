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
    init(home: School, away: School, settings: ExhibitionSettings, halfLength: Double = 120, lockedPlayer: Int? = nil, stage: MatchStage = .exhibition, visitorVenue: Bool = false, scenario: ArcadeScenario? = nil) { self.home = home; self.away = away; leftHanded = settings.leftHanded ?? false; thumbSensitivity = settings.thumbSensitivity ?? .balanced; strongerControlContrast = settings.strongerControlContrast ?? false; quickTapShooting = settings.quickTapShooting ?? true; hapticControls = settings.haptics ?? true; court = CourtScene(size: CGSize(width: 940,height: 500), home: home, away: away, homeLineup: settings.depthCharts[home.id] ?? [:], awayLineup: settings.depthCharts[away.id] ?? [:], halfLength: halfLength, lockedPlayer:lockedPlayer, difficulty:settings.difficulty ?? .standard, courtStyle:settings.courtStyle ?? .classic, settings:settings, stage:stage, visitorVenue:visitorVenue, scenario:scenario); hud.seconds = Int(scenario?.seconds ?? halfLength); if let scenario { hud.home = scenario.homeScore; hud.away = scenario.awayScore; hud.half = 2; hud.shot = min(30,Int(scenario.seconds)) }; hud.status = "\(home.name) ball"; court.scaleMode = .resizeFill; court.onHUD = { [weak self] value in self?.receive(value) } }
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
        if hapticControls, !value.paused, !value.finished {
            let wasInWindow = hud.meter.map { ShotTiming.isPerfect($0) } ?? false
            let inWindow = value.meter.map { ShotTiming.isPerfect($0) } ?? false
            if inWindow && !wasInWindow { UISelectionFeedbackGenerator().selectionChanged() }
            if value.steals > hud.steals { UINotificationFeedbackGenerator().notificationOccurred(.success) }
            else if value.stealReady && !hud.stealReady && !value.offense { UIImpactFeedbackGenerator(style:.light).impactOccurred() }
            if value.home > hud.home { UIImpactFeedbackGenerator(style:value.home-hud.home >= 3 ? .medium : .light).impactOccurred() }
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
    var guarding = false
    var shotPoints: Int? = nil
    var awayTimeouts = 4
    var opponentTimeoutSeconds: Int? = nil
    var canIntentionalFoul = false
    var opponentTimeout: Bool { opponentTimeoutSeconds != nil }
    var pauseActionTitle: String {
        guard paused else { return "Pause" }
        if broadcastBreak == "STARTING LINEUPS" { return "Tip off" }
        if broadcastBreak == "HALFTIME" { return "Start second half" }
        return timeoutActive && !opponentTimeout ? "End timeout" : "Resume"
    }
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
    @GestureState private var switchHeld = false
    @GestureState private var moveHeld = false
    @GestureState private var passHeld = false
    @GestureState private var shotHeld = false
    @State private var shooting = false
    @State private var shotCancel = false
    @State private var passAim = CGSize.zero
    @State private var moveAim = CGSize.zero
    @State private var controlEpoch: UInt = 0
    @State private var sprinting = false
    @State private var showingBoxScore = false
    @State private var showingPlaybook = false
    var body: some View {
        GeometryReader { proxy in
            let compact = proxy.size.height < 650
            ZStack {
                SpriteView(scene:model.court,options:[.ignoresSiblingOrder])
                    .ignoresSafeArea()
                VStack(spacing:4) {
                    compactPhoneScoreboard
                    achievementOverlay
                    Spacer(minLength:0)
                    if !model.hud.paused && !model.hud.finished && !model.hud.opponentTimeout {
                        portraitControls(availableWidth:proxy.size.width).id(controlEpoch)
                    }
                }.padding(.top,2)
                if !model.hud.paused, let seconds = model.hud.opponentTimeoutSeconds {
                    VStack(spacing:4) {
                        Label("OPPONENT TIMEOUT",systemImage:"clock.badge.checkmark")
                            .font(.headline.weight(.heavy))
                        Text(seconds == 1 ? "Play resumes in 1 second" : "Play resumes in \(seconds) seconds")
                            .font(.caption.monospacedDigit())
                    }
                    .foregroundStyle(.white)
                    .padding(14).background(.black.opacity(0.76),in:RoundedRectangle(cornerRadius:16))
                    .accessibilityElement(children:.combine)
                    .allowsHitTesting(false)
                }
                if model.hud.paused || model.hud.finished {
                    pauseOverlay(compact:compact)
                        .frame(maxHeight:proxy.size.height*0.82)
                        .padding(.horizontal,12)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        }.background(Color(red:0.045,green:0.065,blue:0.10)).foregroundStyle(.white).preferredColorScheme(.dark)
        .statusBarHidden(true)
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
        .onDisappear {
            resetControlFeedback()
            model.court.releaseControls()
            model.court.stopAudio()
        }
        .onChange(of:model.hud.paused) { _, paused in if paused { resetControlFeedback() } }
        .onChange(of:model.hud.opponentTimeout) { _, timedOut in if timedOut { resetControlFeedback() } }
        .onChange(of:model.hud.finished) { _, finished in
            guard finished else { return }
            resetControlFeedback()
            onFinish?(model.hud.home,model.hud.away)
            onBoxFinish?(model.hud.home,model.hud.away,RecordedGameBox(home:model.court.boxScore(for:.home),away:model.court.boxScore(for:.away)))
            onCareerFinish?(model.hud.home,model.hud.away,model.court.careerStats)
        }
        .onReceive(NotificationCenter.default.publisher(for:UIApplication.willResignActiveNotification)) { _ in
            resetControlFeedback()
            model.court.pauseIfActive()
        }
    }
    private func resetControlFeedback() {
        // An old drag's release must not execute after the controls return.
        controlEpoch &+= 1
        stick = .zero; passAim = .zero; moveAim = .zero
        shooting = false; shotCancel = false; sprinting = false
    }
    private var compactPhoneScoreboard: some View {
        HStack(spacing:5) {
            compactPhoneTeam(model.home,score:model.hud.home,possesses:model.hud.offense,fouls:model.hud.homeFouls,opponentFouls:model.hud.awayFouls)
            VStack(spacing:2) {
                Text("\(model.hud.period)  \(model.hud.clock)")
                    .font(.system(size:15,weight:.heavy,design:.monospaced))
                    .lineLimit(1).minimumScaleFactor(0.72)
                Text(model.hud.freeThrows > 0 ? "FT \(model.hud.freeThrows) LEFT" : "SHOT \(model.hud.shot)")
                    .font(.system(size:10,weight:.bold,design:.monospaced))
                    .foregroundStyle(model.hud.freeThrows == 0 && model.hud.shot <= 5 ? Color.red : Color.orange)
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            .frame(minWidth:70,maxWidth:95)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(ScoreboardSpeech.gameClock(period:model.hud.half,seconds:model.hud.seconds))
            .accessibilityValue(ScoreboardSpeech.possessionClock(seconds:model.hud.shot,freeThrows:model.hud.freeThrows))
            compactPhoneTeam(model.away,score:model.hud.away,possesses:!model.hud.offense,fouls:model.hud.awayFouls,opponentFouls:model.hud.homeFouls)
            if lockedPlayer == nil {
                Button { model.court.callTimeout() } label: {
                    VStack(spacing:1) {
                        Text("TO").font(.system(size:9,weight:.heavy))
                        Text("\(model.hud.homeTimeouts)").font(.system(size:15,weight:.bold,design:.monospaced))
                    }.frame(width:44,height:44)
                }.buttonStyle(.plain)
                    .disabled(!model.hud.canCallTimeout || model.hud.finished || model.hud.broadcastBreak != nil)
                    .accessibilityLabel("Call timeout, \(model.hud.homeTimeouts) remaining; opponent \(model.hud.awayTimeouts) remaining")
            }
            Button { model.court.togglePause() } label: {
                Image(systemName:model.hud.paused ? "play.fill" : "pause.fill")
                    .font(.system(size:16,weight:.bold)).frame(width:44,height:44)
            }.buttonStyle(.plain)
                .disabled(model.hud.finished)
                .accessibilityLabel(model.hud.pauseActionTitle)
        }
        .padding(.horizontal,8)
        .frame(height:44)
        .background(.black.opacity(model.strongerControlContrast ? 0.48 : 0.16),in:RoundedRectangle(cornerRadius:10))
        .shadow(color:.black.opacity(0.9),radius:1,x:0,y:1)
        .padding(.horizontal,8)
    }
    private func compactPhoneTeam(_ school:School,score:Int,possesses:Bool,fouls:Int,opponentFouls:Int) -> some View {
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
                if FoulBonus.forFouls(opponentFouls) != .none {
                    Text(FoulBonus.forFouls(opponentFouls) == .double ? "BONUS+" : "BONUS")
                        .font(.system(size:8,weight:.heavy)).foregroundStyle(.yellow)
                        .lineLimit(1).minimumScaleFactor(0.75)
                }
            }
        }.frame(maxWidth:.infinity,alignment:.leading)
            .accessibilityElement(children:.combine)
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
                        VStack(spacing:0) {
                            if !model.hud.finished {
                                Button { model.court.togglePause() } label: {
                                    Text(model.hud.pauseActionTitle)
                                        .multilineTextAlignment(.center)
                                        .padding(.horizontal,8)
                                        .frame(minWidth:44,minHeight:44)
                                }
                                .buttonStyle(.borderedProminent)
                                .padding(.top,compact ? 4 : 8)
                                .padding(.horizontal,8)
                            }
                            ScrollView {
                                VStack(spacing:12) {
                                    Text(model.hud.finished ? "FINAL" : model.hud.broadcastBreak ?? (model.hud.timeoutActive ? "TEAM TIMEOUT" : "PAUSED")).font(.headline.bold())
                                        .accessibilityAddTraits(.isHeader)
                                    if model.hud.broadcastBreak == "STARTING LINEUPS" {
                                        Text(stage.rawValue.uppercased()).font(.caption.bold()).foregroundStyle(.orange)
                                        if let challengeObjective { Text(challengeObjective).font(.subheadline.bold()).foregroundStyle(.pink) }
                                        matchdayPreview
                                        lineupPreview
                                        VStack(alignment:.leading,spacing:4) {
                                                Label("Drag to move • drag farther to sprint",systemImage:"move.3d")
                                                Label(model.quickTapShooting ? "Tap shoot • hold for timing • swipe down to cancel" : "Tap to fake • hold to shoot • swipe down to cancel",systemImage:"basketball")
                                                Label("Swipe pass or switch to aim",systemImage:"hand.draw")
                                                Label("Tap guard on or off • steal when green",systemImage:"shield")
                                        }.font(.caption2).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)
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
                                    if model.hud.timeoutActive && !model.hud.opponentTimeout { Text("Energy recovered • \(model.hud.homeTimeouts) timeouts left • Set rotations and tactics").font(.caption).foregroundStyle(.orange) }
                                    HStack {
                                        Button("Box score & rotations") { showingBoxScore = true }.buttonStyle(.bordered)
                                        if lockedPlayer == nil && !model.hud.finished {
                                            Button("Playbook") { showingPlaybook = true }.buttonStyle(.bordered)
                                        }
                                    }
                                    if lockedPlayer == nil && !model.hud.finished {
                                        VStack(alignment:.leading,spacing:2) {
                                            Text("Offense: \(model.court.homeOffense.rawValue)")
                                            Text("Defense: \(model.court.homeDefense.rawValue)")
                                        }
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .accessibilityElement(children:.combine)
                                    }
                                    if onFinish == nil && onBoxFinish == nil && onCareerFinish == nil { Button("Rematch") { resetControlFeedback(); model.reset() }.buttonStyle(.bordered) }
                                    Button(onFinish == nil && onBoxFinish == nil && onCareerFinish == nil ? "Return to teams" : (model.hud.finished ? "Return to hub" : "Abandon match"), action:onExit).buttonStyle(.bordered)
                                }.padding(compact ? 8 : 16).frame(maxWidth:480)
                            }
                        }.frame(maxWidth:500).background(.black.opacity(0.92),in:RoundedRectangle(cornerRadius:12)).padding(4)
                    }
    }
    private func portraitControls(availableWidth:CGFloat) -> some View {
        let diameter = CGFloat(PhoneControlLayout.joystickDiameter(availableWidth:Double(availableWidth)))
        return VStack(spacing:6) {
                        floatingMatchStatus
                            .frame(maxWidth:.infinity,alignment:.leading)
                            .allowsHitTesting(false)
                        HStack(spacing:8) {
                            if !model.leftHanded { Spacer(minLength:0) }
                            HStack(spacing:8) {
                                if model.leftHanded { joystick(size:diameter) }
                                phoneActions
                                if !model.leftHanded { joystick(size:diameter) }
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
                HStack(spacing:4) {
                    Capsule().fill(.black.opacity(0.35))
                        .overlay(alignment:.leading) {
                            GeometryReader { geometry in
                                Capsule().fill(model.hud.stamina < 25 ? Color.orange : Color.green)
                                    .frame(width:geometry.size.width*CGFloat(min(100,max(0,model.hud.stamina)))/100)
                            }
                        }.frame(width:30,height:5)
                    Text("\(model.hud.stamina)%").font(.system(size:10,weight:.bold,design:.monospaced))
                }.accessibilityLabel("Energy \(model.hud.stamina) percent")
                if !model.hud.shotOpenness.isEmpty {
                    Text(model.hud.shotOpenness).font(.system(size:9,weight:.heavy))
                        .foregroundStyle(model.hud.shotOpenness == "OPEN" ? Color.green : model.hud.shotOpenness == "CONTESTED" ? Color.red : Color.yellow)
                        .lineLimit(1).minimumScaleFactor(0.75)
                }
                if model.hud.heat > 0 {
                    Label("\(model.hud.heat)",systemImage:"flame.fill").font(.system(size:10,weight:.heavy)).foregroundStyle(.orange)
                        .accessibilityLabel("Hot streak \(model.hud.heat)")
                }
            }
            if let meter = model.hud.meter {
                GeometryReader { g in
                    ZStack(alignment:.leading) {
                        Capsule().fill(.black.opacity(0.25))
                        Capsule().fill(ShotTiming.isPerfect(meter) ? Color.green : Color.orange)
                            .frame(width:g.size.width*CGFloat(meter))
                        Rectangle().fill(.green).frame(width:4).offset(x:g.size.width*CGFloat(ShotTiming.target)-2)
                    }
                }.frame(height:7).frame(height:12).accessibilityLabel("Shot timing meter")
            } else {
                Text(model.hud.feedback.isEmpty ? " " : model.hud.feedback)
                    .font(.caption2.bold()).foregroundStyle(.white).lineLimit(1)
                    .frame(height:12,alignment:.leading)
                    .accessibilityHidden(model.hud.feedback.isEmpty)
            }
        }.foregroundStyle(.white)
            .shadow(color:.black.opacity(0.95),radius:2,x:0,y:1)
    }
    private func controlSurface(_ tint:Color,enabled:Bool,pressed:Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius:15,style:.continuous)
        let opacity = enabled ? (pressed ? 0.62 : model.strongerControlContrast ? 0.46 : 0.25) : 0.06
        return shape
            .fill(.black.opacity(enabled ? 0.26 : 0.12))
            .overlay(shape.fill(LinearGradient(colors:[tint.opacity(opacity),tint.opacity(opacity*0.45)],startPoint:.topLeading,endPoint:.bottomTrailing)))
            .overlay(shape.strokeBorder(LinearGradient(colors:[tint.opacity(enabled ? 0.95 : 0.22),tint.opacity(enabled ? 0.45 : 0.10)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:model.strongerControlContrast ? 2.5 : 1.5))
            .shadow(color:tint.opacity(pressed && enabled ? 0.45 : 0),radius:5)
    }
    private func controlLabel(_ title:String,icon:String,small:Bool = false) -> some View {
        VStack(spacing:2) {
            Image(systemName:icon).font(.system(size:small ? 14 : 17,weight:.semibold))
                .accessibilityHidden(true)
            Text(title).font(.system(size:small ? 9 : 10,weight:.heavy,design:.rounded))
                .lineLimit(1).minimumScaleFactor(0.75)
        }
    }
    // Primary action always sits beside the thumb pad, mirrored for left-hand mode.
    private func actionRow<A:View,B:View,C:View>(@ViewBuilder primary:()->A,@ViewBuilder secondary:()->B,@ViewBuilder extra:()->C) -> some View {
        HStack(spacing:5) {
            if model.leftHanded { primary(); secondary(); extra() }
            else { extra(); secondary(); primary() }
        }
    }
    private var phoneActions: some View {
        VStack(spacing:5) {
            actionRow {
                if model.hud.offense { shootControl }
                else {
                    action(model.hud.stealReady ? "STEAL!" : "STEAL",icon:"hand.raised.fill",color:model.hud.stealReady ? .green : .orange,enabled:model.hud.canDefend && model.hud.stealReady) { model.court.defend() }
                }
            } secondary: {
                if model.hud.offense { phonePassControl }
                else { phoneSwitchControl }
            } extra: {
                if model.hud.offense {
                    phoneAux(model.hud.canAlleyOop ? "LOB!" : "LOB",icon:"arrow.up.right",enabled:lockedPlayer == nil && model.hud.canAlleyOop,tint:model.hud.canAlleyOop ? .green : .purple) { model.court.alleyOop() }
                } else { Color.clear.frame(width:44,height:48).allowsHitTesting(false) }
            }
            actionRow {
                if model.hud.offense { phoneMoveControl }
                else { guardControl }
            } secondary: {
                if model.hud.offense {
                    action(model.hud.canRollPass ? "ROLL!" : model.hud.screenPhase == .planted ? "SET" : model.hud.screenPhase == .approaching ? "WAIT" : "SCREEN",icon:"person.2.fill",color:model.hud.canRollPass ? .green : .purple,enabled:lockedPlayer == nil && (model.hud.canCallScreen || model.hud.canRollPass)) {
                        if model.hud.canRollPass { model.court.passToRoller() } else { model.court.callScreen() }
                    }
                } else if model.hud.canIntentionalFoul {
                    action("FOUL",icon:"hand.raised.slash",color:.red,enabled:true) { model.court.intentionalFoul() }
                } else { Color.clear.frame(width:64,height:48).allowsHitTesting(false) }
            } extra: {
                if model.hud.offense { phoneAux("FAKE",icon:"arrow.uturn.up",enabled:model.hud.canPumpFake) { model.court.pumpFake() } }
                else { Color.clear.frame(width:44,height:48).allowsHitTesting(false) }
            }
        }
    }
    private var phoneSwitchControl: some View {
        let epoch = controlEpoch
        let enabled = model.hud.canSwitchPlayer && !model.hud.paused && !model.hud.finished
        return controlLabel("SWITCH",icon:"arrow.triangle.2.circlepath")
            .frame(width:64,height:48)
            .background(controlSurface(.blue,enabled:enabled,pressed:switchHeld))
            .foregroundStyle(enabled ? Color.white : Color.gray)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).updating($switchHeld) { _, active, _ in active = true }.onEnded { value in
                guard epoch == controlEpoch, enabled else { return }
                let dx = Double(value.translation.width), dy = Double(-value.translation.height)
                model.court.switchPlayer(aim:hypot(dx,dy) > 12 ? Vec(dx,dy).unit : nil)
            })
            .accessibilityLabel("Tap to switch defender near ball, swipe toward a defender")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if enabled { model.court.switchPlayer() } }
    }
    private var guardControl: some View {
        let enabled = model.hud.canDefend && !model.hud.paused && !model.hud.finished
        return Button {
            model.court.toggleGuard()
        } label: {
            controlLabel(model.hud.guarding ? "GUARD ON" : "GUARD",icon:model.hud.guarding ? "shield.fill" : "shield")
                .frame(width:64,height:48)
                .background(controlSurface(model.hud.guarding ? .green : .cyan,enabled:enabled))
                .foregroundStyle(enabled ? Color.white : Color.gray)
        }.buttonStyle(CourtActionPressStyle())
            .disabled(!enabled)
            .accessibilityLabel("Assisted defense")
            .accessibilityValue(model.hud.guarding ? "On" : "Off")
            .accessibilityHint("Tap to toggle. Manual movement overrides assistance.")
    }
    private func phoneAux(_ title:String,icon:String,enabled:Bool,tint:Color = .purple,perform:@escaping () -> Void) -> some View {
        Button(action:perform) {
            controlLabel(title,icon:icon,small:true).frame(width:44,height:48)
                .background(controlSurface(tint,enabled:enabled))
        }.buttonStyle(CourtActionPressStyle()).disabled(!enabled || model.hud.paused || model.hud.finished)
        .foregroundStyle(enabled ? Color.white : Color.gray)
    }
    private var phoneMoveControl: some View {
        let epoch = controlEpoch
        let enabled = model.hud.canCrossover && !model.hud.paused && !model.hud.finished
        let predictedAim = PhoneControlLayout.swipeAim(Vec(Double(moveAim.width),Double(-moveAim.height)))
        let spin = enabled && model.court.willSpin(aim:predictedAim)
        return controlLabel(spin ? "SPIN" : "CROSS",icon:spin ? "arrow.clockwise" : "arrow.left.arrow.right")
            .frame(width:64,height:48)
            .background(controlSurface(Color.cyan,enabled:enabled,pressed:moveHeld)).shadow(color:.black.opacity(0.65),radius:1,x:0,y:1)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).updating($moveHeld) { _, active, _ in active = true }.onChanged { value in
                if epoch == controlEpoch && enabled { moveAim = value.translation }
            }.onEnded { value in
                guard epoch == controlEpoch else { return }
                moveAim = .zero
                guard enabled else { return }
                let dx = Double(value.translation.width), dy = Double(-value.translation.height)
                model.court.crossover(aim:PhoneControlLayout.swipeAim(Vec(dx,dy)))
            })
            .onChange(of:moveHeld) { _, held in if epoch == controlEpoch && !held { moveAim = .zero } }
            .onDisappear { if epoch == controlEpoch { moveAim = .zero } }
            .foregroundStyle(enabled ? Color.white : Color.gray)
            .accessibilityLabel(spin ? "Spin move" : "Crossover")
            .accessibilityHint("Swipe sideways to spin when stamina allows.")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if enabled { model.court.crossover() } }
    }
    private var phonePassControl: some View {
        let epoch = controlEpoch
        let enabled = model.hud.canPass && !model.hud.paused && !model.hud.finished
        return ZStack {
            controlLabel(model.hud.requestPass ? "CALL" : "PASS",icon:"arrow.up.right.circle.fill")
            if hypot(passAim.width,passAim.height) > 12 {
                Image(systemName:"arrow.up").rotationEffect(.radians(atan2(Double(passAim.width),Double(-passAim.height))))
                    .font(.system(size:16,weight:.bold)).offset(y:-17)
            }
        }.frame(width:64,height:48)
            .background(controlSurface(Color.blue,enabled:enabled,pressed:passHeld)).shadow(color:.black.opacity(0.65),radius:1,x:0,y:1)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).updating($passHeld) { _, active, _ in active = true }.onChanged { value in
                if epoch == controlEpoch && enabled {
                    passAim = value.translation
                    let dx = Double(value.translation.width), dy = Double(-value.translation.height)
                    model.court.previewPass(hypot(dx,dy) > 12 ? Vec(dx,dy).unit : nil)
                }
            }.onEnded { value in
                guard epoch == controlEpoch else { return }
                passAim = .zero
                model.court.clearPassPreview()
                guard enabled else { return }
                let dx = Double(value.translation.width), dy = Double(-value.translation.height)
                model.court.pass(aim:hypot(dx,dy) > 12 ? Vec(dx,dy).unit : nil)
            })
            .onChange(of:passHeld) { _, held in if epoch == controlEpoch && !held { passAim = .zero; model.court.clearPassPreview() } }
            .onDisappear { if epoch == controlEpoch { passAim = .zero; model.court.clearPassPreview() } }
            .foregroundStyle(enabled ? Color.white : Color.gray)
            .accessibilityLabel(model.hud.requestPass ? "Call for ball" : "Tap to pass, or swipe toward teammate")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if enabled { model.court.pass() } }
    }
    private var shootControl: some View {
        let epoch = controlEpoch
        return ZStack(alignment:.bottom) {
            controlLabel(shotCancel ? "CANCEL" : shooting ? ShotTiming.cue(model.hud.meter ?? 0) : model.hud.shotPoints == 1 ? "FT" : model.hud.closeRangeShot ? "FINISH" : "SHOOT",icon:shotCancel ? "xmark" : "basketball.fill")
                .padding(.bottom,shooting ? 5 : 0)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
            if shooting, let meter = model.hud.meter {
                GeometryReader { g in
                    ZStack(alignment:.leading) {
                        Capsule().fill(.black.opacity(0.55))
                        Capsule().fill(ShotTiming.isPerfect(meter) ? Color.green : Color.orange).frame(width:g.size.width*CGFloat(meter))
                        Rectangle().fill(.green).frame(width:3).offset(x:g.size.width*CGFloat(ShotTiming.target)-1.5)
                    }
                }.frame(height:5).padding(.horizontal,5).padding(.bottom,4)
            }
        }.frame(width:64,height:48)
            .background(controlSurface(shotCancel ? .red : shooting && ShotTiming.isPerfect(model.hud.meter ?? 0) ? .green : .orange,enabled:model.hud.canShoot,pressed:shotHeld)).shadow(color:.black.opacity(0.65),radius:1,x:0,y:1)
            .foregroundStyle(model.hud.canShoot ? Color.white : Color.gray)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).updating($shotHeld) { _, active, _ in active = true }.onChanged { value in
                guard epoch == controlEpoch, model.hud.canShoot, !model.hud.paused, !model.hud.finished, !model.hud.opponentTimeout else { return }
                if !shooting { shooting = true; shotCancel = false; model.court.beginShot() }
                shotCancel = value.translation.height > 32
            }.onEnded { _ in
                guard epoch == controlEpoch else { return }
                if shooting {
                    shooting = false
                    if shotCancel { model.court.cancelShotInput() }
                    else { model.court.releaseShot(quickTap:model.quickTapShooting) }
                }
                shotCancel = false
            })
            .onChange(of:shotHeld) { _, held in if epoch == controlEpoch && !held && shooting { shooting = false; shotCancel = false; model.court.cancelShotInput() } }
            .onDisappear { if epoch == controlEpoch && shooting { shooting = false; shotCancel = false; model.court.cancelShotInput() } }
            .accessibilityLabel(model.hud.shotPoints.map { "Shot, \($0) points" } ?? "Shoot")
            .accessibilityHint(model.quickTapShooting ? "Tap to shoot, hold for timing, swipe down to cancel" : "Tap to fake, hold and release to shoot")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.court.shoot() }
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
    private func action(_ name:String,icon:String,color:Color,enabled:Bool,perform:@escaping ()->Void)->some View {
        Button(action:perform) { controlLabel(name,icon:icon).frame(width:64,height:48).background(controlSurface(color,enabled:enabled)) }.buttonStyle(CourtActionPressStyle()).disabled(!enabled || model.hud.paused || model.hud.finished).foregroundStyle(enabled ? .white : .gray)
    }
    private func joystick(size:CGFloat)->some View {
        let epoch = controlEpoch
        return ZStack {
            Circle().fill(.black.opacity(model.strongerControlContrast ? 0.42 : 0.20))
                .overlay(Circle().strokeBorder(.white.opacity(0.48),lineWidth:1.5))
            Circle().strokeBorder((sprinting ? Color.green : Color.cyan).opacity(thumbDragging ? 0.95 : 0.45),lineWidth:2).padding(5)
            Image(systemName:"arrow.up.and.down.and.arrow.left.and.right").font(.system(size:19,weight:.medium)).foregroundStyle(.white.opacity(0.35))
            Circle().fill(LinearGradient(colors:[.white.opacity(thumbDragging ? 0.72 : 0.40),.white.opacity(0.18)],startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(Circle().strokeBorder((sprinting ? Color.green : Color.white).opacity(0.85),lineWidth:1.5))
                .frame(width:size*0.36,height:size*0.36).offset(stick)
        }.frame(width:size,height:size).contentShape(Circle())
        .gesture(DragGesture(minimumDistance:0,coordinateSpace:.local)
            .updating($thumbDragging) { _, active, _ in active = true }
            .onChanged { value in
                guard epoch == controlEpoch, !model.hud.paused, !model.hud.finished, !model.hud.opponentTimeout else { return }
                let radius = size*0.32
                let result = ThumbControl.movement(Vec(Double(value.translation.width),Double(-value.translation.height)),radius:Double(radius)*model.thumbSensitivity.travelMultiplier*0.90,wasSprinting:sprinting)
                model.court.setInput(result.input)
                model.court.setSprint(result.sprint)
                stick = CGSize(width:CGFloat(result.input.x)*radius,height:-CGFloat(result.input.y)*radius)
                sprinting = result.sprint
            }.onEnded { _ in
                guard epoch == controlEpoch else { return }
                stick = .zero; model.court.setInput(.zero); sprinting = false; model.court.setSprint(false)
            })
        .onChange(of:thumbDragging) { _, active in
            if epoch == controlEpoch && !active { stick = .zero; model.court.setInput(.zero); sprinting = false; model.court.setSprint(false) }
        }.accessibilityLabel("Movement joystick, drag from touch point, drag farther to sprint")
    }
}

private struct CourtActionPressStyle: ButtonStyle {
    func makeBody(configuration:Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? 0.12 : 0)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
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
