# Campus Kings — 1.0.0 RC 1 (development build)

Native offline single-player basketball for iPhone and iPad, using SwiftUI and SpriteKit. Fictional schools and generated players. Continues version 0.9; all four modes remain available.

## 1.2 development — expanded universe foundation
- Experimental `League.generateExpanded(seed:)` creates 364 fictional schools, 32 conferences and 4,368 players. The original 32 schools and their seeded rosters are preserved exactly.
- New schools use stable IDs, unique generated player identities, 12-player rosters and varied prestige. Added two regression tests for structure, determinism, coding and legacy isolation.
- Expanded season core now supports 26 weekly rounds (4,732 games), all 32 conference championships, a 68-team national field with four play-ins, and expanded season save validation. Existing 32-school scheduling and save rules remain unchanged. The expanded format is now selectable in the app; native UI and regression validation remain pending. Native CI is pending.

- Expanded dynasty core supports 2,184 recruits per year, recruiting from all 32 conferences, up to 363 opposing programs in the transfer portal, scholarship limits, annual roster replenishment and compatible save loading. Offseason candidate selection uses a linear best-program scan; portal calculations reuse team records. Two expanded dynasty regression tests cover generation, season completion and offseason progression. Native CI remains pending.

## GitHub releases
Every push to the main branch triggers a separate source-code development prerelease, tagged by the full commit SHA (`dev-<commit>`). Release notes include the change summary, exact revision and validation link. Prereleases do not require a successful macOS build and are not marked as stable or App Store-ready. GitHub provides ZIP and tar.gz source archives. Stable versioned releases are reserved for explicitly verified milestones; no signed iOS app is included.

- Expanded player career core now offers up to 24 schools, diversifies scholarship choices by prestige and conference, regenerates all 364 schools' rosters between years, and preserves athlete identity and league alignment. Expanded career save limits and two regression tests added. App-level expanded league selection is now implemented.

- App integration: choose Classic 32 or National 364 from the main menu. Each format has independent custom league and season/dynasty/career saves. Searchable school selectors, recruiting name/region search and star filtering, and version-2 expanded JSON archives added. Classic archive version and save keys retained. One expanded archive/realignment regression test added. Native UI validation is pending.

## 1.3 development — advanced recruiting
- Scouted prospects reveal a deterministic priority: playing time, prestige, proximity or development. Schedule official campus visits for 30 recruiting points after scouting and offering a scholarship, with at most three visits per home week. Visits resolve after the game, granting a 6–24 point interest boost based on the outcome and priority fit. Pending visits cancel when an offer is withdrawn; no refund. New fields are optional for legacy saves. Two regression tests added. Each recruit now has a competing program with deterministic interest that increases during the season. The signing threshold accounts for rival interest. Scouted, offered prospects can make binding early commitments from week 8 with sufficient interest and positional scholarship capacity. Early commitments reserve scholarships, cannot be withdrawn, and are processed before incoming transfers. The competition model now tracks three rival programs per recruit, with deterministic interest and a signing threshold based on the strongest competitor. AI early commitments and independently simulated school bidding remain future features. Two additional regression tests added.

- Regional recruiting pipelines gain two levels per signed freshman (maximum five), decay one level per offseason and provide two interest points per level. National signing-class rankings are computed from actual incoming freshmen, weighted by stars and overall, excluding transfers and walk-ons. Includes a signing-class dashboard, historical program rank and two regression tests. New save fields are optional for backward compatibility.

- Fictional high-school per-game stats are deterministic and based on position and ratings. Initial scouting (10 points) shows rating ranges; a full evaluation (20 additional points) reveals exact ratings. Three competing programs are displayed for scouted or offered recruits. Their strongest interest affects signing thresholds. Two regression tests cover competition identity, save/load and scouting evaluation. These are simplified simulated averages and rival pressure, not a simulated high-school league or live AI negotiations.

## 1.4 development — coaching careers
- Dynasty coaching contracts now begin with three seasons, fictional annual salaries tied to program prestige, regular-season win targets, and national-tournament expectations for prestigious schools. Annual reviews update coach reputation (0–100) and job security (secure, under review, hot seat). Contract expirations grant three-year extensions to secure coaches and one-year interim extensions otherwise. Coach dashboard and historical reviews added. New save fields are optional. The coaching carousel generates up to eight offers from struggling schools based on coach reputation and school prestige. Accept during the next preseason before recruiting or playing a game. Moves preserve league rosters, history and coach reputation, reset program-specific pipelines, generate a new recruiting board and begin a new three-season contract. The previous school remains in the simulated league. Actual dismissals, AI coach identities and assistant coaches are not implemented yet. Two regression tests added.

- Two coaching carousel regression tests cover accepting offers, preserving the universe and save round-tripping, and offer expiry when the season starts.

## Run on a Mac
1. Extract the archive and open `CampusKings.xcodeproj` in Xcode with an iOS 17+ simulator runtime.
2. Select the CampusKings scheme, choose a simulator and press Cmd+R. Use landscape orientation.
3. For a physical device, choose your Apple development team under Signing & Capabilities and replace the placeholder bundle identifier with a unique identifier.

## New in 1.0.0 RC 1
- Season, dynasty and career save loading validates roster integrity, schedule results, round progression and tournament brackets before showing the campaign. Invalid career saves now require explicit deletion; encoding failures no longer replace the in-memory state in season or career mode. Existing JSON storage keys are retained. Validation is not a backup or recovery feature.
- Career mode inherits the global presentation and difficulty settings while retaining its own player-locked lineup. Dynasty simulation now uses selected depth charts, matching played games where player IDs are valid.
- Both Debug and Release unsigned simulator builds are included in the GitHub workflow. The workflow has not been run on GitHub.
- Version 1.0.0, build 10, is a release candidate, not an App Store-ready release. The bundle identifier is still a placeholder and there is no signed IPA.

## New in 0.9 — Presentation and branding
- Campus Kings is the app display name, Xcode target and shared scheme. The original placeholder bundle identifier and local storage keys are unchanged for prototype save compatibility; choose a unique identifier before distribution.
- New original crown-and-basketball app icon, detailed jerseys and shoes, walking animation, ball seams, dribble bounce, shot/pass/rebound height, shadows, staggered hardwood and endline school branding. Ball height and animation are cosmetic and do not alter simulation outcomes.
- Five bundled original synthesized WAV files: scoring, whistle, period/final horn, turnover cue and looping crowd-like noise. Sound and haptics respond to score/foul/period/turnover transitions. Crowd stops when paused, finished or leaving a match. This is placeholder procedural audio, not a recorded arena crowd.
- Separate sound, crowd, haptic, left-handed control and reduced-animation settings. Reduced animation also respects iOS Reduce Motion at match creation. Left-handed mode swaps movement and action button groups. Action and pause controls use larger touch targets; control state resets on pause and app backgrounding. VoiceOver labels and an accessible shoot action are present, but the real-time court and movement are not fully VoiceOver playable.
- GitHub Actions workflow runs Swift core tests and an unsigned simulator build on a macOS runner after pushes, pull requests or manual dispatch. The workflow is included but has not been executed on GitHub. No repository has been created or updated by this package.
- Validation: 45 Swift package tests passed on Linux, including five presentation tests for event transitions, shot-height bounds, legacy settings and settings persistence. Swift files parsed and Xcode project plist passed lint. No native iOS compilation, audio playback, haptics or touch-device test was possible in this environment.

## GitHub setup
Create an empty repository named `CampusKings`, then upload the extracted project contents (including the hidden `.github` directory) or push via Git. Keep it private if you do not intend to share the source. The bundled CI workflow verifies the core and compiles the app for a generic iOS simulator; it does not sign, install, run UI tests or publish an App Store release.

## New in 0.8 — League Workshop
- Customize any of the 32 school slots: name, mascot, abbreviation, prestige, primary and secondary uniform colors. Edit player name, number, position, class, height, shooting, speed, defense and potential. Colors use a native color picker and preset palette.
- Rename the four conferences and swap school memberships while maintaining eight teams in each. The schedule engine still requires this fixed structure; adding/removing schools and arbitrary conference sizes are not supported.
- Import/export versioned JSON league files using the iOS Files picker. The validator enforces the original school IDs, 4x8 structure, unique abbreviations, 5–12 players per school, all five positions, globally unique non-reserved player IDs, jersey numbers unique per school and bounded ratings, heights, prestige and colors. Files over 2 MB are rejected. Imported edits are staged until Save league; Cancel league edits discards the draft. Restore fictional league is also staged. Export includes the current draft, not dynasty history or game settings.
- Saved custom league applies to exhibition and new season, dynasty and career saves. Existing seasons and careers retain their embedded league; game settings and applicable depth chart overrides remain global. Career annual roster generation preserves school identities and conference memberships but regenerates athletes other than the user.
- Settings: Rookie/Standard/Expert changes opponent shooting and defense by ±9 percentage points (bounded) and speed by ±9% in played matches across all four modes; simulated games are unchanged. Four court appearances (classic maple, light maple, dark hardwood and team-colored paint), and exhibition halves of 2, 5, 10 or 20 minutes. Settings save immediately even if league editing is canceled. Season/dynasty half lengths retain their own controls; career stays at two minutes.
- Validation: 40 Swift package tests passed on Linux, including five new customization tests, archive round trip, invalid data rejection, custom conference postseason, old settings decoding, difficulty effects and career identity preservation. All Swift files parsed and Xcode project plist passed lint. Native iOS compilation, document picker, color picker and touch interaction remain untested on an Apple device.

## New in 0.7 — Transfer Portal and NIL
- Open the offseason portal after the national championship, before advancing the dynasty year. Up to one eligible, dissatisfied player per opposing school appears (up to 31 candidates). Seniors are ineligible. Review each candidate’s source, class, position, overall, interest and target; offer or withdraw a scholarship.
- Returning players have a happiness estimate from team results, prestige, projected starter/reserve role and ambition. Below 55% is transfer risk. A one-time meeting costs 10 recruiting points and adds 15 happiness points. NIL pledges increase happiness or recruit/transfer interest by half the amount in thousands of fictional dollars.
- Annual NIL budget is $80K plus $40K per prestige star ($120K–$280K). Pledge $0–$60K per player in $10K increments across returning players, freshmen and transfers; lowering a pledge releases the reserved budget. No real money, payments or transactions. Pledges are reservations, not actual payouts, and reset yearly.
- Transfer and freshman offers share the conservative 13-player scholarship limit calculated from returning players. Incoming transfers resolve before freshmen; departing players only move if another school has capacity. Transfers retain their IDs, development and advancing class; jersey numbers are reassigned. Walk-ons still cover roster gaps. Transfers and NIL activity appear in dynasty history.
- Portal candidates not signed by the user stay with their original team; the model does not simulate a full AI-to-AI market. Playing time is projected from the default depth chart, not tracked minutes. No real-world eligibility, multi-year contracts or live bidding. The UI requires opening the portal before advancing; the underlying engine still supports advancing without it for legacy workflows.
- Older dynasty saves decode with empty market state. Active portal offers, meetings and pledges autosave in the existing local dynasty slot. Other modes are unchanged.
- Validation: 35 Swift package tests passed on Linux, including six successive portal offseasons, legacy JSON migration, deterministic saves, incoming transfers, retention and budget limits. All Swift files parsed; Xcode project plist passed lint. Native iOS build and UI tests still require Xcode.

## New in 0.6 — Player Career Mode
- Create a prospect with a name, five possible positions, height and a shooting, speed or defense specialty. Three initial workouts can improve ratings before choosing among up to 12 scholarship offers based on rating and school prestige.
- Commit to a fictional school and play or simulate four college seasons. Each college round replenishes one workout (bank up to three); annual progression adds two points to each rating, capped at 99. Training directly updates the athlete in the season roster and match engine.
- In playable career matches, control only the created athlete. Teammates move, shoot and pass under AI control; CALL requests the ball from a teammate and PASS gives it away. SWITCH is disabled. Non-user free throws resolve automatically. The individual HUD reports points, rebounds, assists and steals.
- Career game logs store actual individual game statistics or explicitly labeled estimated simulation statistics. Points, rebounds, assists, steals, turnovers, fouls, field goals and free throws are tracked in played games. The hub shows career totals, XP and milestone achievements. Results cannot be recorded twice. Career saves are separate from existing modes and update after management actions and completed matches.
- This first career prototype starts the user every game (no bench/playing-time competition); school offer fit is informational. High school is a training and scholarship screen, not a playable high school season. Other rosters regenerate annually in career mode rather than retaining year-to-year teammate histories. Career matches use two-minute halves; simulated box scores are simplified and XP is informational. There is no mid-match save or pro career.

## New in 0.5 — Dynasty Mode
- Select any of the 32 schools and coach across seasons with no fixed season limit. Play or simulate games using the existing season engine. Dynasty uses its own local save slot, independent of exhibition and season mode.
- 192 generated recruits per year, with one to five stars, positions, regions, potential, and a rival school. Spend 10 points to scout and reveal ratings/target interest, or 20 to contact and increase interest. Each round replenishes 100 points; contact caps at 200 per recruit. Filter by position and recruiting targets.
- Scholarship offers are limited to 13 minus returning players and outstanding offers. Withdraw offers to free slots. At the offseason, offered players sign if interest meets their rival-based threshold and roster position coverage permits. AI schools fill available roster spots from the remaining recruits, weighted by prestige, region, rival preference and positional need. Walk-ons ensure five-position coverage and at least 12 players per school.
- Seniors graduate; returning players advance a class and gain ratings up to potential. School prestige changes with results. Coach history stores season records, champions, graduates, signings, misses and walk-ons. New seasons generate new recruit IDs and schedules with updated rosters.
- Dynasty dashboard includes schedule, recruiting, roster, career history and national Top 25. Automatically saves completed matches and management actions. Recruiting competition is threshold-based, not a live bidding simulation; all commitments resolve in the offseason. Walk-ons occupy roster slots in the simplified scholarship model. Existing exhibition depth-chart overrides may apply to matching dynasty player IDs; invalid overrides fall back to the best eligible starter.

## New in 0.4
- Season mode: select any of the 32 schools and play or simulate the 2026–27 season.
- Each school has 26 regular-season games (12 nonconference, 14 conference), 13 home and 13 away. All 416 league games are scheduled, with every school playing once per week.
- Play your scheduled game in the existing 5-on-5 engine or simulate the whole week; simulate to season end if desired. Final scores are recorded once, with away-game scores mapped correctly; other games are simulated when advancing. Abandoning a match does not count as a result.
- Simulation uses starting-lineup shooting and defense ratings, home advantage in regular season, randomized tempo and performance, and resolves ties. Seeded results reproduce after loading a save.
- Conference standings, overall records, points scored/allowed per game, schedule/results and national Top 25. Rankings blend preseason strength, winning percentage and opponent winning percentage. Conference seeding uses conference wins, overall win percentage, then team ID.
- Four eight-team conference tournaments; 16-team national single-elimination tournament with four automatic bids and twelve ranking-based at-large bids. Fixed bracket progression and championship results. All 459 games are recorded in a complete season.
- Local JSON save stores the season, league, results, seed and progress. One save slot; new season requires confirmation. Save completed played matches immediately; resume the season from the last completed game/round, not from an in-progress game.
- Played season halves selectable at 2, 5, 10 or 20 minutes (default 10); exhibition now also supports these lengths in 0.8. In the court engine the user controls the first team even for scheduled away games. Court branding and home/away visuals do not yet reflect actual season venue.

## Controls
Select PLAYER CAREER, DYNASTY MODE, SEASON MODE or choose exhibition teams. Drag joystick to move; hold RUN to sprint; aim and tap PASS. Hold SHOOT and release at the green marker. On defense tap SWITCH or STEAL. Shoot free throws; opponent free throws resolve automatically. Pause to resume or leave. Season matches cannot be rematched after a final result. Edit starter overrides in exhibition before entering season mode.

## Verification
`swift test --jobs 4`: 50 tests passed on Linux Swift 6.2.1 (11 game, 4 league, 5 season, 5 dynasty, 5 career, 5 portal, 5 customization, 5 presentation, 5 release validation). Swift source syntax parsing and Xcode project plist validation passed. Native iOS compilation, signing, device layout, sound, haptics, touch controls and local persistence on device remain unverified. Run the included GitHub workflow or Xcode on a Mac.

## Limitations
Simplified scoring simulation and ranking/selection system. Played shorter games and full-length simulated games have different scoring distributions; team points-per-game averages are raw and not normalized. Individual career statistics are available; full league-wide player season statistics, substitutions, foul-outs, authentic arenas, full AI-to-AI transfers, multiyear NIL contracts and final production-quality art remain unimplemented. Tournaments are scaled to the current fictional league size. Local saves are not cloud synced. The save slot is prototype storage; no migration guarantee across future versions. No mid-match save.

## Release gates (before 1.0 final)
Verify the native iOS build on macOS, test on iPhone and iPad, fix compilation/UI issues, balance gameplay and simulations, test save upgrades, and prepare signing and release metadata. Do not treat this prototype as App Store ready until those checks pass.

## Manual smoke-test checklist
- Install and launch the Debug and Release simulator builds; check iPhone and iPad landscape, then repeat on physical devices.
- Play a full match in each mode; verify simultaneous joystick/action inputs, free throws, pause, interruption, rematch and exactly-once final score recording.
- Toggle sound, crowd, haptics, left-handed mode and Reduce Motion, including in career games.
- Create and resume all three campaign types after killing/relaunching the app; verify an upgrade from 0.9 with the same signing and bundle identifier. Test malformed saves only with disposable test data.
- Test custom league import/export, color picker, and conference realignment.
- Balance manual vs simulated results and test frame rate/thermal/battery behavior on older supported devices.
- Before distribution: select signing team and unique bundle identifier; review name availability, privacy disclosures, required-reason APIs, app metadata and accessibility; archive and test with TestFlight.
