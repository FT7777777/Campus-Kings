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
    @AppStorage("achievements.cabinet.v1") private var cabinetData = Data()
    @State private var showAchievements = false
    @State private var achievementCategory: AchievementCategory = .match
    private var cabinet: AchievementCabinet { (try? JSONDecoder().decode(AchievementCabinet.self,from:cabinetData)) ?? AchievementCabinet() }
    @State private var rosterSide = 0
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
                    let layout = portrait ? AnyLayout(VStackLayout(alignment:.leading,spacing:12)) : AnyLayout(HStackLayout(alignment:.top,spacing:16))
                    layout {
                        ScrollView {
                            VStack(alignment:.leading,spacing:12) {
                                Text("CAMPUS KINGS").font(.system(size:22,weight:.black,design:.rounded))
                                Text("COLLEGE HOOPS  /  \(league.schools.count) SCHOOLS").font(.caption.bold()).foregroundStyle(.orange)
                                Picker("League",selection:Binding(get:{expandedSelected},set:{selectLeague($0)})) {
                                    Text("Classic 32").tag(false)
                                    Text("National 364").tag(true)
                                }.pickerStyle(.segmented)
                                Text("\(league.conferences.count) conferences • Separate campaign saves").font(.caption2).foregroundStyle(.secondary)
                                teamPanel(home, label:"YOUR TEAM", selection:$settings.homeID)
                                teamPanel(away, label:"OPPONENT", selection:$settings.awayID)
                                Button { playing = true } label: { Label("TIP OFF",systemImage:"basketball.fill").font(.headline.bold()).frame(maxWidth:.infinity).padding(5) }.buttonStyle(.borderedProminent).tint(.orange).disabled(home.id == away.id)
                                Button { seasonMode = true } label: { Label("SEASON MODE",systemImage:"trophy.fill").font(.headline.bold()).frame(maxWidth:.infinity).padding(5) }.buttonStyle(.borderedProminent).tint(.blue)
                                Button { dynastyMode = true } label: { Label("DYNASTY MODE",systemImage:"graduationcap.fill").font(.headline.bold()).frame(maxWidth:.infinity).padding(5) }.buttonStyle(.borderedProminent).tint(.green)
                                Button { careerMode = true } label: { Label("PLAYER CAREER",systemImage:"person.fill").font(.headline.bold()).frame(maxWidth:.infinity).padding(5) }.buttonStyle(.borderedProminent).tint(.purple)
                                Button { editing = true } label: { Label("CUSTOMIZE & SETTINGS",systemImage:"slider.horizontal.3").font(.headline.bold()).frame(maxWidth:.infinity).padding(5) }.buttonStyle(.bordered)
                                Button { showAchievements = true } label: {
                                    Label("ACHIEVEMENTS  \(cabinet.unlocked.count)/\(MatchAchievement.allCases.count)",systemImage:"medal.fill").font(.headline.bold()).frame(maxWidth:.infinity).padding(5)
                                }.buttonStyle(.bordered).tint(.yellow)
                                Text("2.0 development • Testing build").font(.caption2).foregroundStyle(.secondary)
                            }.padding(.vertical,8)
                        }.frame(width:portrait ? geo.size.width-28 : geo.size.width*0.34,height:portrait ? geo.size.height*0.56 : nil)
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
                    }.padding(.horizontal,14)
                }.background(Color(red:0.045,green:0.065,blue:0.10))
            }
        }.preferredColorScheme(.dark)
        .sheet(isPresented:$showAchievements) {
            NavigationStack {
                ScrollView {
                    VStack(alignment:.leading,spacing:8) {
                        Text("\(cabinet.unlocked.count) of \(MatchAchievement.allCases.count) unlocked").font(.title3.bold())
                        ProgressView(value:Double(cabinet.unlocked.count),total:Double(MatchAchievement.allCases.count)).tint(.yellow)
                        Text("Skill badges").font(.headline)
                        ForEach(SkillBadge.allCases) { badge in
                            let tier = badge.tier(in:cabinet.totals)
                            HStack {
                                Image(systemName:"medal.fill").foregroundStyle(tier == nil ? Color.secondary : Color.yellow)
                                Text(badge.rawValue).font(.subheadline.bold())
                                Spacer()
                                Text(tier?.rawValue ?? "Unranked").font(.caption)
                                if let next = badge.nextTarget(in:cabinet.totals) {
                                    Text("\(cabinet.totals[badge.metric])/\(next)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                                }
                            }
                        }
                        Picker("Category",selection:$achievementCategory) {
                            ForEach(AchievementCategory.allCases,id:\.self) { category in Text(category.rawValue).tag(category) }
                        }.pickerStyle(.menu)
                        ForEach(MatchAchievement.allCases.filter { $0.category == achievementCategory }) { achievement in
                            let earned = cabinet.unlocked.contains(achievement)
                            HStack {
                                Image(systemName:earned ? "trophy.fill" : "lock.fill").foregroundStyle(earned ? Color.yellow : Color.secondary).frame(width:32)
                                VStack(alignment:.leading) {
                                    Text(achievement.title).font(.headline)
                                    Text(achievement.requirement).font(.caption).foregroundStyle(.secondary)
                                    if achievement.category == .lifetime, let metric = achievement.metric {
                                        ProgressView(value:Double(min(achievement.target,cabinet.totals[metric])),total:Double(achievement.target)).tint(.yellow)
                                        Text("\(min(achievement.target,cabinet.totals[metric]))/\(achievement.target)").font(.caption2.monospacedDigit())
                                    }
                                }
                                Spacer()
                                if earned { Image(systemName:"checkmark.circle.fill").foregroundStyle(.green) }
                            }.padding(8).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
                        }
                        Text("Match and lifetime trophies count completed played games only. Completion trophies include simulated campaigns. Existing trophies are preserved; lifetime counters start with this update.").font(.caption).foregroundStyle(.secondary)
                    }.padding()
                }.navigationTitle("Trophy cabinet").toolbar { ToolbarItem(placement:.confirmationAction) { Button("Done") { showAchievements = false } } }
            }
        }
        .onAppear {
            if let decoded = try? JSONDecoder().decode(ExhibitionSettings.self,from:stored) { settings = decoded }
            selectLeague(expandedSelected)
        }
        .alert("Custom league could not be loaded",isPresented:Binding(get:{loadError != nil},set:{if !$0 {loadError = nil}})) { Button("OK") {loadError = nil} } message: { Text(loadError ?? "") }
        .onChange(of:settings) { _, newValue in if let encoded = try? JSONEncoder().encode(newValue) { stored = encoded } }
    }
    private func teamPanel(_ school:School,label:String,selection:Binding<String>) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(label).font(.caption2.bold()).foregroundStyle(.secondary)
            SchoolSelectionButton(league:league,selection:Binding(get:{selection.wrappedValue},set:{
                selection.wrappedValue = $0; settings.normalize(in:league)
            }),label:label)
            let starters = school.lineup(overrides:settings.depthCharts[school.id] ?? [:])
            Text("Starting five OVR \(starters.map(\.overall).reduce(0,+)/5)").font(.caption.monospacedDigit()).foregroundStyle(.orange)
        }.padding(8).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:10))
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
    @State private var schoolIndex = 0, playerIndex = 0, tab = 0
    @State private var conference = "", newConference = "", swapID = ""
    @State private var error: String? = nil
    @State private var importing = false, exporting = false, resetting = false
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
