# Campus Kings

<img src="App/Assets.xcassets/AppIcon.appiconset/Icon.png" alt="Campus Kings app icon" width="100" align="right">

**Recruit. Compete. Conquer.**

Campus Kings is a native, offline, single-player college basketball game for iPhone. Take control of a fictional program, recruit the next generation of stars and chase a national championship in colorful, top-down 5-on-5 arcade basketball. Build a dynasty or experience college hoops through the eyes of your own athlete.

[![Core validation](https://github.com/FT7777777/Campus-Kings/actions/workflows/validate.yml/badge.svg?branch=main)](https://github.com/FT7777777/Campus-Kings/actions/workflows/validate.yml)
[![Native iPhone validation](https://github.com/FT7777777/Campus-Kings/actions/workflows/iphone-compile.yml/badge.svg?branch=main)](https://github.com/FT7777777/Campus-Kings/actions/workflows/iphone-compile.yml)
[![Development releases](https://github.com/FT7777777/Campus-Kings/actions/workflows/release.yml/badge.svg?branch=main)](https://github.com/FT7777777/Campus-Kings/releases)
![Platform](https://img.shields.io/badge/platform-iOS%2017%2B-blue)
![Swift](https://img.shields.io/badge/Swift-SwiftUI%20%2B%20SpriteKit-orange)

[Development releases](https://github.com/FT7777777/Campus-Kings/releases) · [Build status](https://github.com/FT7777777/Campus-Kings/actions) · [iOS readiness](docs/IOS-TESTFLIGHT.md) · [Privacy draft](docs/PRIVACY.md)

> **In active development.** The features below describe the current source, not a verified production build. GitHub releases are unsigned source snapshots, not installable iOS apps. Native build validation and physical-device testing remain required before distribution.

## Screenshots

<p align="center">
  <a href="https://github.com/FT7777777/Campus-Kings/releases/download/dev-bc338e9e1617324e1f9dda175b7486435d0c59b2/iphone-gameplay.png"><img src="https://github.com/FT7777777/Campus-Kings/releases/download/dev-bc338e9e1617324e1f9dda175b7486435d0c59b2/iphone-gameplay.png" alt="Actual iPhone simulator full-screen gameplay with transparent controls" width="280"></a>
  <a href="https://github.com/FT7777777/Campus-Kings/releases/download/dev-bc338e9e1617324e1f9dda175b7486435d0c59b2/iphone-launch.png"><img src="https://github.com/FT7777777/Campus-Kings/releases/download/dev-bc338e9e1617324e1f9dda175b7486435d0c59b2/iphone-launch.png" alt="Actual iPhone simulator main menu" width="280"></a>
</p>

*Actual simulator captures from the [validated development revision](https://github.com/FT7777777/Campus-Kings/releases/tag/dev-bc338e9e1617324e1f9dda175b7486435d0c59b2), not concept art. Newer animation and arena effects are not shown in these images.*

## The college basketball universe

| | Classic | National |
| --- | ---: | ---: |
| Fictional schools | 32 | 364 |
| Conferences | 4 | 32 |
| Generated players at league creation | 384 | 4,368 |
| Regular-season games per school | 26 | 26 |
| National tournament field | 16 | 68 |
| Annual dynasty recruits | 192 | 2,184 |

National mode includes 32 conference tournaments, automatic and at-large national bids, four play-in games and a single-elimination championship. Both league formats have independent campaign saves.

Schools feature distinct colors, school-colored vector sports crests, fictional traditions, arena branding, featured rivals and academic/campus report cards. All schools, players and league identities are fictional.

## Game modes

| Mode | Experience |
| --- | --- |
| **Exhibition** | Pick any two schools and jump into an arcade match. |
| **Season** | Play or simulate a full season, chase rankings and win tournaments. |
| **Dynasty** | Manage scholarships, recruit, develop rosters, hire staff, change coaching jobs and build a multiyear legacy. |
| **Player Career** | Create a prospect, choose a college, improve attributes with training and XP, and play through graduation. Open **Year-by-year stats** to compare college seasons, including games played and simulated and per-game points, rebounds and assists, plus each season’s highest-scoring game. Filter the game log by year and show only the games you played or only those you simulated. Sort by points, rebounds, assists, steals, turnovers, or closest score without changing those filters. Filter to wins or losses, or search by opponent name, without losing the chosen year or game source. At large accessibility text sizes, score and stats stack below the opponent. |
| **Arcade Challenges** | Complete 11 short-match or late-game objectives and earn bronze, silver and gold medals. |

## Gameplay

- Top-down 5-on-5 basketball with timed shooting, sprinting, passing, stealing, crossovers, spin moves and pump fakes. The dribble button previews CROSS or SPIN using the swipe direction and available stamina. Pausing or leaving the game cancels held input without shooting.
- Layups, dunks, team-mode alley-oops, hot streaks, buzzer-beaters and colorful scoring reactions.
- Fouls, free throws, shot clocks, timeouts, substitutions and coaching playbooks. Shooting fouls are charged to the defender who actually contests the shot, not a nearby defender who bit on a pump fake.
- School-colored courts, high-resolution maple textures, original vector mascot artwork, animated crowds, crowd audio, haptics and championship celebrations.
- Rookie, Standard and Expert difficulty; left-handed controls and reduced-motion settings.

## Presentation and controls

- iPhone-only, portrait orientation and edge-to-edge vertical court.
- Transparent scores and translucent controls.
- One-handed, left- or right-handed layout.
- Thumb-relative joystick with dead zone and automatic sprinting, tap or timed shooting, directional passing and moves.

The current source includes illustrated player uniforms, distance-based running animations, dribbling and shooting poses, dunk animations and a rotating basketball. School branding includes hardwood textures, painted lanes, custom crests and team-colored arena ribbons. Scoring triggers floating point indicators, localized basket effects and crowd celebrations. Reduced-motion settings limit animated effects.

iPhone controls now use fixed offense/defense positions: tap SHOOT for a normal attempt, hold and release at green for timing, swipe down to cancel, and use the separate FAKE button. Drag the joystick from its touch point to move; drag farther to sprint. The latest visual and control changes require native gameplay and physical-device verification.

## Build your program

- National, positional and regional prospect rankings; scouting, evaluation, official campus visits and regional pipelines.
- Competing schools, early commitments, scholarship management, signing classes and recruiting news.
- School grades covering academics, campus life, facilities, fan support and development, among other categories.
- Fictional NIL budgets, transfer portal, player retention, coaching contracts and assistant staff.
- Player progression, injuries, redshirts, Hall of Fame, retired jerseys and historical dynasty records.

## League Center

Explore conference standings, home/away records, winning streaks, Top 25 poll movement, team statistics, player leaderboards, tournament projections, scoring races and school rivalry history.

**Campus Wire** generates fictional news from your saved results: upsets, close games, tournament advancement, championships, injuries and recruiting commitments. Recorded player box scores are distinguished from estimated simulated scoring.

## Achievements and rewards

- **47 achievements:** 23 gameplay and 24 campaign milestones.
- **33 arcade medal tiers:** bronze, silver and gold for 11 challenges.
- **11 earnable cosmetics:** alternate basketballs, courts and uniforms.
- Live milestone notifications, achievement gallery, Rewards Locker and Hall of Champions lifetime match statistics.

Rewards are cosmetic, with no purchases or competitive stat bonuses.

## Run locally

Requirements: a Mac with Xcode and an iOS 17 or later simulator runtime.

1. Clone this repository or download a development source archive.
2. Open `CampusKings.xcodeproj` in Xcode.
3. Select the **CampusKings** scheme and an iPhone simulator.
4. Build and run with **Cmd+R**.

Season, Dynasty and Player Career use full-width tabbed campaign panels on narrow screens. Simulator validation has succeeded on earlier revisions; physical-device usability and performance remain unverified. For physical-device signing, TestFlight and distribution, follow the [iOS readiness checklist](docs/IOS-TESTFLIGHT.md).

## Developer guide

| Path | Purpose |
| --- | --- |
| `App/` | SwiftUI menus, SpriteKit court, audio and app resources |
| `Core/` | Swift game engine, league, season, dynasty and career models |
| `Tests/` | Swift package regression tests |
| `.github/workflows/` | Automated validation and development prereleases |
| `docs/` | Readiness, privacy and development documentation |

Run the platform-independent core tests from the repository root:

```sh
swift test --jobs 4
```

On main, the core validation workflow runs Swift tests and syntax checks; the separate native iPhone workflow builds unsigned device and simulator apps and verifies a running exhibition. The native workflow tests on Apple Silicon and Intel Mac runners. Manually dispatched validation can use alternate macOS images. Native screenshots are published to the matching development release and separate screenshot artifact when available. Check both workflows for the exact candidate revision before distributing.

## Development and releases

Every push to `main` automatically publishes a separate source prerelease tagged `dev-<commit>`. These snapshots do not imply a passing build, signed app or stable release.

### Validation milestones

| Check | Verified result |
| --- | --- |
| Core regression suite | [Passed on the shooting-foul attribution source snapshot](https://github.com/FT7777777/Campus-Kings/actions/runs/50242443616) |
| Native device and simulator builds | [Intel and Apple Silicon passed on the same snapshot](https://github.com/FT7777777/Campus-Kings/actions/runs/50242443573) |
| Live exhibition smoke test | Both runners advanced the game clock and captured distinct portrait screenshots on that snapshot |
| Physical-device testing / TestFlight / App Store | Not yet completed |

### Development priorities

- Refine athlete artwork, fluid animation, arcade responsiveness and arena presentation.
- Verify edge-to-edge iPhone gameplay and transparent HUD on real devices.
- Verify regular-season home/away venues, expand distinctive school identities, neutral venues, tournaments and dynasty presentation.
- Maintain gameplay balance, save compatibility, native build reliability and release readiness.

The original detailed development notes are preserved in [repository history](https://github.com/FT7777777/Campus-Kings/blob/abda27352500f3e33a60bf9b2472e8e14c5f265c/README.md). Future changes can be followed in [release notes](https://github.com/FT7777777/Campus-Kings/releases) and [commit history](https://github.com/FT7777777/Campus-Kings/commits/main/).

## Project status and limitations

Campus Kings is a fictional simulation, not affiliated with any real school, conference or athletic organization. Arena and mascot art are original procedural/vector designs, with shared mascot-family artwork recolored for schools; regular-season court branding follows the scheduled host in the current source; postseason rounds use five fictional neutral-site venue profiles, with distinct colors and shared tournament branding. These new venue and matchday screens require native verification. Simulated and played statistics have different distributions. Saves are local, not cloud-synced; there is no mid-match save. App Store readiness, signing, real-device layout and performance have not been established.

See [development and testing notes](docs/DEVELOPMENT.md) for additional details.

### One-handed control preferences

Choose Precision, Balanced or Responsive thumb travel, enable stronger control contrast, and choose whether tapping SHOOT attempts a quick shot or pump fakes. Optional haptic feedback signals the timed-release window. Existing settings keep their defaults; physical-device comfort and haptics still need verification.

### Portrait HUD refinement

The iPhone keeps a full-bleed arena, with a compact transparent scoreboard, 44-point pause and timeout targets, additional baseline clearance, and smaller scoring notifications. The primary action stays above scrollable lineups and coaching details in the pause panel. Visual verification requires fresh simulator screenshots.

The portrait control cluster adapts the joystick diameter to the available screen width without shrinking action buttons below 44 points. A compact stamina bar and fixed-height shot feedback region keep the thumb controls stable while gameplay status changes.

One-thumb arcade refinements: tap GUARD to toggle assisted defensive positioning, with manual joystick override and automatic cancellation on possession changes or pauses. STEAL readiness has optional haptic feedback; the shot button gives HOLD, RELEASE! and LATE cues from the same timing model used to score releases. Hot streak count is visible on the HUD and interrupted dribble gestures clear their preview.

Arcade feedback now includes 2PT/3PT/FT shot previews, position- and rating-sensitive steal chances, green steal-ready player outlines even with guard enabled, and optional haptics for successful steals and made baskets. Opponent shooting no longer overwrites the player's release feedback.

Offensive controls highlight available roll passes and alley-oops, show screen setup progress, and preview passing-lane clearance using green, yellow and red. Starting a fresh shot clears stale release feedback.
