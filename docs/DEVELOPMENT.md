# Development and testing

Return to the [project overview](../README.md).

## Current architecture

Campus Kings uses native Swift for the simulation and SwiftUI and SpriteKit for iOS presentation. The Swift package is platform-independent; it does not replace an Xcode app build. The original Classic 32 league and expanded National 364 league maintain separate custom-league and campaign storage.

## Validation

- Core: `swift test --jobs 4`.
- CI: [Core validation](https://github.com/FT7777777/Campus-Kings/actions/workflows/validate.yml) and [native iPhone validation](https://github.com/FT7777777/Campus-Kings/actions/workflows/iphone-compile.yml). Main pushes do not duplicate the native job; pull requests and manual validation retain the alternate runner. Confirm both required checks on the candidate, plus physical-device testing before release.
- Native Release device and Debug simulator builds are unsigned. The simulator smoke test launches an exhibition, verifies that its clock advances, and captures distinct portrait frames. It does not exercise individual gestures or replace real-device testing.
- Use the [readiness checklist](IOS-TESTFLIGHT.md) for signing and distribution gates and the [first-iPhone smoke test](IPHONE-DEVICE-SMOKE.md) for the initial physical check.

## Running the simulator smoke test locally

Do not point the smoke script at a personal/default simulator. After independently authorizing a local test, create a separate CoreSimulator set containing exactly one fresh, shut-down iPhone simulator with a compatible installed runtime. Set `CAMPUS_SMOKE_DEVICE_SET` to the absolute directory for that set and `CAMPUS_SMOKE_UDID` to its device UUID before running `scripts/simulator-smoke.sh APP_PATH OUTPUT_DIRECTORY`. The script refuses the default set and refuses to replace an existing Campus Kings install. Simulator discovery and boot have bounded waits, and failure to read the disposable simulator’s installed apps stops the test. It stops only its selected disposable device after the test; it does not delete the set or touch physical devices. Hosted GitHub runners keep their usual behavior.

## Manual test checklist

- Run a complete match in each mode, including halftime, timeouts, free throws, substitutions, pause, interruption and final-score recording.
- Hold **SHOOT**, interrupt the game using the app switcher or a system overlay, then return and resume. The interrupted charge must not count as an attempt; the next new press should work. Repeat while moving, sprinting or aiming a pass and check that movement and aim do not stick.
- Hold a PASS, CROSS/SPIN or SWITCH drag through a pause or opponent timeout, then release. The old gesture must not trigger on resume; a fresh gesture should work in both handed layouts. After resuming, quickly begin a fresh shot or movement drag; a late release from the pre-pause touch must neither fire the shot nor clear the new input.
- With assisted defense enabled, pause or let the opponent call timeout. Verify that Guard resets without changing possession or the clock. Test both handed layouts.
- Interrupt the game while **Opponent timeout** is showing. The banner should count down from 2 to 1 during live play and stay hidden while the pause menu is open. The pause menu should offer **Resume**, and the remaining timeout should finish without using another timeout or advancing the game clock. Separately, pause during home possession and confirm the scoreboard cannot charge a timeout while paused. After resuming, call a home timeout and confirm both the scoreboard control’s VoiceOver name and the visible button say **End timeout** and only end the current timeout.
- Hold a movement or action touch as the final buzzer sounds, then start an Exhibition rematch. The new game should begin without a lingering aim marker, shot charge, or held movement. Confirm the first new tap or drag works and the rematch begins at 0–0.
- Verify touch layout, handedness, audio, haptics, reduced motion and accessibility on actual iPhones.
- Check iPhone portrait, including the compact one-handed phone controls and full-width phone main menu. Season, Dynasty and Player Career now use full-width switchable panels on narrow screens; verify management actions, roster and recruiting readability, navigation, saves and return from matches on real devices.
- Exercise recruiting commitments, signing classes, tournament brackets, achievements, rewards and save upgrades.
- Restart the app and resume every campaign; use disposable saves when testing invalid data.
- Check custom-league import/export, color editing, frame rate, memory, battery and thermal behavior.
- Before public release, configure signing and a unique bundle identifier, verify assets and privacy disclosures, and test the exact distribution candidate.

## Known boundaries

- User-controlled team is rendered as the home-branded side even for away campaign fixtures; school-specific court themes are procedural.
- Player statistics derived from simulated games are estimates where labeled. Played and simulated scoring distributions have not been normalized.
- AI midseason recruiting initially covers four- and five-star prospects not already on the user's recruiting board or receiving a user NIL pledge. It is not a fully independent real-time bidding market.
- Progress and rewards use local storage. Lifetime match statistics begin with the feature's introduction; missing older school archives are not reconstructed.
- No signed IPA or verified production build is supplied by the automatic release workflow.
- The project has no established complete VoiceOver real-time gameplay experience.

## History

The earlier detailed README is preserved at [this exact revision](https://github.com/FT7777777/Campus-Kings/blob/abda27352500f3e33a60bf9b2472e8e14c5f265c/README.md) for historical reference. Its version-by-version descriptions and test counts describe past snapshots, not the current build.

[Release snapshots](https://github.com/FT7777777/Campus-Kings/releases) · [Commit history](https://github.com/FT7777777/Campus-Kings/commits/main/) · [Issues](https://github.com/FT7777777/Campus-Kings/issues)

## Current regression fixes

The alley-oop cut now has a longer flight window and faster receiver movement; contested finishes remain probabilistic, and lob interceptions are still possible. News regression coverage checks the actual score and played status while allowing rivalry/upset headline priority. See [issue #2](https://github.com/FT7777777/Campus-Kings/issues/2) for the validation gate.

## Portrait court rendering

The phone camera rotates the existing court without changing game physics; screen-relative joystick input is converted back to world coordinates. Player sprites, selected-player labels and arcade reaction cards are counter-rotated for readability. The supported app target is portrait iPhone. Verify camera framing, court decoration, thumb reach, sprint and directional controls on real hardware. The scholarship regression now fills remaining slots with available recruits rather than rival commitments.

The first full test run after the portrait work executed 149 tests with one failure (alley-oop completion); the scholarship and news regressions passed. Lob interceptions now respect the high flight arc, and the seeded completion test samples distributed RNG states rather than consecutive small seeds. The follow-up revision requires fresh validation.
