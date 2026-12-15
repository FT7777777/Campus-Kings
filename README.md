# Campus Kings

<img src="App/Assets.xcassets/AppIcon.appiconset/Icon.png" alt="Campus Kings app icon" width="100" align="right">

**Recruit. Compete. Conquer.**

Campus Kings is a native, offline, single-player college basketball game for iPhone and iPad. Take control of a fictional program, build a dynasty or develop your own college athlete in colorful, top-down 2D arcade basketball.

[![Core validation](https://github.com/FT7777777/Campus-Kings/actions/workflows/validate.yml/badge.svg?branch=main)](https://github.com/FT7777777/Campus-Kings/actions/workflows/validate.yml)
[![Native iPhone validation](https://github.com/FT7777777/Campus-Kings/actions/workflows/iphone-compile.yml/badge.svg?branch=main)](https://github.com/FT7777777/Campus-Kings/actions/workflows/iphone-compile.yml)
[![Development releases](https://github.com/FT7777777/Campus-Kings/actions/workflows/release.yml/badge.svg?branch=main)](https://github.com/FT7777777/Campus-Kings/releases)
![Platform](https://img.shields.io/badge/platform-iOS%2017%2B-blue)
![Swift](https://img.shields.io/badge/Swift-SwiftUI%20%2B%20SpriteKit-orange)

[Development releases](https://github.com/FT7777777/Campus-Kings/releases) · [Build status](https://github.com/FT7777777/Campus-Kings/actions) · [iOS readiness](docs/IOS-TESTFLIGHT.md) · [Privacy draft](docs/PRIVACY.md)

> **In active development.** The features below describe the current source, not a verified production build. GitHub releases are unsigned source snapshots, not installable iOS apps. Native build validation and physical-device testing remain required before distribution.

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

Schools feature distinct colors, mascot symbols, fictional traditions, arena branding, featured rivals and academic/campus report cards. All schools, players and league identities are fictional.

## Game modes

| Mode | Experience |
| --- | --- |
| **Exhibition** | Pick any two schools and jump into an arcade match. |
| **Season** | Play or simulate a full season, chase rankings and win tournaments. |
| **Dynasty** | Manage scholarships, recruit, develop rosters, hire staff, change coaching jobs and build a multiyear legacy. |
| **Player Career** | Create a prospect, choose a college, improve attributes with training and XP, and play through graduation. |
| **Arcade Challenges** | Complete 11 short-match or late-game objectives and earn bronze, silver and gold medals. |

## Gameplay

- Top-down 5-on-5 basketball with timed shooting, sprinting, passing, stealing, crossovers, spin moves and pump fakes.
- Layups, dunks, team-mode alley-oops, hot streaks, buzzer-beaters and colorful scoring reactions.
- Fouls, free throws, shot clocks, timeouts, substitutions and coaching playbooks.
- School-colored courts, procedural mascots, crowd audio, haptics and championship celebrations.
- Rookie, Standard and Expert difficulty; left-handed controls and reduced-motion settings.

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
3. Select the **CampusKings** scheme and an iPhone or iPad simulator.
4. Build and run with **Cmd+R**.

The project declares portrait-only on iPhone and landscape on iPad. The iPhone match layout uses a vertical full-court camera, screen-relative movement, swipe-to-aim passing, swipe-directed crossover/spin moves, separate lob and screen controls, and a compact handedness-aware control cluster with joystick-edge sprinting; iPad retains its horizontal court and separate movement and action controls. Season, Dynasty and Player Career use full-width tabbed campaign panels on narrow screens while preserving two-pane layouts on iPad. Device usability and all layouts still require native validation. For physical-device signing, TestFlight and distribution, follow the [iOS readiness checklist](docs/IOS-TESTFLIGHT.md).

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

On main, the core validation workflow runs Swift tests and syntax checks; the separate native iPhone workflow builds unsigned device and simulator apps and verifies a running exhibition. Pull requests and manually dispatched validation can also use the alternate macOS runner. Native screenshots are published to the matching development release and separate screenshot artifact when available. Check both workflows for the exact candidate revision before distributing.

## Development and releases

Every push to `main` automatically publishes a separate source prerelease tagged `dev-<commit>`. These snapshots do not imply a passing build, signed app or stable release.

Current priorities: native build stability, portrait iPhone controls, landscape iPad optimization, true away/neutral court presentation, additional tournaments, gameplay balancing and save compatibility.

The original detailed development notes are preserved in [repository history](https://github.com/FT7777777/Campus-Kings/blob/abda27352500f3e33a60bf9b2472e8e14c5f265c/README.md). Future changes can be followed in [release notes](https://github.com/FT7777777/Campus-Kings/releases) and [commit history](https://github.com/FT7777777/Campus-Kings/commits/main/).

## Project status and limitations

Campus Kings is a fictional simulation, not affiliated with any real school, conference or athletic organization. Arena and mascot art are procedural; the current court branding follows the user-controlled school. Simulated and played statistics have different distributions. Saves are local, not cloud-synced; there is no mid-match save. App Store readiness, signing, real-device layout and performance have not been established.

See [development and testing notes](docs/DEVELOPMENT.md) for additional details.
