import SpriteKit
import Foundation
import UIKit
import AVFoundation

final class CourtScene: SKScene {
    private var game: Game
    private let portraitCourt = true
    private let home: School, away: School
    private let visitorVenue: Bool
    private var venue: School { visitorVenue ? away : home }
    private var venueTeam: Team { visitorVenue ? .away : .home }
    private var venuePrimary: UInt32 { stage.isNeutralVenue ? stage.venuePrimary : venue.primary }
    private var venueSecondary: UInt32 { stage.isNeutralVenue ? stage.venueSecondary : venue.secondary }
    var venueTitle: String { stage.isNeutralVenue ? stage.venueTitle : venue.identity.arena }
    private var arenaIdleMessage: String { stage.isNeutralVenue ? stage.rawValue.uppercased() : venue.abbreviation + " ARENA" }
    private var crowdTeams: [Team] = []
    private let halfLength: Double
    private let lockedPlayer: Int?
    private let difficulty: Difficulty, courtStyle: CourtStyle
    private let ballReward: CosmeticReward?, courtReward: CosmeticReward?, uniformReward: CosmeticReward?
    private let audio: MatchAudio
    private let reducedMotion: Bool
    private let stage: MatchStage
    private let scenario: ArcadeScenario?
    private var mascotNodes: [Team: SKNode] = [:]
    private let confettiLayer = SKNode()
    private var celebratedFinal = false
    private var lastPresentation = MatchPresentation()
    private var previousPositions: [Vec] = []
    private var motionPhase: CGFloat = 0
    private var gaitPhases: [CGFloat] = []
    private var leftLegs: [SKShapeNode] = [], rightLegs: [SKShapeNode] = []
    private var crowdSections: [SKSpriteNode] = []
    private let scoringEffects = SKNode()
    private var arenaRails: [SKShapeNode] = []
    private var benchLabels: [Team:[SKLabelNode]] = [:]
    private var displayedSubstitutionCount = -1
    private var displayedSelection = -1
    private var jerseyLabels: [SKLabelNode] = []
    private var leftShoes: [SKShapeNode] = [], rightShoes: [SKShapeNode] = []
    private var leftArms: [SKShapeNode] = [], rightArms: [SKShapeNode] = []
    private let arenaMessage = SKLabelNode(fontNamed:"AvenirNext-Heavy")
    private var officials:[SKNode] = []
    private var officialArms:[SKShapeNode] = []
    private var officialSignalTime:TimeInterval = 0
    private var officialSignalIndex = 0
    private var officialDirection:Team = .home
    private var previousHomeScore = 0, previousAwayScore = 0
    private var arcadeScoring = ArcadeScoring()
    private var previousDunks = 0, previousAlleyOops = 0
    private var previousBuzzers = 0
    private let arcadeBanner = SKLabelNode(fontNamed:"AvenirNext-Heavy")
    private let arcadePlate = SKShapeNode(rectOf:CGSize(width:344,height:45),cornerRadius:12)
    private let ballShadow = SKShapeNode(ellipseOf:CGSize(width:16,height:9))
    private let possessionHalo = SKShapeNode(circleOfRadius:25)
    private let selectedNameShadow = SKLabelNode(fontNamed:"AvenirNext-Bold")
    private let selectionPointer = SKShapeNode()
    private let passTargetRing = SKShapeNode(circleOfRadius:27)
    private let passTargetLine = SKShapeNode()
    private var previewingPass = false
    private var previewPassAim: Vec?
    var careerStats: PlayerBox { lockedPlayer.map { game.playerStats[$0] } ?? PlayerBox() }
    private let homeLineup: [String:String], awayLineup: [String:String]
    init(size: CGSize, home: School, away: School, homeLineup: [String:String], awayLineup: [String:String], halfLength: Double = 120, lockedPlayer: Int? = nil, difficulty: Difficulty = .standard, courtStyle: CourtStyle = .classic, settings: ExhibitionSettings = ExhibitionSettings(), stage: MatchStage = .exhibition, visitorVenue: Bool = false, scenario: ArcadeScenario? = nil) {
        self.stage = stage; self.scenario = scenario; self.visitorVenue = visitorVenue
        audio = MatchAudio(settings:settings); reducedMotion = (settings.reducedMotion ?? false) || UIAccessibility.isReduceMotionEnabled
        self.difficulty = difficulty; self.courtStyle = courtStyle
        let unlocked = CosmeticCollection.read()
        var validated = settings
        validated.validateCosmetics(gameplay:unlocked.gameplay,campaign:unlocked.campaign,medals:unlocked.medals)
        ballReward = validated.ballReward; courtReward = validated.courtReward; uniformReward = validated.uniformReward
        self.lockedPlayer = lockedPlayer
        self.halfLength = halfLength; self.home = home; self.away = away; self.homeLineup = homeLineup; self.awayLineup = awayLineup
        game = Game(seed:UInt64.random(in:1...UInt64.max),halfLength:halfLength,home:home,away:away,homeLineup:homeLineup,awayLineup:awayLineup,lockedPlayer:lockedPlayer,difficulty:difficulty,scenario:scenario)
        super.init(size:size)
        previousHomeScore = game.homeScore; previousAwayScore = game.awayScore
        arcadeScoring = ArcadeScoring(home:game.homeScore,away:game.awayScore)
        lastPresentation = MatchPresentation(game)
    }
    required init?(coder: NSCoder) { fatalError("Use programmatic court initializer") }
    private func teamColor(_ hex: UInt32) -> SKColor { SKColor(red:CGFloat((hex >> 16) & 255)/255,green:CGFloat((hex >> 8) & 255)/255,blue:CGFloat(hex & 255)/255,alpha:1) }
    private var playerNodes: [SKShapeNode] = []
    private func shade(_ color: SKColor, toward target: SKColor, amount: CGFloat) -> SKColor {
        var r:CGFloat = 0, g:CGFloat = 0, b:CGFloat = 0, a:CGFloat = 0
        var tr:CGFloat = 0, tg:CGFloat = 0, tb:CGFloat = 0, ta:CGFloat = 0
        guard color.getRed(&r,green:&g,blue:&b,alpha:&a), target.getRed(&tr,green:&tg,blue:&tb,alpha:&ta) else { return color }
        return SKColor(red:r+(tr-r)*amount,green:g+(tg-g)*amount,blue:b+(tb-b)*amount,alpha:1)
    }
    private func athleteDetail(_ parent: SKNode, rect: CGRect, color: SKColor, radius: CGFloat = 1, z: CGFloat = 1) {
        let detail = SKShapeNode(rect:rect,cornerRadius:radius)
        detail.fillColor = color; detail.strokeColor = .clear; detail.zPosition = z
        parent.addChild(detail)
    }
    private func athleteJersey(_ jersey: SKColor, trim: SKColor) -> SKTexture {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let image = UIGraphicsImageRenderer(size:CGSize(width:34,height:31),format:format).image { ctx in
            let cg = ctx.cgContext
            let body = UIBezierPath()
            body.move(to:CGPoint(x:7,y:2)); body.addQuadCurve(to:CGPoint(x:27,y:2),controlPoint:CGPoint(x:17,y:-1))
            body.addLine(to:CGPoint(x:32,y:10)); body.addLine(to:CGPoint(x:28,y:29))
            body.addQuadCurve(to:CGPoint(x:6,y:29),controlPoint:CGPoint(x:17,y:32))
            body.addLine(to:CGPoint(x:2,y:10)); body.close()
            cg.saveGState(); cg.addPath(body.cgPath); cg.clip()
            let colors = [shade(jersey,toward:.white,amount:0.38).cgColor,jersey.cgColor,shade(jersey,toward:.black,amount:0.42).cgColor]
            if let gradient = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:colors as CFArray,locations:[0,0.45,1]) {
                cg.drawLinearGradient(gradient,start:CGPoint(x:5,y:1),end:CGPoint(x:31,y:30),options:[])
            }
            cg.setFillColor(trim.cgColor)
            cg.fill(CGRect(x:3,y:8,width:4,height:23)); cg.fill(CGRect(x:27,y:8,width:4,height:23))
            cg.setStrokeColor(UIColor.white.withAlphaComponent(0.22).cgColor); cg.setLineWidth(0.7)
            cg.move(to:CGPoint(x:9,y:15)); cg.addLine(to:CGPoint(x:10,y:27)); cg.move(to:CGPoint(x:24,y:15)); cg.addLine(to:CGPoint(x:23,y:27)); cg.strokePath()
            cg.restoreGState()
            shade(jersey,toward:.black,amount:0.72).setStroke(); body.lineWidth = 1.1; body.stroke()
            let collar = UIBezierPath(); collar.move(to:CGPoint(x:12,y:2)); collar.addQuadCurve(to:CGPoint(x:22,y:2),controlPoint:CGPoint(x:17,y:12))
            trim.setStroke(); collar.lineWidth = 2; collar.stroke()
        }
        return SKTexture(image:image)
    }
    private let ballNode = SKShapeNode(circleOfRadius: 7)
    private let selection = SKShapeNode(circleOfRadius: 23)
    private var lastTime: TimeInterval = 0
    private var lastHUD = HUD()
    private var pausedMatch = true
    private var broadcastBreak: String? = "STARTING LINEUPS"
    private let selectedName = SKLabelNode(fontNamed:"AvenirNext-Bold")
    var onHUD: ((HUD)->Void)?
    override func didMove(to view: SKView) {
        guard playerNodes.isEmpty else { if !pausedMatch && !game.finished { audio.startCrowd() }; return }
        backgroundColor = SKColor(red:0.07,green:0.09,blue:0.13,alpha:1)
        buildArena()
        buildCourt()
        buildOfficials()
        confettiLayer.zPosition = 15; addChild(confettiLayer)
        arcadePlate.position = CGPoint(x:470,y:415)
        arcadePlate.fillColor = .black.withAlphaComponent(0.85)
        arcadePlate.strokeColor = .yellow; arcadePlate.lineWidth = 2
        arcadePlate.zPosition = 16; arcadePlate.alpha = 0
        arcadeBanner.fontSize = 23; arcadeBanner.verticalAlignmentMode = .center
        arcadeBanner.fontColor = .yellow; arcadePlate.addChild(arcadeBanner)
        addChild(arcadePlate)
        for p in game.players {
            let node = SKShapeNode()
            let homeJersey = uniformReward?.color ?? home.primary
            // Light visiting jerseys keep the two teams legible at phone scale.
            let homeLightness = Double((homeJersey >> 16) & 255)*0.299 + Double((homeJersey >> 8) & 255)*0.587 + Double(homeJersey & 255)*0.114
            let visitorJersey: UInt32 = homeLightness > 155 ? 0x253247 : 0xF3F4ED
            let jersey = p.team == .home ? homeJersey : visitorJersey
            let trim = p.team == .home ? (uniformReward == nil ? home.secondary : home.primary) : away.primary
            let r = Double((jersey >> 16) & 255), g = Double((jersey >> 8) & 255), b = Double(jersey & 255)
            let ink: SKColor = (0.299*r + 0.587*g + 0.114*b) > 150 ? .black : .white
            node.fillColor = .clear; node.strokeColor = .clear; node.zPosition = 5
            let torso = SKSpriteNode(texture:athleteJersey(teamColor(jersey),trim:teamColor(trim)),size:CGSize(width:34,height:31))
            torso.position.y = 1; torso.zPosition = 0.2; node.addChild(torso)
            let shadow = SKShapeNode(ellipseOf:CGSize(width:38,height:24)); shadow.fillColor = .black.withAlphaComponent(0.28); shadow.strokeColor = .clear; shadow.position = CGPoint(x:3,y:-7); shadow.zPosition = -3; node.addChild(shadow)
            // A compact illustrated athlete, with readable jersey numbers at game scale.
            let skinPalette = [SKColor(red:0.91,green:0.70,blue:0.52,alpha:1),
                SKColor(red:0.75,green:0.50,blue:0.33,alpha:1),
                SKColor(red:0.59,green:0.36,blue:0.23,alpha:1),
                SKColor(red:0.42,green:0.25,blue:0.16,alpha:1),
                SKColor(red:0.29,green:0.17,blue:0.12,alpha:1)]
            let skin = skinPalette[(p.number + p.id) % skinPalette.count]
            let shorts = SKShapeNode(rectOf:CGSize(width:25,height:12),cornerRadius:3)
            shorts.fillColor = teamColor(jersey); shorts.strokeColor = .black.withAlphaComponent(0.65); shorts.lineWidth = 1
            shorts.position.y = -13; shorts.zPosition = -0.3; node.addChild(shorts)
            athleteDetail(shorts,rect:CGRect(x:-10,y:-4,width:20,height:2),color:teamColor(trim))
            athleteDetail(shorts,rect:CGRect(x:-1,y:-6,width:2,height:8),color:.black.withAlphaComponent(0.32))
            let head = SKShapeNode(circleOfRadius:7.5)
            head.fillColor = skin; head.strokeColor = .black.withAlphaComponent(0.6); head.lineWidth = 1
            head.position = CGPoint(x:0,y:19); head.zPosition = 1; node.addChild(head)
            let highlight = SKShapeNode(ellipseOf:CGSize(width:8,height:5))
            highlight.fillColor = shade(skin,toward:.white,amount:0.26); highlight.strokeColor = .clear
            highlight.position = CGPoint(x:-2,y:1); head.addChild(highlight)
            let hair = SKShapeNode(ellipseOf:CGSize(width:12,height:7))
            hair.fillColor = SKColor(red:0.15,green:0.10,blue:0.08,alpha:1); hair.strokeColor = .clear
            hair.position.y = 4; hair.zPosition = 2; head.addChild(hair)
            if p.number % 4 == 0 {
                athleteDetail(head,rect:CGRect(x:-7,y:2,width:14,height:2.6),color:teamColor(trim),z:3)
            }
            for x:CGFloat in [-2.5,2.5] {
                athleteDetail(head,rect:CGRect(x:x-0.65,y:-1,width:1.3,height:1.1),color:.black,z:3)
            }
            for side in [-1,1] {
                let arm = SKShapeNode(rectOf:CGSize(width:8,height:17),cornerRadius:4)
                arm.fillColor = skin; arm.strokeColor = .black.withAlphaComponent(0.5); arm.lineWidth = 0.8
                arm.name = side == -1 ? "leftArm" : "rightArm"
                arm.position = CGPoint(x:CGFloat(side)*16,y:2); arm.zRotation = CGFloat(side)*0.32; arm.zPosition = -0.2; node.addChild(arm)
                athleteDetail(arm,rect:CGRect(x:-2.8,y:-5,width:5.6,height:2),color:teamColor(trim))
                if side == -1 { leftArms.append(arm) } else { rightArms.append(arm) }
                let leg = SKShapeNode(rectOf:CGSize(width:6,height:12),cornerRadius:2)
                leg.fillColor = skin; leg.strokeColor = .clear
                leg.position = CGPoint(x:CGFloat(side)*6,y:-18); leg.zPosition = -1; node.addChild(leg)
                if side == -1 { leftLegs.append(leg) } else { rightLegs.append(leg) }
                let shoe = SKShapeNode(rectOf:CGSize(width:8,height:7),cornerRadius:2)
                shoe.fillColor = .white; shoe.strokeColor = .darkGray; shoe.lineWidth = 0.8
                athleteDetail(shoe,rect:CGRect(x:-3,y:-2,width:6,height:1.2),color:teamColor(trim))
                shoe.name = side == -1 ? "leftShoe" : "rightShoe"; shoe.position = CGPoint(x:CGFloat(side)*6,y:-23); shoe.zPosition = -0.5; node.addChild(shoe)
                if side == -1 { leftShoes.append(shoe) } else { rightShoes.append(shoe) }

            }
            let number = SKLabelNode(fontNamed:"AvenirNext-Bold"); number.name = "jerseyNumber"; number.text = "\(p.number)"; number.fontSize = portraitCourt ? 15 : 13; number.verticalAlignmentMode = .center; number.fontColor = ink; number.zPosition = 1; node.addChild(number)
            addChild(node); playerNodes.append(node); jerseyLabels.append(number)
            gaitPhases.append(CGFloat(p.id)*0.67)
        }
        selection.strokeColor = .yellow; selection.lineWidth = 2.5; selection.fillColor = .yellow.withAlphaComponent(0.10); selection.zPosition = 4; addChild(selection)
        let innerRing = SKShapeNode(circleOfRadius:20); innerRing.strokeColor = .white.withAlphaComponent(0.55); innerRing.lineWidth = 1; innerRing.fillColor = .clear; selection.addChild(innerRing)
        possessionHalo.fillColor = .clear; possessionHalo.strokeColor = .white.withAlphaComponent(0.85)
        possessionHalo.lineWidth = 1.8; possessionHalo.zPosition = 3.8; possessionHalo.isHidden = true; addChild(possessionHalo)
        let pointer = CGMutablePath(); pointer.move(to:CGPoint(x:-7,y:5)); pointer.addLine(to:CGPoint(x:7,y:5)); pointer.addLine(to:CGPoint(x:0,y:-5)); pointer.closeSubpath()
        selectionPointer.path = pointer; selectionPointer.fillColor = .yellow; selectionPointer.strokeColor = .black
        selectionPointer.lineWidth = 1.2; selectionPointer.zPosition = 9.2; addChild(selectionPointer)
        passTargetRing.strokeColor = .cyan; passTargetRing.fillColor = .cyan.withAlphaComponent(0.12); passTargetRing.lineWidth = 3
        passTargetRing.zPosition = 4.2; passTargetRing.isHidden = true; addChild(passTargetRing)
        passTargetLine.strokeColor = .cyan.withAlphaComponent(0.65); passTargetLine.lineWidth = 2
        passTargetLine.zPosition = 2.9; passTargetLine.isHidden = true; addChild(passTargetLine)
        ballShadow.fillColor = .black.withAlphaComponent(0.35); ballShadow.strokeColor = .clear; ballShadow.zPosition = 3; addChild(ballShadow)
        let seams = CGMutablePath(); seams.move(to:CGPoint(x:-6,y:0)); seams.addLine(to:CGPoint(x:6,y:0)); seams.move(to:CGPoint(x:0,y:-6)); seams.addQuadCurve(to:CGPoint(x:0,y:6),control:CGPoint(x:5,y:0))
        let seamNode = SKShapeNode(path:seams); seamNode.strokeColor = ballReward == .midnightBall ? .white : .black; seamNode.lineWidth = 1; seamNode.zPosition = 1; ballNode.addChild(seamNode)
        ballNode.fillColor = ballReward.map { teamColor($0.color) } ?? .orange; ballNode.strokeColor = ballReward == .midnightBall ? .white : .black; ballNode.lineWidth = 1.5; ballNode.zPosition = 8; addChild(ballNode)
        selectedName.fontSize = portraitCourt ? 13 : 10; selectedName.fontColor = .white; selectedName.zPosition = 9
        selectedName.verticalAlignmentMode = .center; addChild(selectedName)
        selectedNameShadow.fontSize = selectedName.fontSize; selectedNameShadow.fontColor = .black
        selectedNameShadow.verticalAlignmentMode = .center; selectedNameShadow.zPosition = 8.9; addChild(selectedNameShadow)
        if portraitCourt {
            // The world is still 940 x 500; a rotated camera displays the long axis vertically.
            size = view.bounds.size
            anchorPoint = CGPoint(x:0.5,y:0.5)
            let verticalCamera = SKCameraNode()
            verticalCamera.position = CGPoint(x:470,y:250)
            verticalCamera.zRotation = -.pi/2
            addChild(verticalCamera)
            camera = verticalCamera
            fitPortraitCamera()
            selectedName.zRotation = -.pi/2
            selectedNameShadow.zRotation = -.pi/2
            selectionPointer.zRotation = -.pi/2
            arcadePlate.zRotation = -.pi/2
            arcadePlate.position = CGPoint(x:765,y:250)
        }
        previousPositions = game.players.map { $0.position }; render()
        #if targetEnvironment(simulator)
        if ProcessInfo.processInfo.arguments.contains("--ci-gameplay-smoke"), pausedMatch {
            togglePause()
        }
        #endif
        if !pausedMatch { audio.startCrowd() }
    }
    /// Officials are visual only, outside the playing boundary. They never
    /// obstruct players or alter collision, passing or shot outcomes.
    private func buildOfficials() {
        for side in 0..<2 {
            let official = SKNode()
            official.zPosition = 5
            official.position = CGPoint(x:side == 0 ? 360 : 580,y:side == 0 ? 506 : -6)
            official.zRotation = portraitCourt ? -.pi/2 : 0
            let torso = SKShapeNode(rectOf:CGSize(width:15,height:15),cornerRadius:3)
            torso.fillColor = .white; torso.strokeColor = .black; torso.lineWidth = 1
            official.addChild(torso)
            for stripe in [-4.0,0,4.0] {
                athleteDetail(torso,rect:CGRect(x:stripe-0.9,y:-6,width:1.8,height:12),color:.black)
            }
            let head = SKShapeNode(circleOfRadius:4.5)
            head.position = CGPoint(x:0,y:11); head.fillColor = SKColor(red:0.73,green:0.49,blue:0.31,alpha:1)
            head.strokeColor = .black; head.lineWidth = 0.7; official.addChild(head)
            for x in [-4.0,4.0] {
                athleteDetail(official,rect:CGRect(x:x-2.5,y:-15,width:5,height:8),color:.black,radius:2)
            }
            let arm = SKShapeNode(rectOf:CGSize(width:5,height:12),cornerRadius:2)
            arm.fillColor = .white; arm.strokeColor = .black; arm.lineWidth = 0.6
            arm.position = CGPoint(x:10,y:-2); official.addChild(arm)
            athleteDetail(official,rect:CGRect(x:-13,y:-8,width:5,height:12),color:.white,radius:2)
            addChild(official); officials.append(official); officialArms.append(arm)
        }
    }
    private func updateOfficials() {
        for (i,official) in officials.enumerated() {
            let target = CGFloat(max(90,min(850,game.ball.x+(i == 0 ? -70 : 70))))
            if !pausedMatch && !game.finished {
                official.position.x = reducedMotion ? target : official.position.x+(target-official.position.x)*0.08
            }
            let signaling = i == officialSignalIndex && officialSignalTime > 0
            officialArms[i].position = signaling ? CGPoint(x:10,y:7) : CGPoint(x:10,y:-2)
            officialArms[i].zRotation = signaling ? (officialDirection == .home ? -.pi/3 : .pi/3) : 0
        }
    }
    // Match the camera to the full-bleed view without stretching the court or
    // cutting off either basket on narrower and wider iPhones.
    private func fitPortraitCamera() {
        guard portraitCourt, let camera, size.width > 0, size.height > 0 else { return }
        // Give compact score and thumb controls more baseline clearance on tall phones.
        // The SpriteView remains full bleed and both baskets stay visible.
        camera.setScale(max(530 / size.width, 1240 / size.height))
    }
    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        fitPortraitCamera()
    }
    override func willMove(from view: SKView) { audio.stop() }
    /// Expand the visible scene around the unchanged 940 x 500 simulation court.
    /// Court coordinates and joystick behavior are unaffected.
    private func buildArena() {
        size = CGSize(width:1004,height:624)
        anchorPoint = CGPoint(x:32.0/1004.0,y:62.0/624.0)
        func panel(_ rect:CGRect,_ color:SKColor,z:CGFloat = -2) {
            let node = SKShapeNode(rect:rect,cornerRadius:3)
            node.fillColor = color; node.strokeColor = .clear; node.zPosition = z
            addChild(node)
        }
        scoringEffects.zPosition = 10; addChild(scoringEffects)
        let dark = SKColor(red:0.04,green:0.07,blue:0.13,alpha:1)
        panel(CGRect(x:-32,y:-62,width:1004,height:624),dark,z:-5)
        if portraitCourt {
            // Extend the school-colored arena around both baselines on tall phones.
            // All playable court coordinates and camera scaling stay unchanged.
            for right in [false,true] {
                let edge:CGFloat = right ? 940 : -180
                panel(CGRect(x:edge,y:-62,width:180,height:624),
                    shade(teamColor(venuePrimary),toward:.black,amount:0.78),z:-4.8)
                for i in 0..<5 {
                    let x:CGFloat = right ? 944+CGFloat(i)*30 : -8-CGFloat(i)*30
                    panel(CGRect(x:x,y:-62,width:2,height:624),
                        teamColor(venueSecondary).withAlphaComponent(0.12),z:-4.5)
                }
            }
        }
        for y in [-62.0,518.0] {
            panel(CGRect(x:-27,y:y,width:994,height:42),SKColor(red:0.15,green:0.19,blue:0.27,alpha:1),z:-4)
            panel(CGRect(x:-27,y:y == -62 ? -22 : 518,width:994,height:3),teamColor(venueSecondary),z:-1)
        }
        // LED-style arena ribbons sit outside the live playing area.
        for y:CGFloat in [-20,516] {
            for i in 0..<16 {
                let rail = SKShapeNode(rect:CGRect(x:CGFloat(i)*59+3,y:y,width:54,height:4),cornerRadius:1)
                rail.fillColor = i%2 == 0 ? teamColor(venuePrimary) : teamColor(venueSecondary)
                rail.strokeColor = .clear; rail.alpha = 0.68; rail.zPosition = 2
                addChild(rail); arenaRails.append(rail)
            }
        }
        // Crowd artwork is baked once into four independent sections.
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        for upper in [false,true] {
            for right in [false,true] {
                let crowdTeam: Team = stage.isNeutralVenue ? (right ? .away : .home) : (right && !upper ? (venueTeam == .home ? .away : .home) : venueTeam)
                let crowdSchool = crowdTeam == .home ? home : away
                crowdTeams.append(crowdTeam)
                let color = teamColor(crowdSchool.primary)
                let accent = teamColor(crowdSchool.secondary)
                let crowd = UIGraphicsImageRenderer(size:CGSize(width:450,height:39),format:format).image { ctx in
                    let cg = ctx.cgContext
                    cg.setFillColor(UIColor(red:0.12,green:0.14,blue:0.18,alpha:1).cgColor)
                    cg.fill(CGRect(x:0,y:0,width:450,height:39))
                    for row in 0..<3 {
                        let y = CGFloat(row*13)
                        cg.setFillColor(UIColor.white.withAlphaComponent(0.08).cgColor)
                        cg.fill(CGRect(x:0,y:y+12,width:450,height:1))
                        for col in 0..<37 {
                            let x = CGFloat(col*12)+CGFloat(row%2)*5
                            let style = (row*37+col*17+(right ? 7 : 0))%11
                            let shirt = style < 6 ? color : style < 9 ? accent : UIColor(white:0.62,alpha:1)
                            cg.setFillColor(shirt.cgColor)
                            cg.fillEllipse(in:CGRect(x:x,y:y+5,width:10,height:8))
                            if (row+col)%7 == 0 {
                                cg.setFillColor(accent.cgColor)
                                cg.fill(CGRect(x:x-1,y:y+2,width:3,height:6))
                                cg.fill(CGRect(x:x+8,y:y+2,width:3,height:6))
                            }
                            let skin = [UIColor(red:0.86,green:0.65,blue:0.48,alpha:1),
                                        UIColor(red:0.58,green:0.36,blue:0.24,alpha:1),
                                        UIColor(red:0.36,green:0.22,blue:0.16,alpha:1)][style%3]
                            cg.setFillColor(skin.cgColor)
                            cg.fillEllipse(in:CGRect(x:x+3,y:y+1,width:5,height:6))
                        }
                    }
                }
                let section = SKSpriteNode(texture:SKTexture(image:crowd),size:CGSize(width:450,height:39))
                section.position = CGPoint(x:right ? 709 : 231,y:upper ? 540 : -40)
                section.zPosition = -3; addChild(section); crowdSections.append(section)
            }
        }
        for team in Team.allCases {
            let x:CGFloat = team == .home ? 230 : 710
            let school = team == .home ? home : away
            let tint = teamColor(school.primary)
            panel(CGRect(x:x-126,y:502,width:252,height:15),tint,z:-1)
            let coach = SKShapeNode(rectOf:CGSize(width:9,height:14),cornerRadius:2)
            coach.fillColor = .darkGray; coach.strokeColor = .white.withAlphaComponent(0.45)
            coach.lineWidth = 0.6; coach.position = CGPoint(x:x-115,y:509); addChild(coach)
            var labels:[SKLabelNode] = []
            for i in 0..<8 {
                let seat = SKShapeNode(rectOf:CGSize(width:18,height:13),cornerRadius:2)
                seat.fillColor = teamColor(school.secondary); seat.strokeColor = .black.withAlphaComponent(0.7)
                seat.lineWidth = 0.6; seat.position = CGPoint(x:x-87+CGFloat(i)*25,y:509); addChild(seat)
                let number = SKLabelNode(fontNamed:"AvenirNext-Bold")
                number.fontSize = 9; number.fontColor = .white; number.verticalAlignmentMode = .center
                number.position = seat.position; number.zPosition = 1; addChild(number); labels.append(number)
            }
            benchLabels[team] = labels
            let banner = SKLabelNode(fontNamed:"AvenirNext-Heavy")
            banner.text = school.abbreviation + (stage.isNeutralVenue ? " FAN SECTION" : (team == venueTeam ? " STUDENT SECTION" : " VISITORS"))
            banner.fontSize = 10; banner.fontColor = .white.withAlphaComponent(0.9)
            banner.position = CGPoint(x:x,y:-15); banner.verticalAlignmentMode = .center; addChild(banner)
            let mascot = makeMascot(school)
            mascot.position = CGPoint(x:team == .home ? 92 : 848,y:-16)
            mascot.zPosition = 4; addChild(mascot); mascotNodes[team] = mascot
        }
        let arenaTitle = SKLabelNode(fontNamed:"AvenirNext-Heavy")
        arenaTitle.text = venueTitle.uppercased()
        arenaTitle.fontSize = 12; arenaTitle.fontColor = .white
        arenaTitle.position = CGPoint(x:470,y:-15); arenaTitle.verticalAlignmentMode = .center
        arenaTitle.zPosition = 2; addChild(arenaTitle)
        arenaMessage.fontSize = 13; arenaMessage.fontColor = .white
        arenaMessage.position = CGPoint(x:470,y:509); arenaMessage.verticalAlignmentMode = .center
        arenaMessage.zPosition = 2; arenaMessage.text = arenaIdleMessage; addChild(arenaMessage)
    }
    // Original team marks are drawn once at scene creation, using school colors.
    private func schoolMark(_ school: School, scale: CGFloat) -> SKNode {
        let mark = SKNode()
        let primary = teamColor(school.primary)
        let light = shade(teamColor(school.secondary),toward:.white,amount:0.28)
        let dark = shade(primary,toward:.black,amount:0.72)
        let mid = shade(primary,toward:.white,amount:0.35)
        func shape(_ coordinates: [(CGFloat,CGFloat)], _ fill: SKColor, stroke: SKColor = .clear, width: CGFloat = 0) {
            guard let first = coordinates.first else { return }
            let path = CGMutablePath()
            path.move(to:CGPoint(x:first.0,y:first.1))
            for point in coordinates.dropFirst() { path.addLine(to:CGPoint(x:point.0,y:point.1)) }
            path.closeSubpath()
            let node = SKShapeNode(path:path)
            node.fillColor = fill; node.strokeColor = stroke; node.lineWidth = width
            node.lineJoin = .round; node.zPosition = CGFloat(mark.children.count)*0.01; mark.addChild(node)
        }
        func disc(_ x: CGFloat,_ y: CGFloat,_ rx: CGFloat,_ ry: CGFloat,_ color: SKColor) {
            let node = SKShapeNode(ellipseOf:CGSize(width:rx*2,height:ry*2))
            node.position = CGPoint(x:x,y:y); node.fillColor = color; node.strokeColor = .clear
            node.zPosition = CGFloat(mark.children.count)*0.01; mark.addChild(node)
        }
        let name = school.mascot.lowercased()
        let birds = ["falcons","hawks","eagles","ospreys","herons","condors","roadrunners","ravens"]
        let cats = ["panthers","cougars","bobcats","jaguars"]
        let canines = ["foxes","wolves","timberwolves","coyotes"]
        if birds.contains(name) {
            shape([(-36,22),(-11,35),(19,28),(36,13),(25,4),(38,-2),(17,-17),(-9,-30),(-22,-17),(-35,-3)],light,stroke:dark,width:3)
            shape([(-36,22),(-10,35),(21,28),(9,14),(-14,5),(-27,-11)],mid)
            shape([(9,14),(29,12),(38,-2),(19,-7),(12,-1)],.systemYellow,stroke:dark,width:2)
            shape([(-6,12),(18,15),(9,6),(-1,5)],dark)
            disc(8,10,2,2,.white)
            shape([(-23,0),(-10,-4),(-18,-12),(-4,-12),(-9,-30)],dark)
        } else if name == "owls" {
            shape([(-32,31),(-15,21),(0,27),(15,21),(32,31),(29,-12),(16,-30),(0,-35),(-16,-30),(-29,-12)],mid,stroke:dark,width:3)
            disc(-15,7,14,14,light); disc(15,7,14,14,light)
            disc(-14,7,7,8,dark); disc(14,7,7,8,dark)
            disc(-12,9,2.5,2.5,.white); disc(16,9,2.5,2.5,.white)
            shape([(-6,-4),(6,-4),(0,-17)],.systemYellow,stroke:dark,width:1)
        } else if canines.contains(name) || cats.contains(name) || ["bears","otters"].contains(name) {
            if canines.contains(name) {
                shape([(-33,34),(-9,22),(9,22),(33,34),(28,3),(34,-9),(15,-29),(0,-35),(-15,-29),(-34,-9),(-28,3)],mid,stroke:dark,width:3)
            } else {
                disc(-24,22,13,13,dark); disc(24,22,13,13,dark)
                disc(-24,22,8,8,mid); disc(24,22,8,8,mid)
                shape([(-29,21),(0,30),(29,21),(34,-5),(17,-27),(0,-34),(-17,-27),(-34,-5)],mid,stroke:dark,width:3)
            }
            shape([(-28,7),(-9,15),(0,1),(9,15),(28,7),(17,-15),(0,-30),(-17,-15)],light)
            shape([(-22,11),(-4,7),(-9,0),(-21,3)],dark)
            shape([(22,11),(4,7),(9,0),(21,3)],dark)
            shape([(-8,-9),(8,-9),(0,-17)],dark)
            disc(0,-23,8,3,dark)
        } else if ["bison","mustangs","stallions","rams","elk"].contains(name) {
            shape([(-33,20),(-19,34),(-11,16),(11,16),(19,34),(33,20),(23,3),(18,-20),(0,-34),(-18,-20),(-23,3)],mid,stroke:dark,width:3)
            if ["bison","rams","elk"].contains(name) {
                shape([(-18,20),(-34,36),(-39,16),(-25,7),(-13,13)],light,stroke:dark,width:2)
                shape([(18,20),(34,36),(39,16),(25,7),(13,13)],light,stroke:dark,width:2)
            } else { shape([(-14,25),(3,37),(14,23),(2,13)],dark) }
            shape([(-19,0),(-8,6),(8,6),(19,0),(14,-25),(-14,-25)],light)
            disc(-12,6,4,3,dark); disc(12,6,4,3,dark)
            disc(-7,-17,3,3,dark); disc(7,-17,3,3,dark)
        } else if ["orcas","sharks","gators","breakers"].contains(name) {
            shape([(-39,-13),(-19,5),(-6,12),(2,34),(12,14),(32,9),(40,-6),(22,-22),(-7,-24),(-24,-17),(-39,-29)],mid,stroke:dark,width:3)
            shape([(-19,-10),(3,-2),(34,-6),(22,-19),(-7,-20)],light)
            disc(20,4,4,4,dark)
            shape([(15,-7),(34,-9),(23,-13)],dark)
        } else {
            shape([(-35,32),(35,32),(31,-13),(0,-39),(-31,-13)],dark,stroke:light,width:4)
            shape([(-28,25),(28,25),(24,-10),(0,-30),(-24,-10)],mid)
            let letter = SKLabelNode(fontNamed:"AvenirNext-Heavy")
            letter.text = String(school.abbreviation.prefix(2)); letter.fontSize = 30
            letter.fontColor = light; letter.verticalAlignmentMode = .center
            letter.zPosition = CGFloat(mark.children.count)*0.01; mark.addChild(letter)
        }
        mark.setScale(scale)
        return mark
    }
    private func makeMascot(_ school: School) -> SKNode {
        let mascot = SKNode()
        let body = SKShapeNode(rectOf:CGSize(width:30,height:22),cornerRadius:8)
        body.fillColor = teamColor(school.primary); body.strokeColor = teamColor(school.secondary)
        body.lineWidth = 2; mascot.addChild(body)
        for side in [-1,1] {
            let arm = SKShapeNode(circleOfRadius:5)
            arm.fillColor = teamColor(school.secondary); arm.strokeColor = .darkGray
            arm.position = CGPoint(x:CGFloat(side)*17,y:1); mascot.addChild(arm)
        }
        let head = schoolMark(school,scale:0.47)
        head.position.y = 19; head.zPosition = 1
        mascot.addChild(head)
        let name = SKLabelNode(fontNamed:"AvenirNext-Heavy")
        name.text = school.abbreviation; name.fontSize = 9
        name.fontColor = .white; name.verticalAlignmentMode = .center; name.position.y = -3
        name.zPosition = 2; mascot.addChild(name)
        return mascot
    }
    private func cheerMascot(_ team: Team, championship: Bool = false) {
        guard !reducedMotion, let mascot = mascotNodes[team] else { return }
        mascot.removeAllActions(); mascot.yScale = 1; mascot.xScale = 1; mascot.zRotation = 0
        let hop = SKAction.sequence([.group([.scale(to:1.15,duration:0.14),.rotate(toAngle:0.18,duration:0.14)]),
            .group([.scale(to:1,duration:0.14),.rotate(toAngle:0,duration:0.14)])])
        mascot.run(.repeat(hop,count:championship ? 5 : 2))
    }
    private func celebrateChampionship(_ winner: Team) {
        guard let title = stage.celebrationTitle else { return }
        arenaMessage.text = title
        cheerMascot(winner,championship:true)
        guard !reducedMotion else { return }
        let school = winner == .home ? home : away
        let colors: [SKColor] = [teamColor(school.primary),teamColor(school.secondary),.yellow,.white,.cyan]
        confettiLayer.removeAllChildren()
        for i in 0..<64 {
            let piece = SKShapeNode(rectOf:CGSize(width:6,height:10),cornerRadius:1)
            piece.fillColor = colors[i%colors.count]; piece.strokeColor = .clear
            let x = CGFloat(35+(i*137)%870)
            piece.position = CGPoint(x:x,y:480+CGFloat(i%7)*6)
            confettiLayer.addChild(piece)
            let fall = SKAction.moveBy(x:CGFloat((i%9)-4)*11,y:-430,duration:1.5+Double(i%8)*0.12)
            let rotate = SKAction.rotate(byAngle:CGFloat(i%2 == 0 ? 1 : -1)*2*CGFloat.pi,duration:fall.duration)
            piece.run(.sequence([.group([fall,rotate,.fadeOut(withDuration:fall.duration)]),.removeFromParent()]))
        }
    }
    /// Roster labels change only when a substitution occurs or a match resets.
    /// Avoid allocating and sorting full box scores on every animation frame.
    private func refreshRosterLabels() {
        guard displayedSubstitutionCount != game.substitutionCount else { return }
        displayedSubstitutionCount = game.substitutionCount
        displayedSelection = -1
        for p in game.players where jerseyLabels.indices.contains(p.id) {
            jerseyLabels[p.id].text = String(p.number)
        }
        for team in Team.allCases {
            let bench = game.boxScore(for:team).filter { !$0.active }.sorted { $0.number < $1.number }
            for (i,label) in (benchLabels[team] ?? []).enumerated() {
                label.text = i < bench.count ? String(bench[i].number) : ""
            }
        }
    }
    // Localized feedback avoids covering the court or flashing the whole screen.
    private func showBasketFeedback(team:Team,points:Int) {
        let hoop = team.hoop
        let origin = CGPoint(x:hoop.x,y:hoop.y)
        let school = team == .home ? home : away
        let accent = shade(teamColor(school.primary),toward:.white,amount:0.50)
        let label = SKLabelNode(fontNamed:"AvenirNext-Heavy")
        label.text = "+\(points)"
        label.fontSize = 28; label.fontColor = .white
        label.verticalAlignmentMode = .center
        label.zRotation = portraitCourt ? -.pi/2 : 0
        label.position = CGPoint(x:origin.x+(portraitCourt ? (team == .home ? -36 : 36) : 0),
                                 y:origin.y+(portraitCourt ? 0 : 36))
        scoringEffects.addChild(label)
        if reducedMotion {
            label.run(.sequence([.wait(forDuration:0.85),.removeFromParent()]))
            return
        }
        let ring = SKShapeNode(circleOfRadius:13)
        ring.position = origin; ring.strokeColor = accent; ring.fillColor = .clear
        ring.lineWidth = 3; scoringEffects.addChild(ring)
        ring.run(.sequence([.group([.scale(to:3.3,duration:0.42),.fadeOut(withDuration:0.42)]),.removeFromParent()]))
        let drift = SKAction.moveBy(x:portraitCourt ? 18 : 0,y:portraitCourt ? 0 : 18,duration:0.65)
        label.run(.sequence([.group([drift,.fadeOut(withDuration:0.65)]),.removeFromParent()]))
        for (i,rail) in arenaRails.enumerated() {
            rail.removeAction(forKey:"score")
            rail.alpha = 0.68
            rail.run(.sequence([.wait(forDuration:Double(i%16)*0.025),
                .fadeAlpha(to:1,duration:0.16),.fadeAlpha(to:0.68,duration:0.35)]),withKey:"score")
        }
    }
    private func updateArena() {
        let homePoints = game.homeScore - previousHomeScore
        let awayPoints = game.awayScore - previousAwayScore
        let homeScored = homePoints > 0
        let awayScored = awayPoints > 0
        previousHomeScore = game.homeScore; previousAwayScore = game.awayScore
        let scoringMessage = arcadeScoring.update(home:game.homeScore,away:game.awayScore,half:game.half,seconds:game.gameClock)
        let dunkMade = game.homeDunks > previousDunks
        previousDunks = game.homeDunks
        let alleyOopMade = game.homeAlleyOops > previousAlleyOops
        previousAlleyOops = game.homeAlleyOops
        let buzzer = game.buzzerBeaters > previousBuzzers
        previousBuzzers = game.buzzerBeaters
        let buzzerMessage = game.lastBuzzerTeam == .home ? "BUZZER BEATER!" : "OPPONENT BUZZER BEATER!"
        if let message = buzzer ? buzzerMessage : alleyOopMade ? "ALLEY-OOP!" : dunkMade ? "SLAM DUNK!" : scoringMessage {
            arcadePlate.removeAllActions()
            arcadeBanner.text = message
            arcadeBanner.fontSize = buzzer && !homeScored ? 18 : 23
            arcadeBanner.fontColor = buzzer ? .orange : homeScored ? .yellow : .white
            arcadePlate.strokeColor = buzzer ? .orange : homeScored ? .yellow : .cyan
            let bannerScale: CGFloat = portraitCourt ? 0.68 : 1
            arcadePlate.alpha = 1; arcadePlate.setScale(bannerScale)
            arcadePlate.fillColor = .black.withAlphaComponent(portraitCourt ? 0.58 : 0.85)
            if reducedMotion {
                arcadePlate.run(.sequence([.wait(forDuration:1.15),.hide()]))
                arcadePlate.isHidden = false
            } else {
                arcadePlate.isHidden = false
                arcadePlate.setScale(bannerScale*0.88)
                arcadePlate.run(.sequence([.scale(to:bannerScale*1.04,duration:0.10),.scale(to:bannerScale,duration:0.09),
                    .wait(forDuration:portraitCourt ? 0.68 : 0.95),.fadeOut(withDuration:0.22)]))
            }
        }
        if homeScored || awayScored {
            let scoringTeam: Team = homeScored ? .home : .away
            showBasketFeedback(team:scoringTeam,points:homeScored ? homePoints : awayPoints)
            cheerMascot(scoringTeam)
            arenaMessage.removeAction(forKey:"message")
            arenaMessage.text = homeScored ? "\(home.abbreviation) SCORES!" : "\(away.abbreviation) SCORES!"
            arenaMessage.run(.sequence([.wait(forDuration:1.4),.run { [weak self] in
                if self?.game.finished == false { self?.arenaMessage.text = self.map { $0.arenaIdleMessage } }
            }]),withKey:"message")
            if !reducedMotion {
                for (i,section) in crowdSections.enumerated() where crowdTeams.indices.contains(i) && crowdTeams[i] == scoringTeam {
                    section.removeAction(forKey:"cheer")
                    section.setScale(1)
                    section.run(.sequence([.wait(forDuration:Double(i)*0.06),.scaleY(to:1.12,duration:0.13),.scaleY(to:1,duration:0.15),
                                           .scaleY(to:1.08,duration:0.13),.scaleY(to:1,duration:0.15)]),withKey:"cheer")
                }
            }
        }
        if game.finished && !celebratedFinal {
            celebratedFinal = true
            arenaMessage.removeAction(forKey:"message")
            if game.homeScore == game.awayScore { arenaMessage.text = "TIE GAME"; return }
            let winner: Team = game.homeScore > game.awayScore ? .home : .away
            arenaMessage.text = winner == .home ? "\(home.abbreviation) WINS" : "\(away.abbreviation) WINS"
            if stage.isChampionship { celebrateChampionship(winner) }
            else { cheerMascot(winner) }
        }
    }
    private func buildCourt() {
        let floor = SKShapeNode(rect:CGRect(x:8,y:8,width:924,height:484),cornerRadius:4); floor.fillColor = SKColor(red:0.86,green:0.65,blue:0.40,alpha:1); floor.strokeColor = .clear
        switch courtStyle {
        case .classic, .team: break
        case .light: floor.fillColor = SKColor(red:0.89,green:0.75,blue:0.52,alpha:1)
        case .dark: floor.fillColor = SKColor(red:0.40,green:0.25,blue:0.15,alpha:1)
        }
        if let courtReward { floor.fillColor = teamColor(courtReward.color) }
        addChild(floor)
        // Bake deterministic plank variation, staggered joints and grain into one texture.
        // Only built when the scene is first presented; never allocate textures in update().
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let wood = UIGraphicsImageRenderer(size:CGSize(width:924,height:484),format:format).image { ctx in
            let cg = ctx.cgContext
            cg.setFillColor(floor.fillColor.cgColor); cg.fill(CGRect(x:0,y:0,width:924,height:484))
            // Warm arena light reflected across the polished maple.
            let lights = [UIColor.white.withAlphaComponent(0.22).cgColor, UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.14).cgColor]
            if let gradient = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:lights as CFArray,locations:[0,0.52,1]) {
                cg.drawLinearGradient(gradient,start:CGPoint(x:0,y:0),end:CGPoint(x:924,y:484),options:[])
            }
            for row in 0..<44 {
                let y = CGFloat(row)*11
                let alpha = CGFloat((row*13)%9+2)/100
                cg.setFillColor((row%2 == 0 ? UIColor.white : UIColor.black).withAlphaComponent(alpha).cgColor)
                cg.fill(CGRect(x:0,y:y,width:924,height:11))
                cg.setFillColor(UIColor.black.withAlphaComponent(0.12).cgColor)
                cg.fill(CGRect(x:0,y:y,width:924,height:0.55))
                for col in 0..<8 {
                    let x = CGFloat(col)*132+CGFloat((row%4)*33)-66
                    cg.fill(CGRect(x:x,y:y,width:0.8,height:11))
                }
                cg.setStrokeColor(UIColor.white.withAlphaComponent(0.08).cgColor)
                cg.setLineWidth(0.6)
                for strand in 0..<3 {
                    let x = CGFloat((row*71+strand*283)%850)
                    cg.move(to:CGPoint(x:x,y:y+3+CGFloat(strand)*2))
                    cg.addQuadCurve(to:CGPoint(x:x+74,y:y+4+CGFloat(strand)*2),control:CGPoint(x:x+37,y:y+1+CGFloat(strand)*2))
                    cg.strokePath()
                }
            }
        }
        let texture = SKSpriteNode(texture:SKTexture(image:wood),size:CGSize(width:924,height:484))
        texture.position = CGPoint(x:470,y:250); texture.zPosition = 0.1; addChild(texture)
        // An illuminated hardwood border and school-colored advertising rail.
        let border = SKShapeNode(rect:CGRect(x:3,y:3,width:934,height:494),cornerRadius:6)
        border.fillColor = .clear; border.strokeColor = shade(teamColor(venuePrimary),toward:.white,amount:0.35)
        border.lineWidth = 5; border.zPosition = 0.25; addChild(border)
        // Branded out-of-bounds apron, under the regulation court markings.
        for edge in [CGRect(x:8,y:8,width:924,height:12),CGRect(x:8,y:480,width:924,height:12),
                     CGRect(x:8,y:20,width:12,height:460),CGRect(x:920,y:20,width:12,height:460)] {
            let apron = SKShapeNode(rect:edge)
            apron.fillColor = teamColor(venuePrimary); apron.strokeColor = .clear; apron.zPosition = 0.3; addChild(apron)
        }
        // Four distinct venue design families, with each school's own palette
        // and wordmark. All artwork stays independent of collision geometry.
        let pattern = stage.isNeutralVenue ? 3 : venue.identity.courtPattern
        let primary = teamColor(venuePrimary)
        let secondary = teamColor(venueSecondary)
        let venueDark = shade(primary,toward:.black,amount:0.44)
        if pattern == 1 || pattern == 3 {
            for y:CGFloat in [24,464] {
                let trim = SKShapeNode(rect:CGRect(x:22,y:y,width:896,height:12))
                trim.fillColor = secondary.withAlphaComponent(0.25)
                trim.strokeColor = .clear; trim.zPosition = 0.33; addChild(trim)
            }
        }
        if pattern == 2 {
            // Two-tone hardwood insets distinguish the two attacking halves.
            for x:CGFloat in [22,472] {
                let inset = SKShapeNode(rect:CGRect(x:x,y:22,width:446,height:456))
                inset.fillColor = venueDark.withAlphaComponent(0.10)
                inset.strokeColor = .clear; inset.zPosition = 0.24; addChild(inset)
            }
        }
        for right in [false,true] {
            let text = SKLabelNode(fontNamed:"AvenirNext-Heavy")
            text.text = stage.isNeutralVenue ? stage.rawValue.uppercased() : venue.abbreviation + " • " + String(venue.identity.founded)
            text.fontSize = 12; text.fontColor = venueDark.withAlphaComponent(0.65)
            text.position = CGPoint(x:right ? 645 : 295,y:right ? 68 : 432)
            text.verticalAlignmentMode = .center
            text.zRotation = portraitCourt ? -.pi/2 : 0
            text.zPosition = 0.46; addChild(text)
        }
        for i in 0..<24 {
            let width: CGFloat = pattern == 0 ? 14 : pattern == 1 ? 24 : pattern == 2 ? 8 : 32
            for y in [CGFloat(10),CGFloat(482)] {
                let mark = SKShapeNode(rect:CGRect(x:24+CGFloat(i)*37,y:y,width:width,height:6))
                mark.fillColor = teamColor(venueSecondary); mark.strokeColor = .clear
                mark.zPosition = 0.4; addChild(mark)
            }
        }
        func line(_ path:CGPath,width:CGFloat=2.4,color:SKColor = .white) { let s = SKShapeNode(path:path); s.strokeColor = color; s.lineWidth = width; s.zPosition = 1; addChild(s) }
        func rect(_ r:CGRect) { line(CGPath(rect:r,transform:nil)) }
        rect(CGRect(x:20,y:20,width:900,height:460))
        let mid = CGMutablePath(); mid.move(to:CGPoint(x:470,y:20)); mid.addLine(to:CGPoint(x:470,y:480)); line(mid)
        line(CGPath(ellipseIn:CGRect(x:410,y:190,width:120,height:120),transform:nil))
        for right in [false,true] {
            let endline = SKLabelNode(fontNamed:"AvenirNext-Heavy"); endline.text = stage.isNeutralVenue ? (right ? stage.rawValue.uppercased() : "CAMPUS KINGS") : (right ? venue.mascot.uppercased() : venue.name.uppercased()); endline.fontSize = 10; endline.fontColor = .white.withAlphaComponent(0.9); endline.position = CGPoint(x:right ? 930 : 10,y:250); endline.verticalAlignmentMode = .center; endline.zRotation = portraitCourt ? -.pi/2 : (right ? -.pi/2 : .pi/2); endline.zPosition = 2; addChild(endline)
            let x:CGFloat = right ? 888 : 52, base:CGFloat = right ? 920 : 20
            let paintX:CGFloat = right ? 735 : 20
            let paint = SKShapeNode(rect:CGRect(x:paintX,y:180,width:185,height:140)); paint.fillColor = teamColor(venuePrimary).withAlphaComponent(courtStyle == .team ? 0.98 : 0.88); paint.strokeColor = .clear; paint.zPosition = 0.5; addChild(paint)
            if pattern == 1 {
                // Contrast-color lane border.
                let stripe = SKShapeNode(rect:CGRect(x:paintX+5,y:185,width:175,height:130))
                stripe.fillColor = .clear; stripe.strokeColor = secondary
                stripe.lineWidth = 3; stripe.zPosition = 0.55; addChild(stripe)
            } else if pattern == 2 {
                // Stained maple key with the school's signature color bands.
                paint.fillColor = primary.withAlphaComponent(0.38)
                for y:CGFloat in [180,310] {
                    let stripe = SKShapeNode(rect:CGRect(x:paintX,y:y,width:185,height:10))
                    stripe.fillColor = primary; stripe.strokeColor = .clear
                    stripe.zPosition = 0.55; addChild(stripe)
                }
            } else if pattern == 3 {
                // Split-tone key with a dark restricted-area end.
                let endPaint = SKShapeNode(rect:CGRect(x:right ? 855 : 20,y:180,width:65,height:140))
                endPaint.fillColor = venueDark; endPaint.strokeColor = .clear
                endPaint.zPosition = 0.55; addChild(endPaint)
            }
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
            // Restricted-area arc and lane marks are presentation-only.
            let restricted = CGMutablePath()
            for k in 0...24 {
                let theta = -.pi/2 + CGFloat(k)*CGFloat.pi/24
                let point = CGPoint(x:x+sign*42*cos(theta),y:250+42*sin(theta))
                if k == 0 { restricted.move(to:point) } else { restricted.addLine(to:point) }
            }
            line(restricted,width:1.6)
            for offset in [CGFloat(38),72,108,144] {
                let lx = base + sign*offset
                let mark = CGMutablePath()
                mark.move(to:CGPoint(x:lx,y:180)); mark.addLine(to:CGPoint(x:lx,y:173))
                mark.move(to:CGPoint(x:lx,y:320)); mark.addLine(to:CGPoint(x:lx,y:327))
                line(mark,width:1.4)
            }
            let net = SKShapeNode(circleOfRadius:8)
            net.fillColor = .white.withAlphaComponent(0.30); net.strokeColor = .white.withAlphaComponent(0.75)
            net.lineWidth = 1; net.position = CGPoint(x:x,y:250); net.zPosition = 1.1; addChild(net)
            for offset in [-4,0,4] {
                let mesh = CGMutablePath()
                mesh.move(to:CGPoint(x:x+CGFloat(offset),y:244))
                mesh.addLine(to:CGPoint(x:x-CGFloat(offset),y:256))
                line(mesh,width:0.7,color:.white.withAlphaComponent(0.8))
            }
            let rim = SKShapeNode(circleOfRadius:9)
            rim.strokeColor = .orange; rim.fillColor = .clear; rim.lineWidth = 3
            rim.position = CGPoint(x:x,y:250); rim.zPosition = 1.3; addChild(rim)
        }
        let crestOuter = SKShapeNode(circleOfRadius:66)
        crestOuter.fillColor = teamColor(venueSecondary); crestOuter.strokeColor = .white.withAlphaComponent(0.8)
        crestOuter.lineWidth = 2; crestOuter.position = CGPoint(x:470,y:250); crestOuter.zPosition = 0.6; addChild(crestOuter)
        let medallion = SKShapeNode(circleOfRadius:55)
        medallion.fillColor = teamColor(venuePrimary).withAlphaComponent(0.90); medallion.strokeColor = teamColor(venueSecondary)
        medallion.lineWidth = 4; medallion.position = CGPoint(x:470,y:250); medallion.zPosition = 0.7; addChild(medallion)
        let crest = SKNode(); crest.position = CGPoint(x:470,y:250); crest.zPosition = 0.8
        crest.zRotation = portraitCourt ? -.pi/2 : 0
        if stage.isNeutralVenue {
            let trophy = SKLabelNode(fontNamed:"AvenirNext-Heavy")
            trophy.text = stage.isChampionship ? "🏆" : "🏀"; trophy.fontSize = 46
            trophy.verticalAlignmentMode = .center; trophy.position.y = 8; crest.addChild(trophy)
        } else {
            let logo = schoolMark(venue,scale:0.94)
            logo.position.y = 7; crest.addChild(logo)
        }
        let mascot = SKLabelNode(fontNamed:"AvenirNext-Heavy"); mascot.text = stage.isNeutralVenue ? "CAMPUS KINGS" : venue.abbreviation; mascot.fontSize = stage.isNeutralVenue ? 9 : 14
        mascot.fontColor = .white; mascot.position.y = -39; mascot.verticalAlignmentMode = .center
        crest.addChild(mascot); addChild(crest)
    }
    #if targetEnvironment(simulator)
    private var ciGameplayReported = false
    private var ciContinuedGameplayReported = false
    #endif
    override func update(_ currentTime:TimeInterval) {
        defer { lastTime = currentTime }
        guard lastTime > 0, !pausedMatch, !game.finished else { return }
        var remaining = max(0,min(0.15,currentTime-lastTime))
        while remaining > 0 && !game.finished {
            let dt = min(remaining,0.025)
            let oldHalf = game.half
            let wasInTimeout = game.timeoutActive
            game.step(dt); remaining -= dt
            if !wasInTimeout && game.timeoutActive { clearTransientControls() }
            if oldHalf == 1 && game.half == 2 {
                broadcastBreak = "HALFTIME"
                pausedMatch = true
                clearTransientControls()
                audio.stopCrowd()
                break
            }
        }
        officialSignalTime = max(0,officialSignalTime-min(0.15,max(0,currentTime-lastTime)))
        motionPhase += CGFloat(min(0.15,max(0,currentTime-lastTime)))*16
        render()
        #if targetEnvironment(simulator)
        if !ciGameplayReported, ProcessInfo.processInfo.arguments.contains("--ci-gameplay-smoke"), game.gameClock < 118 {
            ciGameplayReported = true
            // The simulator harness reads this marker from the app data container.
            let marker = FileManager.default.temporaryDirectory.appendingPathComponent("ci-gameplay-running")
            try? Data("game clock advanced".utf8).write(to:marker,options:.atomic)
        }
        if !ciContinuedGameplayReported, ProcessInfo.processInfo.arguments.contains("--ci-gameplay-smoke"), game.gameClock < 112 {
            ciContinuedGameplayReported = true
            let marker = FileManager.default.temporaryDirectory.appendingPathComponent("ci-gameplay-continued")
            try? Data("game clock continued advancing".utf8).write(to:marker,options:.atomic)
        }
        #endif
    }
    /// A short officiating overlay survives the possession reset and does not
    /// intercept touch input. Reduced motion retains the same readable hold.
    private func showRefereeCall(_ call:RefereeCall) {
        officialSignalTime = 1.4
        officialSignalIndex = game.ball.y >= 250 ? 0 : 1
        officialDirection = game.attackingTeam
        arcadePlate.removeAllActions()
        arcadePlate.isHidden = false
        arcadePlate.alpha = 1
        let scale:CGFloat = portraitCourt ? 0.68 : 1
        arcadePlate.setScale(scale)
        arcadePlate.fillColor = .black.withAlphaComponent(0.82)
        arcadePlate.strokeColor = .white
        arcadeBanner.fontColor = .white
        arcadeBanner.fontSize = call.rawValue.count > 20 ? 18 : 22
        arcadeBanner.text = call.rawValue
        if reducedMotion {
            arcadePlate.run(.sequence([.wait(forDuration:1.4),.hide()]))
        } else {
            arcadePlate.run(.sequence([.wait(forDuration:1.2),.fadeOut(withDuration:0.20)]))
        }
    }
    private func render() {
        refreshRosterLabels()
        for p in game.players where p.id < playerNodes.count {
            let node = playerNodes[p.id]
            let dunking = !reducedMotion && game.dunkingPlayer == p.id
            let lift = dunking ? game.dunkLift : 0
            let previous = previousPositions.indices.contains(p.id) ? previousPositions[p.id] : p.position
            let distance = CGFloat(p.position.distance(previous))
            let moving = !reducedMotion && !pausedMatch && distance > 0.12 && distance < 40
            if moving { gaitPhases[p.id] = (gaitPhases[p.id] + distance*0.19).truncatingRemainder(dividingBy:2 * .pi) }
            let stride = moving ? sin(gaitPhases[p.id])*4.8 : 0
            let bob = moving ? abs(sin(gaitPhases[p.id]))*1.9 : 0
            let horizontalTravel = portraitCourt ? -CGFloat(p.position.y-previous.y) : CGFloat(p.position.x-previous.x)
            let lean = moving ? max(-0.17,min(0.17,-horizontalTravel*0.025)) : 0
            let visualLift = CGFloat(lift)+bob
            let x = dunking ? game.ball.x : p.position.x
            let y = dunking ? game.ball.y : p.position.y
            node.position = CGPoint(x:CGFloat(x)+(portraitCourt ? visualLift : 0),y:CGFloat(y)+(portraitCourt ? 0 : visualLift))
            node.setScale((portraitCourt ? 1.12 : 1) * (dunking ? 1.10 : 1))
            let spin:CGFloat = !reducedMotion && p.id == game.selected && game.spinning ? CGFloat(1-game.crossoverTime/0.40)*2*CGFloat.pi : 0
            node.zRotation = (portraitCourt ? -.pi/2 : 0) + spin + lean
            leftLegs[p.id].position.y = -18+stride*0.65
            rightLegs[p.id].position.y = -18-stride*0.65
            leftLegs[p.id].zRotation = stride*0.035
            rightLegs[p.id].zRotation = -stride*0.035
            leftShoes[p.id].position.y = -23+stride
            rightShoes[p.id].position.y = -23-stride
            leftShoes[p.id].zRotation = stride*0.04
            rightShoes[p.id].zRotation = -stride*0.04
            let dribbling = !reducedMotion && !pausedMatch && game.possession == p.id
            let preparingShot = dribbling && p.id == game.selected && game.shotMeter != nil
            leftArms[p.id].zRotation = dunking || preparingShot ? -2.45 : -0.32+stride*0.09
            rightArms[p.id].zRotation = dunking || preparingShot ? 2.45 : dribbling ? 0.72+sin(motionPhase*0.7)*0.28 : 0.32-stride*0.09
            if previousPositions.indices.contains(p.id) { previousPositions[p.id] = p.position }
        }
        let p = game.players[game.selected]; selection.position = CGPoint(x:p.position.x,y:p.position.y)
        if displayedSelection != game.selected {
            displayedSelection = game.selected
            selectedName.text = p.name.isEmpty ? "#\(p.number)" : "#\(p.number) \(p.name.split(separator:" ").last.map(String.init) ?? p.name)"
        }
        selectedName.position = portraitCourt ? CGPoint(x:min(905,p.position.x+32),y:min(435,max(65,p.position.y))) : CGPoint(x:min(875,max(65,p.position.x)),y:min(483,max(17,p.position.y+32)))
        selectedName.isHidden = pausedMatch || game.finished
        selectedNameShadow.text = selectedName.text
        selectedNameShadow.position = CGPoint(x:selectedName.position.x+(portraitCourt ? -1.2 : 0),y:selectedName.position.y+(portraitCourt ? 0 : -1.2))
        selectedNameShadow.isHidden = selectedName.isHidden
        // Offset the marker toward the athlete's feet, independent of court orientation.
        selectionPointer.position = CGPoint(x:p.position.x+(portraitCourt ? 45 : 0),y:p.position.y+(portraitCourt ? 0 : 45))
        selectionPointer.isHidden = selectedName.isHidden
        if let handler = game.possession, game.players.indices.contains(handler), handler != game.selected, !pausedMatch, !game.finished {
            let holder = game.players[handler]
            possessionHalo.position = CGPoint(x:holder.position.x,y:holder.position.y)
            possessionHalo.strokeColor = holder.team == .home ? .cyan : .white
            possessionHalo.isHidden = false
        } else { possessionHalo.isHidden = true }
        if previewingPass && !pausedMatch && !game.finished, let from = game.possession, let to = game.passTarget(aim:previewPassAim) {
            let origin = game.players[from].position, target = game.players[to].position
            let clearance = game.passLaneClearance(to:to) ?? 0
            let laneColor: SKColor = clearance >= 45 ? .green : clearance >= 24 ? .yellow : .red
            passTargetRing.strokeColor = laneColor
            passTargetLine.strokeColor = laneColor
            passTargetRing.position = CGPoint(x:target.x,y:target.y); passTargetRing.isHidden = false
            let line = CGMutablePath(); line.move(to:CGPoint(x:origin.x,y:origin.y)); line.addLine(to:CGPoint(x:target.x,y:target.y))
            passTargetLine.path = line; passTargetLine.isHidden = false
        } else { passTargetRing.isHidden = true; passTargetLine.isHidden = true }
        ballShadow.position = CGPoint(x:game.ball.x,y:game.ball.y)
        let height = reducedMotion ? 0 : game.ballHeight
        let bounce = game.possession != nil && !reducedMotion && !pausedMatch && !game.inboundActive && !game.timeoutActive && game.freeThrowsRemaining == 0 ? abs(sin(motionPhase*0.7))*5 : 0
        ballNode.position = CGPoint(x:game.ball.x+(portraitCourt ? height+bounce : 0),y:game.ball.y+(portraitCourt ? 0 : height+bounce))
        ballNode.zRotation = reducedMotion ? 0 : motionPhase*0.35
        ballNode.setScale((portraitCourt ? 1.12 : 1)+CGFloat(height)*0.004)
        selection.strokeColor = game.canSteal ? .green : game.guarding ? .cyan : game.fakeTime > 0 ? .green : game.crossoverTime > 0 ? .cyan : game.selectedHeat.onFire ? .orange : .yellow
        selection.lineWidth = game.selectedHeat.onFire ? 4 : 2.5
        selectionPointer.fillColor = selection.strokeColor
        ballShadow.alpha = reducedMotion ? 1 : max(0.35,1-CGFloat(height)*0.012)
        updateArena()
        let presentation = MatchPresentation(game)
        if presentation.refereeCallSequence > lastPresentation.refereeCallSequence, let call = game.refereeCall, !game.finished {
            showRefereeCall(call)
        }
        for cue in presentation.cues(since:lastPresentation) { audio.play(cue) }
        lastPresentation = presentation
        updateOfficials()
        if game.finished { audio.stopCrowd() }
        let offense = game.attackingTeam == .home
        let hud = HUD(home:game.homeScore,away:game.awayScore,half:game.half,seconds:Int(ceil(game.gameClock)),shot:Int(ceil(game.shotClock)),makes:game.makes,attempts:game.attempts,turnovers:game.turnovers,status:game.status + (p.name.isEmpty ? "" : " • " + p.name),offense:offense,finished:game.finished,paused:pausedMatch, stamina:Int(p.stamina*100),homeFouls:game.homeFouls,awayFouls:game.awayFouls,freeThrows:game.freeThrowsRemaining,ftMade:game.freeThrowsMade,ftAttempts:game.freeThrowsAttempted,steals:game.steals,meter:game.shotMeter,feedback:game.lastShotFeedback,canShoot:game.canShoot,canPass:game.canPass,canDefend:game.canGuard, careerStats:careerStats, requestPass:game.isPlayerLocked && game.possession != game.selected, canCallScreen:game.canCallScreen, canRollPass:game.canRollPass, screenPhase:game.screenPhase, homeTimeouts:game.homeTimeoutsRemaining, timeoutActive:game.timeoutActive, canCallTimeout:!pausedMatch && game.canCallTimeout, broadcastBreak:broadcastBreak,canCrossover:game.canCrossover,closeRangeShot:game.closeRangeShot,canAlleyOop:game.canAlleyOop,prefersSpin:game.prefersSpin,heat:game.selectedHeat.streak,buzzerTeam:game.lastBuzzerPeriod == game.half ? game.lastBuzzerTeam : nil,achievement:game.achievementSnapshot,stealReady:game.canSteal,shotOpenness:game.shotOpenness,canSwitchPlayer:game.canSwitchPlayer,canPumpFake:game.canPumpFake,guarding:game.guarding,shotPoints:game.availableShotPoints,awayTimeouts:game.awayTimeoutsRemaining,opponentTimeoutSeconds:game.opponentTimeoutSecondsRemaining,canIntentionalFoul:game.canIntentionalFoul)
        if hud != lastHUD { lastHUD = hud; onHUD?(hud) }
    }
    func setInput(_ value:Vec) { if !pausedMatch && !game.finished && !game.timeoutActive && !game.inboundActive {game.input = CourtOrientation.worldInput(value,portrait:portraitCourt)} }
    func previewPass(_ aim:Vec? = nil) {
        previewingPass = !pausedMatch && game.canPass
        previewPassAim = aim.map { CourtOrientation.worldInput($0,portrait:portraitCourt) }
    }
    func clearPassPreview() { previewingPass = false; previewPassAim = nil; passTargetRing.isHidden = true; passTargetLine.isHidden = true }
    func pass(aim:Vec? = nil) { clearPassPreview(); if !pausedMatch {game.pass(aim:aim.map { CourtOrientation.worldInput($0,portrait:portraitCourt) }); render()} }
    func callScreen() { if !pausedMatch { _ = game.callScreen(); render() } }
    func passToRoller() { if !pausedMatch { _ = game.passToRoller(); render() } }
    func alleyOop() { if !pausedMatch { _ = game.alleyOop(); render() } }
    func beginShot() { if !pausedMatch { game.beginShot(); render() } }
    func releaseShot(quickTap:Bool = false) { if !pausedMatch { game.releaseShot(quickTap:quickTap); render() } }
    private func clearTransientControls() {
        game.releaseControlInputs()
        clearPassPreview()
    }
    func releaseControls() { clearTransientControls(); render() }
    func cancelShotInput() { game.cancelShot(); render() }
    func pumpFake() { if !pausedMatch { game.cancelShot(); _ = game.pumpFake(); render() } }
    func setSprint(_ value:Bool) { game.sprinting = value && !pausedMatch && !game.finished && !game.timeoutActive && !game.inboundActive }
    func setGuard(_ value:Bool) { game.setGuard(value && !pausedMatch && !game.finished) }
    func toggleGuard() { if !pausedMatch && !game.finished { game.toggleGuard(); render() } }
    var stealReady: Bool { game.canSteal }
    func shoot() { if !pausedMatch {game.shoot(); render()} }
    func defend() { if !pausedMatch {game.defend(); render()} }
    func intentionalFoul() { if !pausedMatch { _ = game.intentionalFoul(); render() } }
    func willSpin(aim:Vec? = nil) -> Bool {
        !pausedMatch && game.willSpin(aim:aim.map { CourtOrientation.worldInput($0,portrait:portraitCourt) })
    }
    func crossover(aim:Vec? = nil) {
        guard !pausedMatch else { return }
        let direction = aim.map { CourtOrientation.worldInput($0,portrait:portraitCourt) }
        _ = game.performDribbleMove(aim:direction)
        render()
    }
    func switchPlayer(aim:Vec? = nil) { if !pausedMatch {game.switchPlayer(aim:aim.map { CourtOrientation.worldInput($0,portrait:portraitCourt) }); render()} }
    func callTimeout() {
        guard !pausedMatch, broadcastBreak == nil, game.callTimeout() else { return }
        pausedMatch = true
        clearTransientControls()
        audio.stop()
        lastTime = 0
        render()
    }
    func togglePause() {
        guard !game.finished else { return }
        if pausedMatch { game.resumeAfterPause() }
        pausedMatch.toggle()
        if !pausedMatch { broadcastBreak = nil }
        if pausedMatch { audio.stop() } else { audio.startCrowd() }
        clearTransientControls()
        lastTime = 0
        render()
    }
    func playerOfGame() -> Game.BoxScoreRow? { game.playerOfGame() }
    func teamTotals(for team:Team) -> PlayerBox { game.teamTotals(for:team) }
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
    func pauseIfActive() {
        if !pausedMatch && !game.finished { togglePause() }
        else { clearTransientControls() }
    }
    func resetMatch() { officialSignalTime = 0; game = Game(seed:UInt64.random(in:1...UInt64.max),halfLength:halfLength,home:home,away:away,homeLineup:homeLineup,awayLineup:awayLineup,lockedPlayer:lockedPlayer,difficulty:difficulty,scenario:scenario); pausedMatch = true; broadcastBreak = "STARTING LINEUPS"; lastTime = 0; previousHomeScore = game.homeScore; previousAwayScore = game.awayScore; arcadeScoring = ArcadeScoring(home:game.homeScore,away:game.awayScore); previousDunks = 0; previousAlleyOops = 0; previousBuzzers = 0; celebratedFinal = false; confettiLayer.removeAllChildren(); scoringEffects.removeAllChildren(); for rail in arenaRails { rail.removeAllActions(); rail.alpha = 0.68 }; motionPhase = 0; gaitPhases = game.players.map { CGFloat($0.id)*0.67 }; for mascot in mascotNodes.values { mascot.removeAllActions(); mascot.setScale(1); mascot.zRotation = 0 }; arcadePlate.removeAllActions(); arcadePlate.alpha = 0; displayedSubstitutionCount = -1; displayedSelection = -1; arenaMessage.removeAction(forKey:"message"); arenaMessage.text = arenaIdleMessage; for section in crowdSections { section.removeAllActions(); section.setScale(1) }; lastPresentation = MatchPresentation(game); previousPositions = game.players.map { $0.position }; audio.stop(); render() }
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
