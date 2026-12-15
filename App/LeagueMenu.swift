import SwiftUI
import UniformTypeIdentifiers
import UIKit

extension Color {
    init(teamHex hex: UInt32) { self.init(red:Double((hex >> 16) & 255)/255,green:Double((hex >> 8) & 255)/255,blue:Double(hex & 255)/255) }
}
struct LeagueMenu: View {
    @State private var league = League.generate()
    @AppStorage("custom.league.v1") private var customLeague = Data()
    @AppStorage("custom.league.expanded.v2") private var expandedCustomLeague = Data()
    @AppStorage("league.expanded.selected") private var expandedSelected = false
    private func selectLeague(_ expanded:Bool) {
        expandedSelected = expanded
        let data = expanded ? expandedCustomLeague : customLeague
        league = expanded ? League.generateExpanded() : League.generate()
        if !data.isEmpty {
            do { league = try LeagueArchive.load(data) } catch { loadError = error.localizedDescription }
        }
        settings.normalize(in:league)
    }
    @State private var editing = false
    @State private var loadError: String? = nil
    @AppStorage("exhibition.settings.v1") private var stored = Data()
    @State private var settings = ExhibitionSettings()
    @State private var playing = false
    @State private var seasonMode = false
    @State private var dynastyMode = false
    @State private var careerMode = false
    @State private var arcadeMode = false
    @State private var showingAchievements = false
    @State private var showingRewards = false
    @State private var showingHall = false
    @State private var rosterSide = 0
    @State private var showingPhoneRoster = false
    @State private var profileSchool: School?
    private var home: School { league.school(settings.homeID) ?? league.schools[0] }
    private var away: School { league.school(settings.awayID) ?? league.schools[16] }
    private var rosterSchool: School { rosterSide == 0 ? home : away }
    var body: some View {
        Group {
            if editing {
                LeagueEditor(league:league, settings:$settings, onSave:{ edited in
                    expandedSelected = edited.0.schools.count == 364
                    if expandedSelected { expandedCustomLeague = edited.1 } else { customLeague = edited.1 }
                    league = edited.0; settings.normalize(in:league); editing = false
                }, onExit:{ editing = false })
            } else if arcadeMode {
                ArcadeChallengeMenu(league:league,home:home,away:away,settings:settings) { arcadeMode = false }
            } else if careerMode {
                CareerMenu(league:league, gameSettings:settings) { careerMode = false }
            } else if dynastyMode {
                DynastyMenu(league:league, settings:settings) { dynastyMode = false }
            } else if seasonMode {
                SeasonMenu(league:league, settings:settings) { seasonMode = false }
            } else if playing {
                GameView(home:home,away:away,settings:settings,halfLength:Double(settings.effectiveMinutes*60)) { playing = false }
            } else {
                GeometryReader { geo in
                    let portrait = geo.size.height > geo.size.width
                    HStack(alignment:.top,spacing:16) {
                        ScrollView {
                            VStack(alignment:.leading,spacing:12) {
                                menuHero
                                sectionTitle("PLAY", subtitle:"Choose your path to glory")
                                Button { playing = true } label: {
                                    HStack(spacing:12) {
                                        Image(systemName:"basketball.fill").font(.system(size:30,weight:.bold))
                                        VStack(alignment:.leading,spacing:4) {
                                            Text("TIP OFF").font(.system(.title2,design:.rounded,weight:.black))
                                            Text(home.abbreviation + " vs " + away.abbreviation).font(.subheadline.weight(.semibold))
                                        }
                                        Spacer(minLength:4)
                                        Image(systemName:"arrow.right").font(.headline.bold())
                                    }
                                    .padding(16).frame(maxWidth:.infinity,minHeight:76,alignment:.leading)
                                    .foregroundStyle(Color.black.opacity(0.9))
                                    .background(LinearGradient(colors:[.yellow,.orange],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:20))
                                }.buttonStyle(.plain).disabled(home.id == away.id).opacity(home.id == away.id ? 0.5 : 1)
                                LazyVGrid(columns:menuColumns,spacing:10) {
                                    modeTile("Season","Chase the title",icon:"trophy.fill",color:.blue) { seasonMode = true }
                                    modeTile("Dynasty","Build a legacy",icon:"graduationcap.fill",color:.green) { dynastyMode = true }
                                    modeTile("Career","Become a star",icon:"person.fill",color:.purple) { careerMode = true }
                                    modeTile("Arcade","Quick challenges",icon:"bolt.fill",color:.pink) { arcadeMode = true }
                                }
                                sectionTitle("MATCHUP",subtitle:"Set your teams and league")
                                Picker("League",selection:Binding(get:{expandedSelected},set:{selectLeague($0)})) {
                                    Text("Classic 32").tag(false)
                                    Text("National 364").tag(true)
                                }.pickerStyle(.segmented)
                                Text("\(league.conferences.count) conferences • Separate campaign saves").font(.caption).foregroundStyle(.secondary)
                                teamPanel(home, label:"YOUR TEAM", selection:$settings.homeID)
                                teamPanel(away, label:"OPPONENT", selection:$settings.awayID)
                                sectionTitle("YOUR CLUB",subtitle:"Collect, customize and compete")
                                LazyVGrid(columns:menuColumns,spacing:10) {
                                    modeTile("Achievements","Track milestones",icon:"medal.fill",color:.orange) { showingAchievements = true }
                                    modeTile("Rewards","Unlock cosmetics",icon:"gift.fill",color:.teal) { showingRewards = true }
                                    modeTile("Hall of Champions","Your records",icon:"trophy.fill",color:.indigo) { showingHall = true }
                                    modeTile("Settings","League workshop",icon:"slider.horizontal.3",color:.gray) { editing = true }
                                    if portrait {
                                        modeTile("Team rosters","Manage your five",icon:"list.bullet",color:.cyan) { showingPhoneRoster = true }
                                    }
                                }
                                Text("CAMPUS KINGS  /  DEVELOPMENT BUILD").font(.caption2.weight(.semibold)).tracking(1).foregroundStyle(.secondary).padding(.vertical,8)
                            }.padding(.vertical,8)
                        }.frame(width:portrait ? nil : geo.size.width*0.34)
                        if !portrait { rosterPanel }
                    }.padding(.horizontal,14)
                }.background(LinearGradient(colors:[Color(red:0.07,green:0.11,blue:0.20),Color(red:0.025,green:0.035,blue:0.07)],startPoint:.topLeading,endPoint:.bottomTrailing).ignoresSafeArea())
            }
        }.preferredColorScheme(.dark)
        .sheet(isPresented:$showingAchievements) { GameplayAchievementGallery() }
        .sheet(isPresented:$showingRewards) { CosmeticLocker(settings:$settings) }
        .sheet(isPresented:$showingHall) { HallOfChampionsView() }
        .sheet(isPresented:$showingPhoneRoster) {
            NavigationStack { rosterPanel.padding(.horizontal,12).navigationTitle("Team rosters").toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { showingPhoneRoster = false } } } }
        }
        .sheet(item:$profileSchool) { school in
            SchoolProfileView(school:school,rival:league.featuredRival(for:school.id),
                conferenceStyle:league.conferenceStyle(school.conference))
        }
        .onAppear {
            if let decoded = try? JSONDecoder().decode(ExhibitionSettings.self,from:stored) { settings = decoded }
            selectLeague(expandedSelected)
        }
        .alert("Custom league could not be loaded",isPresented:Binding(get:{loadError != nil},set:{if !$0 {loadError = nil}})) { Button("OK") {loadError = nil} } message: { Text(loadError ?? "") }
        .onChange(of:settings) { _, newValue in if let encoded = try? JSONEncoder().encode(newValue) { stored = encoded } }
    }
    private var menuColumns: [GridItem] {
        [GridItem(.flexible(minimum:0),spacing:10),GridItem(.flexible(minimum:0),spacing:10)]
    }
    private var menuHero: some View {
        ZStack(alignment:.leading) {
            RoundedRectangle(cornerRadius:24)
                .fill(LinearGradient(colors:[Color(red:0.28,green:0.13,blue:0.07),Color(red:0.10,green:0.12,blue:0.24),Color(red:0.06,green:0.08,blue:0.15)],startPoint:.topLeading,endPoint:.bottomTrailing))
            Image(systemName:"basketball.fill")
                .font(.system(size:132,weight:.black))
                .foregroundStyle(.orange.opacity(0.18))
                .rotationEffect(.degrees(-20))
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.trailing)
                .offset(x:22,y:12)
                .accessibilityHidden(true)
            VStack(alignment:.leading,spacing:8) {
                Label("COLLEGE HOOPS",systemImage:"crown.fill")
                    .font(.caption.weight(.heavy)).tracking(2).foregroundStyle(.orange)
                Text("CAMPUS\nKINGS")
                    .font(.system(size:38,weight:.black,design:.rounded))
                    .tracking(-1.5).lineSpacing(-5).foregroundStyle(.white)
                    .fixedSize(horizontal:false,vertical:true)
                Text("Recruit. Compete. Conquer.")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.86))
                HStack(spacing:8) {
                    heroPill("\(league.schools.count) SCHOOLS")
                    heroPill("\(league.conferences.count) CONFERENCES")
                }
            }.padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius:24))
        .overlay(RoundedRectangle(cornerRadius:24).strokeBorder(.orange.opacity(0.3),lineWidth:1))
        .accessibilityElement(children:.combine)
    }
    private func heroPill(_ text:String) -> some View {
        Text(text).font(.system(size:10,weight:.heavy,design:.rounded))
            .lineLimit(1).minimumScaleFactor(0.75)
            .padding(.horizontal,9).padding(.vertical,6)
            .background(.white.opacity(0.09),in:Capsule())
            .foregroundStyle(.white)
    }
    private func sectionTitle(_ title:String,subtitle:String) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(title).font(.system(.headline,design:.rounded,weight:.black)).tracking(1.2)
            Text(subtitle).font(.caption).foregroundStyle(.secondary)
        }.padding(.top,6).accessibilityElement(children:.combine)
    }
    private func modeTile(_ title:String,_ subtitle:String,icon:String,color:Color,action:@escaping ()->Void) -> some View {
        Button(action:action) {
            VStack(alignment:.leading,spacing:7) {
                HStack {
                    Image(systemName:icon)
                        .font(.system(size:22,weight:.bold))
                        .foregroundStyle(color)
                        .frame(width:42,height:42)
                        .background(color.opacity(0.16),in:RoundedRectangle(cornerRadius:13))
                    Spacer(minLength:0)
                    Image(systemName:"arrow.up.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                }
                Text(title).font(.system(.headline,design:.rounded,weight:.heavy))
                    .lineLimit(2).minimumScaleFactor(0.8).foregroundStyle(.white)
                Text(subtitle).font(.caption).foregroundStyle(.white.opacity(0.72))
                    .lineLimit(2)
                Spacer(minLength:0)
            }
            .padding(12).frame(maxWidth:.infinity,minHeight:128,alignment:.topLeading)
            .background(LinearGradient(colors:[color.opacity(0.17),.white.opacity(0.045)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:18))
            .overlay(RoundedRectangle(cornerRadius:18).strokeBorder(color.opacity(0.28),lineWidth:1))
            .contentShape(RoundedRectangle(cornerRadius:18))
        }.buttonStyle(.plain).accessibilityElement(children:.combine)
    }
    private var rosterPanel: some View {
        VStack(alignment:.leading,spacing:8) {
                            Picker("Roster",selection:$rosterSide) { Text("Your roster").tag(0); Text("Opponent roster").tag(1) }.pickerStyle(.segmented)
                            Text(rosterSchool.fullName).font(.title3.bold()).lineLimit(1)
                            Text("Depth order by position. Tap a backup to promote them.").font(.caption).foregroundStyle(.secondary)
                            rosterHeader
                            ScrollView {
                                LazyVStack(spacing:4) {
                                    ForEach(Position.allCases, id: \.self) { position in
                                        let chart = rosterSchool.depthChart(overrides:settings.depthCharts[rosterSchool.id] ?? [:])
                                        ForEach(Array((chart[position] ?? []).enumerated()), id: \.element.id) { entry in
                                            rosterRow(entry.element,school:rosterSchool,rank:entry.offset + 1)
                                        }
                                    }
                                }
                            }
                        }.padding(.vertical,8).frame(maxWidth:.infinity)
    }
    private func teamPanel(_ school:School,label:String,selection:Binding<String>) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(label).font(.caption2.bold()).foregroundStyle(.secondary)
            SchoolSelectionButton(league:league,selection:Binding(get:{selection.wrappedValue},set:{
                selection.wrappedValue = $0; settings.normalize(in:league)
            }),label:label)
            let starters = school.lineup(overrides:settings.depthCharts[school.id] ?? [:])
            Button { profileSchool = school } label: {
                Label(school.identity.mascotSymbol + " School profile",systemImage:"info.circle")
                    .font(.caption.bold()).frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
            }.buttonStyle(.plain)
            Text("Starting five OVR \(starters.map(\.overall).reduce(0,+)/5)").font(.caption.monospacedDigit()).foregroundStyle(.orange)
        }.padding(12)
            .background(LinearGradient(colors:[Color(teamHex:school.primary).opacity(0.22),Color.white.opacity(0.045)],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:16))
            .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(Color(teamHex:school.secondary).opacity(0.35),lineWidth:1))
    }
    private var rosterHeader: some View {
        HStack(spacing:4) {
            Text("PLAYER").frame(maxWidth:.infinity,alignment:.leading)
            Text("POS").frame(width:28); Text("YR").frame(width:24); Text("OVR").frame(width:32); Text("POT").frame(width:30); Text("LINEUP").frame(width:65)
        }.font(.system(size:9,weight:.bold)).foregroundStyle(.secondary).padding(.horizontal,6)
    }
    private func rosterRow(_ player:Prospect,school:School,rank:Int) -> some View {
        let starting = rank == 1
        return HStack(spacing:4) {
            VStack(alignment:.leading,spacing:2) {
                Text("#\(player.number) \(player.name)").font(.system(size:12,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.65)
                Text("\(player.heightLabel)  •  SHO \(player.shooting)  SPD \(player.speed)  DEF \(player.defense)").font(.system(size:9,design:.monospaced)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.65)
            }.frame(maxWidth:.infinity,alignment:.leading)
            Text(player.position.rawValue).frame(width:28); Text(player.year.rawValue).frame(width:24)
            Text("\(player.overall)").foregroundStyle(.orange).frame(width:32); Text("\(player.potential)").frame(width:30)
            Button(starting ? "STARTER" : "DEPTH \(rank) ↑") { settings.depthCharts[school.id,default:[:]][player.position.rawValue] = player.id }
                .font(.system(size:9,weight:.bold)).frame(width:65,height:30).background(starting ? Color.green.opacity(0.23) : Color.white.opacity(0.08),in:RoundedRectangle(cornerRadius:5)).foregroundStyle(starting ? Color.green : Color.white).disabled(starting).buttonStyle(.plain)
        }.font(.system(size:11,design:.monospaced)).padding(.horizontal,6).padding(.vertical,4).background(.white.opacity(0.045),in:RoundedRectangle(cornerRadius:5))
    }
}

private struct LeagueDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw LeagueValidationError.invalid("Not a league file.") }; self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents:data) }
}
private struct LeagueEditor: View {
    @State private var draft: League
    @Binding var settings: ExhibitionSettings
    let onSave: ((League,Data)) -> Void
    let onExit: () -> Void
    @State private var schoolIndex = 0
    @State private var playerIndex = 0
    @State private var tab = 0
    @State private var conference = ""
    @State private var newConference = ""
    @State private var swapID = ""
    @State private var error: String? = nil
    @State private var importing = false
    @State private var exporting = false
    @State private var resetting = false
    @State private var document: LeagueDocument? = nil
    init(league:League, settings:Binding<ExhibitionSettings>,onSave:@escaping ((League,Data))->Void,onExit:@escaping ()->Void) {
        _draft = State(initialValue:league); _settings = settings; self.onSave = onSave; self.onExit = onExit
    }
    var body: some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Button("Cancel league edits",action:onExit).buttonStyle(.bordered)
                Spacer(); Text("LEAGUE WORKSHOP").font(.headline.bold()); Spacer()
                Button("Save league") { perform { onSave((draft,try LeagueArchive(league:draft).encode())) } }.buttonStyle(.borderedProminent).tint(.orange)
            }
            Picker("Editor",selection:$tab) { Text("School").tag(0); Text("Roster").tag(1); Text("Conferences").tag(2); Text("Settings & files").tag(3) }.pickerStyle(.segmented)
            if tab < 2 {
                SchoolSelectionButton(league:draft,selection:schoolSelection,label:"Edit school")
                .onChange(of:schoolIndex) { _,_ in playerIndex = 0 }
            }
            ScrollView {
                VStack(alignment:.leading,spacing:12) {
                    switch tab {
                    case 0: schoolFields
                    case 1: rosterFields
                    case 2: conferenceFields
                    default: settingsFields
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(8)
            }
            Text("League changes apply to exhibition and new saves. Settings apply immediately. Existing saves keep their own league.").font(.caption2).foregroundStyle(.secondary)
        }.padding(12).background(Color(red:0.045,green:0.065,blue:0.10))
        .onAppear { resetSelection() }
        .alert("League workshop",isPresented:Binding(get:{error != nil},set:{if !$0 {error = nil}})) { Button("OK") { error = nil } } message: { Text(error ?? "") }
        .confirmationDialog("Restore fictional league? Unsaved edits will be discarded.",isPresented:$resetting,titleVisibility:.visible) { Button("Restore defaults",role:.destructive) { draft = draft.schools.count == 364 ? League.generateExpanded() : League.generate(); resetSelection() } }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.json]) { result in
            perform {
                let url = try result.get(); let access = url.startAccessingSecurityScopedResource(); defer { if access { url.stopAccessingSecurityScopedResource() } }
                if let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize, size > LeagueArchive.maximumBytes { throw LeagueValidationError.invalid("League file exceeds 8 MB.") }
                draft = try LeagueArchive.load(Data(contentsOf:url)); resetSelection()
            }
        }
        .fileExporter(isPresented:$exporting,document:document,contentType:.json,defaultFilename:"CampusKings-League") { result in perform { _ = try result.get() } }
    }
    private var schoolSelection: Binding<String> {
        Binding(get:{draft.schools[schoolIndex].id},set:{ id in
            if let i = draft.schools.firstIndex(where:{$0.id == id}) { schoolIndex = i; playerIndex = 0 }
        })
    }
    private var schoolFields: some View {
        let school = $draft.schools[schoolIndex]
        return VStack(alignment:.leading,spacing:10) {
            TextField("University name",text:school.name).textFieldStyle(.roundedBorder)
            TextField("Mascot",text:school.mascot).textFieldStyle(.roundedBorder)
            TextField("Abbreviation",text:school.abbreviation).textFieldStyle(.roundedBorder)
            Stepper("Prestige: \(school.wrappedValue.prestige)/5",value:school.prestige,in:1...5)
            colorField("Primary uniform",value:school.primary)
            colorField("Secondary uniform",value:school.secondary)
            Text("Conference: \(school.wrappedValue.conference)").foregroundStyle(.secondary)
        }
    }
    private func colorField(_ name:String,value:Binding<UInt32>)->some View {
        HStack {
            RoundedRectangle(cornerRadius:5).fill(Color(teamHex:value.wrappedValue)).frame(width:36,height:26)
            Text(name); Spacer()
            ColorPicker("Choose color",selection:Binding(get:{Color(teamHex:value.wrappedValue)},set:{ color in
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
                if UIColor(color).getRed(&r,green:&g,blue:&b,alpha:&a) {
                    func channel(_ x:CGFloat)->UInt32 { UInt32((min(1,max(0,x))*255).rounded()) }
                    value.wrappedValue = (channel(r) << 16) | (channel(g) << 8) | channel(b)
                }
            }),supportsOpacity:false).labelsHidden()
            Text(String(format:"#%06X",value.wrappedValue)).font(.caption.monospaced())
            Menu("Palette") { ForEach([UInt32(0x2259BC),0xB52D47,0x217749,0x7848B0,0xD4A532,0x111111,0xF5F0E5],id:\.self) { hex in Button(String(format:"#%06X",hex)) { value.wrappedValue = hex } } }
        }
    }
    private var rosterFields: some View {
        let roster = $draft.schools[schoolIndex].roster
        let index = min(playerIndex,roster.wrappedValue.count-1)
        let player = roster[index]
        return VStack(alignment:.leading,spacing:10) {
            Picker("Player",selection:$playerIndex) { ForEach(roster.wrappedValue.indices,id:\.self) { i in Text("#\(roster.wrappedValue[i].number) \(roster.wrappedValue[i].name)").tag(i) } }.pickerStyle(.menu)
            TextField("Player name",text:player.name).textFieldStyle(.roundedBorder)
            HStack { Picker("Position",selection:player.position) { ForEach(Position.allCases,id:\.self) { Text($0.rawValue).tag($0) } }; Picker("Year",selection:player.year) { ForEach(ClassYear.allCases,id:\.self) { Text($0.rawValue).tag($0) } } }
            Stepper("Jersey #\(player.wrappedValue.number)",value:player.number,in:0...99)
            Stepper("Height: \(player.wrappedValue.heightLabel)",value:player.height,in:65...90)
            Stepper("Shooting: \(player.wrappedValue.shooting)",value:player.shooting,in:35...99)
            Stepper("Speed: \(player.wrappedValue.speed)",value:player.speed,in:35...99)
            Stepper("Defense: \(player.wrappedValue.defense)",value:player.defense,in:35...99)
            Stepper("Potential: \(player.wrappedValue.potential)",value:player.potential,in:35...99)
            Text("Overall: \(player.wrappedValue.overall)").foregroundStyle(.orange)
        }
    }
    private var conferenceFields: some View {
        VStack(alignment:.leading,spacing:10) {
            Picker("Conference",selection:$conference) { ForEach(draft.conferences,id:\.self) { Text($0).tag($0) } }
            TextField("New conference name",text:$newConference).textFieldStyle(.roundedBorder)
            Button("Rename conference") { perform { try draft.renameConference(conference,to:newConference); conference = newConference } }.buttonStyle(.bordered)
            Divider()
            SchoolSelectionButton(league:draft,selection:schoolSelection,label:"First school")
            SchoolSelectionButton(league:draft,selection:$swapID,label:"Swap with")
            Button("Swap conference memberships") { perform { try draft.swapConferences(draft.schools[schoolIndex].id,swapID) } }.buttonStyle(.bordered)
            Text("\(draft.conferences.count) conferences. Swapping keeps conference sizes and schedules balanced.").font(.caption)
        }
    }
    private var settingsFields: some View {
        VStack(alignment:.leading,spacing:10) {
            Picker("Played game difficulty",selection:Binding(get:{settings.difficulty ?? .standard},set:{settings.difficulty = $0})) { ForEach(Difficulty.allCases,id:\.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
            Picker("Court appearance",selection:Binding(get:{settings.courtStyle ?? .classic},set:{settings.courtStyle = $0})) { ForEach(CourtStyle.allCases,id:\.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.menu)
            Picker("Exhibition half length",selection:Binding(get:{settings.effectiveMinutes},set:{settings.exhibitionMinutes = $0})) { ForEach([2,5,10,20],id:\.self) { Text("\($0) min").tag($0) } }.pickerStyle(.segmented)
            Toggle("Sound effects",isOn:Binding(get:{settings.soundEffects ?? true},set:{settings.soundEffects = $0}))
            Toggle("Crowd ambience",isOn:Binding(get:{settings.crowdAudio ?? true},set:{settings.crowdAudio = $0}))
            Toggle("Haptic feedback",isOn:Binding(get:{settings.haptics ?? true},set:{settings.haptics = $0}))
            Toggle("Left-handed controls",isOn:Binding(get:{settings.leftHanded ?? false},set:{settings.leftHanded = $0}))
            if UIDevice.current.userInterfaceIdiom == .phone {
                Text("ONE-HANDED CONTROLS").font(.caption.bold()).foregroundStyle(.secondary)
                Picker("Thumb sensitivity",selection:Binding(get:{settings.thumbSensitivity ?? .balanced},set:{settings.thumbSensitivity = $0})) {
                    ForEach(ThumbSensitivity.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
                Text("Precision requires more thumb travel; Responsive needs less.").font(.caption).foregroundStyle(.secondary)
                Toggle("Tap for quick shots",isOn:Binding(get:{settings.quickTapShooting ?? true},set:{settings.quickTapShooting = $0}))
                Toggle("Higher contrast controls",isOn:Binding(get:{settings.strongerControlContrast ?? false},set:{settings.strongerControlContrast = $0}))
            }
            Toggle("Reduce match animation",isOn:Binding(get:{settings.reducedMotion ?? false},set:{settings.reducedMotion = $0}))
            Divider()
            Button("Import league JSON") { importing = true }.buttonStyle(.bordered)
            Button("Export league JSON") { perform { document = LeagueDocument(data:try LeagueArchive(league:draft).encode()); exporting = true } }.buttonStyle(.bordered)
            Button("Restore fictional league",role:.destructive) { resetting = true }.buttonStyle(.bordered)
        }
    }
    private func resetSelection() { schoolIndex = 0; playerIndex = 0; conference = draft.conferences.first ?? ""; newConference = conference; swapID = draft.schools[1].id }
    private func perform(_ operation:() throws -> Void) { do { try operation() } catch let failure { error = failure.localizedDescription } }
}

struct SchoolSelectionButton: View {
    let league: League
    @Binding var selection: String
    let label: String
    @State private var showing = false
    @State private var query = ""
    @State private var conference = ""
    private var filtered: [School] {
        let term = query.trimmingCharacters(in:.whitespacesAndNewlines)
        return league.schools.filter { school in
            (conference.isEmpty || school.conference == conference) &&
            (term.isEmpty || [school.name,school.mascot,school.abbreviation,school.conference].contains {
                $0.localizedCaseInsensitiveContains(term)
            })
        }
    }
    var body: some View {
        Button {
            query = ""; conference = ""; showing = true
        } label: {
            HStack {
                VStack(alignment:.leading,spacing:2) {
                    Text(league.school(selection)?.fullName ?? label).font(.subheadline.bold()).lineLimit(1)
                    Text(league.school(selection)?.conference ?? "Select a university").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength:4)
                Image(systemName:"magnifyingglass")
            }.frame(maxWidth:.infinity,alignment:.leading)
        }.buttonStyle(.bordered)
        .sheet(isPresented:$showing) {
            NavigationStack {
                VStack(spacing:6) {
                    Picker("Conference",selection:$conference) {
                        Text("All conferences").tag("")
                        ForEach(league.conferences,id:\.self) { Text($0).tag($0) }
                    }.pickerStyle(.menu)
                    TextField("Search universities",text:$query).textFieldStyle(.roundedBorder).padding(.horizontal)
                    let schools = filtered
                    Text("\(schools.count) schools").font(.caption).foregroundStyle(.secondary)
                    List(schools) { school in
                        Button {
                            selection = school.id; showing = false
                        } label: {
                            HStack {
                                Text(school.abbreviation).font(.caption.bold()).frame(width:44,height:32)
                                    .background(Color(teamHex:school.primary),in:RoundedRectangle(cornerRadius:5))
                                    .foregroundStyle(.white)
                                VStack(alignment:.leading) {
                                    Text(school.fullName).font(.subheadline.bold())
                                    Text("\(school.conference) • \(school.prestige)★ prestige").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if school.id == selection { Image(systemName:"checkmark").foregroundStyle(.orange) }
                            }
                        }.buttonStyle(.plain)
                    }
                }.navigationTitle(label).navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Cancel") { showing = false } } }
            }.preferredColorScheme(.dark)
        }
    }
}


private struct SchoolProfileView: View {
    let school: School
    let rival: School?
    let conferenceStyle: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let info = school.identity
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    VStack(spacing:8) {
                        Text(info.mascotSymbol).font(.system(size:72)).accessibilityHidden(true)
                        Text(school.fullName).font(.title.bold()).multilineTextAlignment(.center)
                        Text("EST. \(info.founded) • \(school.prestige) / 5 prestige")
                    }.padding(20).frame(maxWidth:.infinity)
                    .background(Color(teamHex:school.primary),in:RoundedRectangle(cornerRadius:20))
                    .overlay(RoundedRectangle(cornerRadius:20).strokeBorder(Color(teamHex:school.secondary),lineWidth:4))
                    Text("CONFERENCE").font(.headline).foregroundStyle(.mint)
                    Text(school.conference).font(.title3.bold())
                    Text(conferenceStyle).foregroundStyle(.secondary)
                    Text("HOME ARENA").font(.headline).foregroundStyle(.orange)
                    Text(info.arena).font(.title3.bold())
                    Text("\(info.capacity.formatted()) seats")
                    SchoolReportCard(school:school)
                    Text("CAMPUS TRADITION").font(.headline).foregroundStyle(.mint)
                    Text(info.tradition)
                    if let rival {
                        Text("FEATURED CONFERENCE RIVAL").font(.headline).foregroundStyle(.pink)
                        Text(rival.identity.mascotSymbol + " " + rival.fullName)
                    }
                    Text("Fictional backstory. Earned championships and records are tracked separately.")
                        .font(.caption).foregroundStyle(.secondary)
                }.padding(20).frame(maxWidth:560).frame(maxWidth:.infinity)
            }.navigationTitle("School profile").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } } }
        }.preferredColorScheme(.dark)
    }
}


struct SchoolReportCard: View {
    let school: School
    var body: some View {
        VStack(alignment:.leading,spacing:8) {
            Label("SCHOOL REPORT CARD",systemImage:"graduationcap.fill")
                .font(.headline.bold()).foregroundStyle(.mint)
            ForEach(school.reportCard) { grade in
                HStack(spacing:8) {
                    Text(grade.category.rawValue).font(.subheadline).frame(maxWidth:.infinity,alignment:.leading)
                    Text(grade.letter).font(.headline.monospacedDigit()).frame(width:42)
                        .foregroundStyle(grade.score >= 90 ? Color.green : grade.score >= 80 ? Color.cyan : grade.score >= 70 ? Color.yellow : Color.orange)
                }.padding(8).background(Color.white.opacity(0.07),in:RoundedRectangle(cornerRadius:8))
                    .accessibilityElement(children:.combine)
            }
            Text("Fictional grades influence prospect interest. Basketball-related grades can change with program prestige.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}


private struct ArcadeChallengeMenu: View {
    let league: League
    let home: School
    let away: School
    let settings: ExhibitionSettings
    let onExit: () -> Void
    @AppStorage("arcade.challenge.badges.v1") private var earned = ""
    @AppStorage("arcade.challenge.medals.v1") private var medalData = Data()
    @State private var difficulty: Difficulty = .standard
    @State private var active: ArcadeChallenge?
    @State private var result: String?
    @State private var passed = false
    private var book: ArcadeMedalBook {
        var value = (try? JSONDecoder().decode(ArcadeMedalBook.self,from:medalData)) ?? ArcadeMedalBook()
        value.importLegacy(Set(earned.split(separator:",").map(String.init)))
        return value
    }
    private var matchSettings: ExhibitionSettings {
        var value = settings; value.difficulty = difficulty; return value
    }
    private func medalColor(_ medal:ArcadeMedal?) -> Color {
        switch medal {
        case .gold: return .yellow
        case .silver: return Color(white:0.8)
        case .bronze: return Color(red:0.85,green:0.5,blue:0.24)
        case nil: return .pink
        }
    }
    private func opponent(_ challenge:ArcadeChallenge) -> School {
        if challenge == .rivalry, let rival = league.featuredRival(for:home.id) { return rival }
        return away.id != home.id ? away : league.schools.first { $0.id != home.id } ?? away
    }
    private func finish(_ challenge:ArcadeChallenge,homeScore:Int,awayScore:Int,box:RecordedGameBox) {
        passed = challenge.completed(home:homeScore,away:awayScore,box:box)
        result = "\(challenge.title) • \(homeScore)–\(awayScore) • \(challenge.progress(home:homeScore,away:awayScore,box:box))"
        if passed {
            var updated = book
            let medal = updated.award(challenge,difficulty:difficulty,home:homeScore,away:awayScore,box:box)
            if let data = try? JSONEncoder().encode(updated) { medalData = data }
            if let medal { result = (result ?? challenge.title) + " • \(medal.title) medal earned!" }
        }
    }
    var body: some View {
        Group {
            if let challenge = active {
                GameView(home:home,away:opponent(challenge),settings:matchSettings,halfLength:Double(challenge.halfSeconds),
                    stage:challenge.stage,onBoxFinish:{ h,a,box in
                        finish(challenge,homeScore:h,awayScore:a,box:box)
                    },challengeObjective:challenge.objective,scenario:challenge.scenario,arcadeChallenge:challenge) { active = nil }
                .id(challenge.id)
            } else {
                ScrollView {
                    VStack(alignment:.leading,spacing:14) {
                        Button("Main menu",action:onExit).buttonStyle(.bordered)
                        Label("ARCADE CHALLENGES",systemImage:"bolt.fill").font(.largeTitle.bold()).foregroundStyle(.pink)
                        Text("\(home.fullName) • \(book.best.count)/\(ArcadeChallenge.allCases.count) challenges").font(.headline)
                        ProgressView(value:Double(book.medalPoints),total:Double(ArcadeChallenge.allCases.count*3)).tint(.yellow)
                        Text("\(book.medalPoints)/\(ArcadeChallenge.allCases.count*3) medal points").font(.caption.bold()).foregroundStyle(.yellow)
                        Picker("Difficulty",selection:$difficulty) {
                            ForEach(Difficulty.allCases,id:\.rawValue) { level in
                                Text(level.rawValue + " • " + ArcadeMedal(difficulty:level).title).tag(level)
                            }
                        }.pickerStyle(.menu)
                        Text("Short, replayable matches. Your dynasty and career are unaffected.").font(.caption).foregroundStyle(.secondary)
                        if let result {
                            Label(result,systemImage:passed ? "checkmark.seal.fill" : "arrow.clockwise")
                                .font(.subheadline.bold()).foregroundStyle(passed ? Color.green : Color.orange)
                        }
                        ForEach(ArcadeChallenge.allCases) { challenge in
                            Button {
                                result = nil; active = challenge
                            } label: {
                                HStack(spacing:12) {
                                    Image(systemName:book.best[challenge.id] == nil ? "bolt.circle.fill" : "medal.fill")
                                        .font(.title2).foregroundStyle(medalColor(book.best[challenge.id]))
                                    VStack(alignment:.leading,spacing:5) {
                                        Text(challenge.title).font(.headline)
                                        if let medal = book.best[challenge.id] { Text(medal.title + " medal").font(.caption.bold()).foregroundStyle(medalColor(medal)) }
                                        Text(challenge.objective).font(.subheadline)
                                        Text("vs \(opponent(challenge).name) • \(challenge.durationLabel)")
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName:"play.fill").foregroundStyle(.cyan)
                                }.padding(12).frame(maxWidth:.infinity,alignment:.leading)
                                    .background(Color.white.opacity(0.08),in:RoundedRectangle(cornerRadius:12))
                            }.buttonStyle(.plain).disabled(opponent(challenge).id == home.id)
                        }
                    }.padding(16).frame(maxWidth:650).frame(maxWidth:.infinity)
                }
            }
        }.background(Color(red:0.045,green:0.065,blue:0.10)).preferredColorScheme(.dark)
    }
}


private struct GameplayAchievementGallery: View {
    @AppStorage("gameplay.achievements.v1") private var stored = Data()
    @AppStorage("campaign.achievements.v1") private var campaignData = Data()
    private var campaignBook: CampaignAchievementBook { (try? JSONDecoder().decode(CampaignAchievementBook.self,from:campaignData)) ?? CampaignAchievementBook() }
    @Environment(\.dismiss) private var dismiss
    private var book: GameplayAchievementBook {
        (try? JSONDecoder().decode(GameplayAchievementBook.self,from:stored)) ?? GameplayAchievementBook()
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    Text("Gameplay • \(book.unlockedCount)/\(GameplayAchievement.allCases.count) unlocked").font(.title2.bold()).foregroundStyle(.yellow)
                    ProgressView(value:Double(book.unlockedCount),total:Double(GameplayAchievement.allCases.count)).tint(.yellow)
                    Text("Best single-match team performances across played game modes. Scenario starting points and simulated games do not count.").font(.caption).foregroundStyle(.secondary)
                    ForEach(GameplayAchievement.allCases) { a in
                        let progress = book.progress(a)
                        HStack(spacing:12) {
                            Image(systemName:progress == a.target ? "medal.fill" : "lock.fill")
                                .font(.title2).foregroundStyle(progress == a.target ? Color.yellow : Color.gray)
                            VStack(alignment:.leading,spacing:4) {
                                Text(a.title).font(.headline)
                                Text("\(a.metric) • \(progress)/\(a.target)").font(.caption)
                                ProgressView(value:Double(progress),total:Double(a.target)).tint(.orange)
                            }
                        }.padding(10).frame(maxWidth:.infinity,alignment:.leading)
                            .background(Color.white.opacity(0.07),in:RoundedRectangle(cornerRadius:10))
                    }
                    Text("Campaigns • \(campaignBook.unlockedCount)/\(CampaignAchievement.allCases.count) unlocked").font(.title2.bold()).foregroundStyle(.yellow).padding(.top,8)
                    Text("Includes simulated campaign results. Best progress persists across saves.").font(.caption).foregroundStyle(.secondary)
                    ForEach(["Season & tournaments","Dynasty","Player Career"],id:\.self) { category in
                        Text(category).font(.headline).foregroundStyle(.orange)
                        ForEach(CampaignAchievement.allCases.filter { $0.category == category }) { a in
                            let progress = campaignBook.progress(a)
                            HStack(spacing:12) {
                                Image(systemName:progress == a.target ? "medal.fill" : "lock.fill")
                                    .font(.title2).foregroundStyle(progress == a.target ? Color.yellow : Color.gray)
                                VStack(alignment:.leading,spacing:4) {
                                    Text(a.title).font(.headline)
                                    Text("\(a.detail) • \(progress)/\(a.target)").font(.caption)
                                    ProgressView(value:Double(progress),total:Double(a.target)).tint(.orange)
                                }
                            }.padding(10).frame(maxWidth:.infinity,alignment:.leading)
                                .background(Color.white.opacity(0.07),in:RoundedRectangle(cornerRadius:10))
                        }
                    }
                }.padding(16).frame(maxWidth:620).frame(maxWidth:.infinity)
            }.navigationTitle("Achievements").toolbar {
                ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } }
            }
        }.preferredColorScheme(.dark)
    }
}


/// One shared local campaign collection, separate from campaign save data.
enum CampaignAwards {
    static let key = "campaign.achievements.v1"
    static func observe(_ values:[CampaignAchievement:Int]) -> String? {
        var book = (try? JSONDecoder().decode(CampaignAchievementBook.self,from:UserDefaults.standard.data(forKey:key) ?? Data())) ?? CampaignAchievementBook()
        let old = book
        let notices = book.observe(values)
        if old != book, let data = try? JSONEncoder().encode(book) { UserDefaults.standard.set(data,forKey:key) }
        guard let first = notices.first else { return nil }
        return first + (notices.count > 1 ? " +\(notices.count-1) more" : "")
    }
}
struct CampaignAwardNotice: ViewModifier {
    @Binding var notice: String?
    func body(content:Content) -> some View {
        content.overlay(alignment:.top) {
            if let notice {
                Label(notice,systemImage:"trophy.fill").font(.caption.bold())
                    .foregroundStyle(.yellow).padding(10)
                    .background(.black.opacity(0.93),in:RoundedRectangle(cornerRadius:10))
                    .padding(8).allowsHitTesting(false)
            }
        }.task(id:notice) {
            guard notice != nil else { return }
            try? await Task.sleep(nanoseconds:3_000_000_000)
            if !Task.isCancelled { notice = nil }
        }
    }
}


struct CosmeticCollection {
    let gameplay: GameplayAchievementBook
    let campaign: CampaignAchievementBook
    let medals: ArcadeMedalBook
    static func read() -> Self {
        let defaults = UserDefaults.standard
        let decoder = JSONDecoder()
        let gameplay = (try? decoder.decode(GameplayAchievementBook.self,from:defaults.data(forKey:"gameplay.achievements.v1") ?? Data())) ?? GameplayAchievementBook()
        let campaign = (try? decoder.decode(CampaignAchievementBook.self,from:defaults.data(forKey:"campaign.achievements.v1") ?? Data())) ?? CampaignAchievementBook()
        var medals = (try? decoder.decode(ArcadeMedalBook.self,from:defaults.data(forKey:"arcade.challenge.medals.v1") ?? Data())) ?? ArcadeMedalBook()
        medals.importLegacy(Set((defaults.string(forKey:"arcade.challenge.badges.v1") ?? "").split(separator:",").map(String.init)))
        return Self(gameplay:gameplay,campaign:campaign,medals:medals)
    }
    func unlocked(_ reward:CosmeticReward) -> Bool { reward.unlocked(gameplay:gameplay,campaign:campaign,medals:medals) }
}
private struct CosmeticLocker: View {
    @Binding var settings: ExhibitionSettings
    @Environment(\.dismiss) private var dismiss
    private let collection = CosmeticCollection.read()
    private func selection(_ category:String) -> Binding<CosmeticReward?> {
        switch category {
        case "Basketballs": return $settings.ballReward
        case "Court themes": return $settings.courtReward
        default: return $settings.uniformReward
        }
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    Text("\(CosmeticReward.allCases.filter { collection.unlocked($0) }.count)/\(CosmeticReward.allCases.count) rewards unlocked").font(.title2.bold()).foregroundStyle(.yellow)
                    Text("Earn cosmetics by playing. No purchases, rating bonuses or competitive advantages.").font(.caption).foregroundStyle(.secondary)
                    ForEach(["Basketballs","Court themes","Alternate uniforms"],id:\.self) { category in
                        let selected = selection(category)
                        Text(category).font(.headline)
                        Button {
                            selected.wrappedValue = nil
                        } label: {
                            Label("Default school appearance",systemImage:selected.wrappedValue == nil ? "checkmark.circle.fill" : "circle")
                        }.buttonStyle(.bordered)
                        ForEach(CosmeticReward.allCases.filter { $0.category == category }) { reward in
                            let available = collection.unlocked(reward)
                            Button {
                                selected.wrappedValue = reward
                            } label: {
                                HStack(spacing:12) {
                                    RoundedRectangle(cornerRadius:8).fill(Color(teamHex:reward.color))
                                        .frame(width:44,height:44)
                                        .overlay(Image(systemName:category == "Basketballs" ? "basketball.fill" : category == "Court themes" ? "rectangle" : "tshirt.fill").foregroundStyle(.white))
                                    VStack(alignment:.leading,spacing:4) {
                                        Text(reward.title).font(.headline)
                                        Text(reward.requirement).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName:!available ? "lock.fill" : selected.wrappedValue == reward ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(available ? Color.green : Color.gray)
                                }.padding(10).frame(maxWidth:.infinity,alignment:.leading)
                                    .background(Color.white.opacity(0.07),in:RoundedRectangle(cornerRadius:10))
                            }.buttonStyle(.plain).disabled(!available)
                        }
                    }
                }.padding(16).frame(maxWidth:620).frame(maxWidth:.infinity)
            }.navigationTitle("Rewards Locker").toolbar {
                ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } }
            }
        }.preferredColorScheme(.dark)
    }
}


private struct HallOfChampionsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lifetime.matches.v1") private var stored = Data()
    private var record: LifetimeMatchRecord {
        (try? JSONDecoder().decode(LifetimeMatchRecord.self,from:stored)) ?? LifetimeMatchRecord()
    }
    private let collection = CosmeticCollection.read()
    private func stat(_ name:String,_ value:Int) -> some View {
        VStack(alignment:.leading,spacing:5) {
            Text(name).font(.caption).foregroundStyle(.secondary)
            Text(value.formatted()).font(.title2.bold().monospacedDigit()).foregroundStyle(.white)
        }.frame(maxWidth:.infinity,alignment:.leading).padding(12)
            .background(Color.white.opacity(0.08),in:RoundedRectangle(cornerRadius:10))
    }
    private func milestone(_ name:String,_ value:Int,_ target:Int) -> some View {
        VStack(alignment:.leading,spacing:5) {
            HStack {
                Label(name,systemImage:value >= target ? "trophy.fill" : "lock.fill")
                    .font(.subheadline.bold()).foregroundStyle(value >= target ? Color.yellow : Color.primary)
                Spacer()
                Text("\(min(value,target))/\(target)").font(.caption.monospacedDigit())
            }
            ProgressView(value:Double(min(value,target)),total:Double(target)).tint(.yellow)
        }.padding(10).background(Color.white.opacity(0.07),in:RoundedRectangle(cornerRadius:10))
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    Label("HALL OF CHAMPIONS",systemImage:"trophy.fill").font(.title.bold()).foregroundStyle(.yellow)
                    Text("Your completed, played matches from this update onward. Simulations, abandoned games and preloaded scenario points are excluded.").font(.caption).foregroundStyle(.secondary)
                    LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:8) {
                        stat("Games",record.games); stat("Wins",record.wins)
                        stat("Losses",record.losses); stat("Ties",record.ties)
                        stat("Points",record.stats.points); stat("Best match points",record.bestPoints)
                        stat("Assists",record.stats.assists); stat("Rebounds",record.stats.rebounds)
                        stat("Steals",record.stats.steals); stat("Dunks",record.dunks)
                        stat("Alley-oops",record.lobs); stat("Buzzer beaters",record.buzzers)
                    }
                    Text("LIFETIME MILESTONES").font(.headline)
                    milestone("Seasoned Veteran",record.games,25)
                    milestone("Century of Games",record.games,100)
                    milestone("Winning Machine",record.wins,50)
                    milestone("Scoring Legend",record.stats.points,1000)
                    milestone("High Flyer",record.dunks,100)
                    Text("COLLECTION COMPLETION").font(.headline)
                    milestone("Gameplay Master",collection.gameplay.unlockedCount,GameplayAchievement.allCases.count)
                    milestone("Campaign Legend",collection.campaign.unlockedCount,CampaignAchievement.allCases.count)
                    milestone("Arcade Perfection",collection.medals.medalPoints,ArcadeChallenge.allCases.count*3)
                    milestone("Complete Locker",CosmeticReward.allCases.filter { collection.unlocked($0) }.count,CosmeticReward.allCases.count)
                }.padding(16).frame(maxWidth:620).frame(maxWidth:.infinity)
            }.navigationTitle("Hall of Champions").toolbar {
                ToolbarItem(placement:.confirmationAction) { Button("Done") { dismiss() } }
            }
        }.preferredColorScheme(.dark)
    }
}
