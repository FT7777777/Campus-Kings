import SpriteKit
import Foundation
import UIKit
import AVFoundation

final class CourtScene: SKScene {
    private var game: Game
    private let home: School, away: School
    private let halfLength: Double
    private let lockedPlayer: Int?
    private let difficulty: Difficulty, courtStyle: CourtStyle
    private let audio: MatchAudio
    private let reducedMotion: Bool
    private var lastPresentation = MatchPresentation()
    private var previousPositions: [Vec] = []
    private var motionPhase: CGFloat = 0
    private let ballShadow = SKShapeNode(ellipseOf:CGSize(width:16,height:9))
    var careerStats: PlayerBox { lockedPlayer.map { game.playerStats[$0] } ?? PlayerBox() }
    private let homeLineup: [String:String], awayLineup: [String:String]
    init(size: CGSize, home: School, away: School, homeLineup: [String:String], awayLineup: [String:String], halfLength: Double = 120, lockedPlayer: Int? = nil, difficulty: Difficulty = .standard, courtStyle: CourtStyle = .classic, settings: ExhibitionSettings = ExhibitionSettings()) {
        audio = MatchAudio(settings:settings); reducedMotion = (settings.reducedMotion ?? false) || UIAccessibility.isReduceMotionEnabled
        self.difficulty = difficulty; self.courtStyle = courtStyle
        self.lockedPlayer = lockedPlayer
        self.halfLength = halfLength; self.home = home; self.away = away; self.homeLineup = homeLineup; self.awayLineup = awayLineup
        game = Game(seed:UInt64.random(in:1...UInt64.max),halfLength:halfLength,home:home,away:away,homeLineup:homeLineup,awayLineup:awayLineup,lockedPlayer:lockedPlayer,difficulty:difficulty)
        super.init(size:size)
        lastPresentation = MatchPresentation(game)
    }
    required init?(coder: NSCoder) { fatalError("Use programmatic court initializer") }
    private func teamColor(_ hex: UInt32) -> SKColor { SKColor(red:CGFloat((hex >> 16) & 255)/255,green:CGFloat((hex >> 8) & 255)/255,blue:CGFloat(hex & 255)/255,alpha:1) }
    private var playerNodes: [SKShapeNode] = []
    private let ballNode = SKShapeNode(circleOfRadius: 7)
    private let selection = SKShapeNode(circleOfRadius: 23)
    private var lastTime: TimeInterval = 0
    private var lastHUD = HUD()
    private var pausedMatch = false
    var onHUD: ((HUD)->Void)?
    override func didMove(to view: SKView) {
        guard playerNodes.isEmpty else { if !pausedMatch && !game.finished { audio.startCrowd() }; return }
        backgroundColor = SKColor(red:0.07,green:0.09,blue:0.13,alpha:1)
        buildCourt()
        for p in game.players {
            let node = SKShapeNode(rectOf:CGSize(width:29,height:29),cornerRadius:9)
            let jersey = p.team == .home ? home.primary : away.secondary
            let trim = p.team == .home ? home.secondary : away.primary
            let r = Double((jersey >> 16) & 255), g = Double((jersey >> 8) & 255), b = Double(jersey & 255)
            let ink: SKColor = (0.299*r + 0.587*g + 0.114*b) > 150 ? .black : .white
            node.fillColor = teamColor(jersey); node.strokeColor = ink; node.lineWidth = 1.8; node.zPosition = 5
            let shadow = SKShapeNode(ellipseOf:CGSize(width:39,height:23)); shadow.fillColor = .black.withAlphaComponent(0.25); shadow.strokeColor = .clear; shadow.position = CGPoint(x:2,y:-7); shadow.zPosition = -1; node.addChild(shadow)
            for side in [-1,1] {
                let shoe = SKShapeNode(rectOf:CGSize(width:7,height:12),cornerRadius:3); shoe.fillColor = ink; shoe.strokeColor = .darkGray; shoe.lineWidth = 1; shoe.name = side == -1 ? "leftShoe" : "rightShoe"; shoe.position = CGPoint(x:CGFloat(side)*9,y:-16); shoe.zPosition = -0.5; node.addChild(shoe)
                let stripe = SKShapeNode(rectOf:CGSize(width:3,height:18),cornerRadius:1); stripe.fillColor = teamColor(trim); stripe.strokeColor = .clear; stripe.position.x = CGFloat(side)*11; node.addChild(stripe)
            }
            let number = SKLabelNode(fontNamed:"AvenirNext-Bold"); number.name = "jerseyNumber"; number.text = "\(p.number)"; number.fontSize = 14; number.verticalAlignmentMode = .center; number.fontColor = ink; number.zPosition = 1; node.addChild(number)
            addChild(node); playerNodes.append(node)
        }
        selection.strokeColor = .yellow; selection.lineWidth = 3; selection.fillColor = .clear; selection.zPosition = 4; addChild(selection)
        ballShadow.fillColor = .black.withAlphaComponent(0.35); ballShadow.strokeColor = .clear; ballShadow.zPosition = 3; addChild(ballShadow)
        let seams = CGMutablePath(); seams.move(to:CGPoint(x:-6,y:0)); seams.addLine(to:CGPoint(x:6,y:0)); seams.move(to:CGPoint(x:0,y:-6)); seams.addQuadCurve(to:CGPoint(x:0,y:6),control:CGPoint(x:5,y:0))
        let seamNode = SKShapeNode(path:seams); seamNode.strokeColor = .black; seamNode.lineWidth = 1; seamNode.zPosition = 1; ballNode.addChild(seamNode)
        ballNode.fillColor = .orange; ballNode.strokeColor = .black; ballNode.lineWidth = 1.5; ballNode.zPosition = 8; addChild(ballNode)
        previousPositions = game.players.map { $0.position }; render(); audio.startCrowd()
    }
    override func willMove(from view: SKView) { audio.stop() }
    private func buildCourt() {
        let floor = SKShapeNode(rect:CGRect(x:8,y:8,width:924,height:484),cornerRadius:4); floor.fillColor = SKColor(red:0.78,green:0.57,blue:0.35,alpha:1); floor.strokeColor = .clear
        switch courtStyle {
        case .classic, .team: break
        case .light: floor.fillColor = SKColor(red:0.89,green:0.75,blue:0.52,alpha:1)
        case .dark: floor.fillColor = SKColor(red:0.40,green:0.25,blue:0.15,alpha:1)
        }; addChild(floor)
        for i in 0..<24 {
            let plank = SKShapeNode(rect:CGRect(x:10+Double(i)*38.3,y:10,width:38.3,height:480)); plank.fillColor = i%2 == 0 ? .white.withAlphaComponent(0.055) : .black.withAlphaComponent(0.035); plank.strokeColor = .clear; plank.zPosition = 0.1; addChild(plank)
        }
        // Staggered plank joints and subtle grain; generated once, not every frame.
        for i in 0..<24 {
            for j in 0..<5 {
                let y = 18 + Double(j)*100 + Double(i%3)*13
                guard y < 480 else { continue }
                let joint = SKShapeNode(rect:CGRect(x:10+Double(i)*38.3,y:y,width:38.3,height:0.7)); joint.fillColor = .black.withAlphaComponent(0.12); joint.strokeColor = .clear; joint.zPosition = 0.15; addChild(joint)
            }
        }
        func line(_ path:CGPath,width:CGFloat=2.4,color:SKColor = .white) { let s = SKShapeNode(path:path); s.strokeColor = color; s.lineWidth = width; s.zPosition = 1; addChild(s) }
        func rect(_ r:CGRect) { line(CGPath(rect:r,transform:nil)) }
        rect(CGRect(x:20,y:20,width:900,height:460))
        let mid = CGMutablePath(); mid.move(to:CGPoint(x:470,y:20)); mid.addLine(to:CGPoint(x:470,y:480)); line(mid)
        line(CGPath(ellipseIn:CGRect(x:410,y:190,width:120,height:120),transform:nil))
        for right in [false,true] {
            let endline = SKLabelNode(fontNamed:"AvenirNext-Heavy"); endline.text = right ? home.mascot.uppercased() : home.name.uppercased(); endline.fontSize = 10; endline.fontColor = .white.withAlphaComponent(0.9); endline.position = CGPoint(x:right ? 930 : 10,y:250); endline.verticalAlignmentMode = .center; endline.zRotation = right ? -.pi/2 : .pi/2; endline.zPosition = 2; addChild(endline)
            let x:CGFloat = right ? 888 : 52, base:CGFloat = right ? 920 : 20
            let paintX:CGFloat = right ? 735 : 20
            let paint = SKShapeNode(rect:CGRect(x:paintX,y:180,width:185,height:140)); paint.fillColor = courtStyle == .team ? teamColor(home.primary).withAlphaComponent(0.80) : .black.withAlphaComponent(0.12); paint.strokeColor = .clear; paint.zPosition = 0.5; addChild(paint)
            rect(CGRect(x:paintX,y:180,width:185,height:140))
            let free:CGFloat = right ? 735 : 205
            line(CGPath(ellipseIn:CGRect(x:free-60,y:190,width:120,height:120),transform:nil))
            let arc = CGMutablePath(), radius:CGFloat = 213, dy:CGFloat = 205
            let angle = asin(dy/radius), dx = sqrt(radius*radius-dy*dy)
            let sign:CGFloat = right ? -1 : 1
            arc.move(to:CGPoint(x:base,y:250-dy)); arc.addLine(to:CGPoint(x:x+sign*dx,y:250-dy))
            for k in 0...80 { let a = -angle+2*angle*CGFloat(k)/80; arc.addLine(to:CGPoint(x:x+sign*radius*cos(a),y:250+radius*sin(a))) }
            arc.addLine(to:CGPoint(x:base,y:250+dy)); line(arc)
            let board = CGMutablePath(); let bx:CGFloat = right ? 906 : 34; board.move(to:CGPoint(x:bx,y:220)); board.addLine(to:CGPoint(x:bx,y:280)); line(board,width:5,color:.darkGray)
            line(CGPath(ellipseIn:CGRect(x:x-9,y:241,width:18,height:18),transform:nil),width:3,color:.orange)
        }
        let logo = SKLabelNode(fontNamed:"AvenirNext-Heavy"); logo.text = home.abbreviation; logo.fontSize = 54; logo.fontColor = .white.withAlphaComponent(0.55); logo.position = CGPoint(x:470,y:250); logo.verticalAlignmentMode = .center; logo.zPosition = 0.8; addChild(logo)
    }
    override func update(_ currentTime:TimeInterval) {
        defer { lastTime = currentTime }
        guard lastTime > 0, !pausedMatch, !game.finished else { return }
        var remaining = min(0.15,currentTime-lastTime)
        while remaining > 0 { let dt = min(remaining,0.025); game.step(dt); remaining -= dt }
        motionPhase += CGFloat(min(0.15,max(0,currentTime-lastTime)))*16
        render()
    }
    private func render() {
        for p in game.players where p.id < playerNodes.count {
            let node = playerNodes[p.id]; node.position = CGPoint(x:p.position.x,y:p.position.y)
            (node.childNode(withName:"jerseyNumber") as? SKLabelNode)?.text = "\(p.number)"
            let moving = previousPositions.indices.contains(p.id) && p.position.distance(previousPositions[p.id]) > 0.4
            let stride = moving && !reducedMotion ? sin(motionPhase+CGFloat(p.id))*3 : 0
            node.childNode(withName:"leftShoe")?.position.y = -16+stride
            node.childNode(withName:"rightShoe")?.position.y = -16-stride
            if previousPositions.indices.contains(p.id) { previousPositions[p.id] = p.position }
        }
        let p = game.players[game.selected]; selection.position = CGPoint(x:p.position.x,y:p.position.y)
        ballShadow.position = CGPoint(x:game.ball.x,y:game.ball.y)
        let height = reducedMotion ? 0 : game.ballHeight
        let bounce = game.possession != nil && !reducedMotion && !pausedMatch ? abs(sin(motionPhase*0.7))*5 : 0
        ballNode.position = CGPoint(x:game.ball.x,y:game.ball.y+height+bounce)
        ballNode.setScale(1+CGFloat(height)*0.004)
        let presentation = MatchPresentation(game)
        for cue in presentation.cues(since:lastPresentation) { audio.play(cue) }
        lastPresentation = presentation
        if game.finished { audio.stopCrowd() }
        let offense = game.possession.map { game.players[$0].team == .home } ?? lastHUD.offense
        let hud = HUD(home:game.homeScore,away:game.awayScore,half:game.half,seconds:Int(ceil(game.gameClock)),shot:Int(ceil(game.shotClock)),makes:game.makes,attempts:game.attempts,turnovers:game.turnovers,status:game.status + (p.name.isEmpty ? "" : " • " + p.name),offense:offense,finished:game.finished,paused:pausedMatch, stamina:Int(p.stamina*100),homeFouls:game.homeFouls,awayFouls:game.awayFouls,freeThrows:game.freeThrowsRemaining,ftMade:game.freeThrowsMade,ftAttempts:game.freeThrowsAttempted,steals:game.steals,meter:game.shotMeter,feedback:game.lastShotFeedback,canShoot:game.canShoot,canPass:game.canPass,canDefend:game.freeThrowsRemaining == 0 && game.possession.map {game.players[$0].team == .away} == true, careerStats:careerStats, requestPass:game.isPlayerLocked && game.possession != game.selected, canCallScreen:game.canCallScreen, canRollPass:game.canRollPass, screenPhase:game.screenPhase, homeTimeouts:game.homeTimeoutsRemaining, timeoutActive:game.timeoutActive, canCallTimeout:game.canCallTimeout)
        if hud != lastHUD { lastHUD = hud; onHUD?(hud) }
    }
    func setInput(_ value:Vec) { if !pausedMatch && !game.finished {game.input = value} }
    func pass() { if !pausedMatch {game.pass(); render()} }
    func callScreen() { if !pausedMatch { _ = game.callScreen(); render() } }
    func passToRoller() { if !pausedMatch { _ = game.passToRoller(); render() } }
    func beginShot() { if !pausedMatch { game.beginShot(); render() } }
    func releaseShot() { if !pausedMatch { game.releaseShot(); render() } }
    func setSprint(_ value:Bool) { game.sprinting = value && !pausedMatch && !game.finished }
    func shoot() { if !pausedMatch {game.shoot(); render()} }
    func defend() { if !pausedMatch {game.defend(); render()} }
    func switchPlayer() { if !pausedMatch {game.switchPlayer(); render()} }
    func callTimeout() {
        guard game.callTimeout() else { return }
        pausedMatch = true
        audio.stop()
        lastTime = 0
        render()
    }
    func togglePause() { guard !game.finished else {return}; if pausedMatch && game.timeoutActive { _ = game.endTimeout() }; pausedMatch.toggle(); if pausedMatch { audio.stop() } else { audio.startCrowd() }; game.input = .zero; game.sprinting = false; game.cancelShot(); lastTime = 0; render() }
    func boxScore(for team:Team) -> [Game.BoxScoreRow] { game.boxScore(for:team) }
    var pendingSubstitutions: [Int:String] { game.pendingSubstitutions }
    var automaticHomeRotations: Bool { game.automaticHomeRotations }
    var homeOffense: OffensivePlaybook { game.homeOffense }
    var homeDefense: DefensivePlaybook { game.homeDefense }
    func setPlaybook(offense:OffensivePlaybook,defense:DefensivePlaybook) -> Bool {
        guard pausedMatch else { return false }
        return game.setPlaybook(offense:offense,defense:defense)
    }
    func setAutomaticHomeRotations(_ enabled:Bool) {
        guard pausedMatch, !game.finished, !game.isPlayerLocked else { return }
        game.automaticHomeRotations = enabled
    }
    func requestSubstitution(slot:Int,rosterID:String) -> Bool {
        guard pausedMatch else { return false }
        let accepted = game.requestSubstitution(slot:slot,rosterID:rosterID)
        if accepted { render() }
        return accepted
    }
    func cancelSubstitution(slot:Int) { game.cancelSubstitution(slot:slot) }
    func stopAudio() { audio.stop() }
    func pauseIfActive() { if !pausedMatch && !game.finished {togglePause()} }
    func resetMatch() { game = Game(seed:UInt64.random(in:1...UInt64.max),halfLength:halfLength,home:home,away:away,homeLineup:homeLineup,awayLineup:awayLineup,lockedPlayer:lockedPlayer,difficulty:difficulty); pausedMatch = false; lastTime = 0; lastPresentation = MatchPresentation(game); previousPositions = game.players.map { $0.position }; audio.startCrowd(); render() }
}

/// All sounds are bundled, original procedural samples. Ambient session respects silent mode.
private final class MatchAudio {
    private let effects: Bool, ambience: Bool, haptics: Bool
    private var players: [MatchCue: AVAudioPlayer] = [:]
    private var crowd: AVAudioPlayer?
    init(settings: ExhibitionSettings) {
        effects = settings.soundEffects ?? true; ambience = settings.crowdAudio ?? true; haptics = settings.haptics ?? true
        if effects { for cue in [MatchCue.score,.whistle,.horn,.turnover] { players[cue] = Self.load(cue.rawValue) } }
        if ambience { crowd = Self.load("crowd"); crowd?.numberOfLoops = -1; crowd?.volume = 0.20 }
    }
    private static func load(_ name: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource:name,withExtension:"wav"), let player = try? AVAudioPlayer(contentsOf:url) else { return nil }
        player.prepareToPlay(); return player
    }
    func startCrowd() {
        if effects || ambience { try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default) }
        if ambience { crowd?.play() }
    }
    func stopCrowd() { crowd?.stop(); crowd?.currentTime = 0 }
    func stop() { stopCrowd(); for player in players.values { player.stop(); player.currentTime = 0 } }
    func play(_ cue: MatchCue) {
        if effects, let player = players[cue] { player.currentTime = 0; player.play() }
        if haptics { switch cue {
            case .score: UINotificationFeedbackGenerator().notificationOccurred(.success)
            case .whistle, .turnover: UIImpactFeedbackGenerator(style:.light).impactOccurred()
            case .horn: UIImpactFeedbackGenerator(style:.medium).impactOccurred()
        } }
    }
}
