# First iPhone smoke test

Use a disposable portrait iPhone test install from the exact candidate commit. This is a short readiness screen, not the full release checklist or a claim that a device test passed.

## Before starting

- Verify the exact commit has successful Linux, unsigned iPhone device, and native simulator gameplay results. Record actual Intel and Apple Silicon job outcomes separately; do not count a queued or canceled job.
- Start with an independently authorized development-signed installation. An unsigned build or a GitHub source release cannot be installed. This checklist does not enroll an account, create signing credentials, or authorize any upload.
- Use a clean test profile with fictional data. Do not uninstall, delete, or replace a real save; if isolation is unavailable, mark the persistence check blocked.
- Record commit, CI run links, iPhone model, iOS/Xcode versions, installation method, handedness, and text-size setting. Do not include account identifiers, provisioning data, or personal screenshots in a public issue.

## Smoke sequence

1. **Launch and portrait layout.** Cold-launch twice. Confirm the full menu opens, rotating the phone keeps the supported portrait layout, and the score, possession marker, clock, and pause target stay visible during Exhibition. A crash or stuck launch stops the test.
2. **One-handed input.** In Exhibition, move, sprint, pass, shoot, and switch defenders using the right-hand layout. Repeat key gestures using the left-hand layout. Confirm the joystick releases, action feedback matches the gesture, and controls do not obscure the scoreboard. The first fresh tap after an interruption must work.
3. **Interruptions and timeouts.** While holding a shot or directional action, open the system app switcher, return, and resume. During a team-controlled Exhibition pause, verify the displayed offense and defense match the Playbook selections after Apply and stay unchanged after Cancel. No old touch should take a shot, trigger a move, or stop a fresh drag. With home possession, pause and confirm tapping the timeout area doesn't decrement the counter. If an opponent timeout occurs, verify the 2-to-1 countdown stops during Pause and continues after Resume with both game clocks frozen. Otherwise record this sub-check as **Not exercised** rather than passed.
4. **Finish and rematch.** Complete the shortest available test exhibition without abandoning it. Confirm a result screen appears with the score. Start **Rematch** and verify 0–0, no held control or aim marker, and that the first new input works.
5. **Career persistence.** In the disposable profile, create a fictional prospect, accept an offer, and simulate one game. Note the opponent and score; verify one simulated row in the career log. Return to the menu, fully quit and relaunch, and reopen the same career. Check that the year, team, score, and log row survived. This checks completed-game saves; resuming an in-progress match is not expected.
6. **Accessibility sample.** Increase text size and check that the Career log score and stats remain readable. With VoiceOver, check the pause action name and confirm one game row announces result and stats. Focus the center scoreboard and check that it reads the half, game time and separate shot-clock or free-throw status without abbreviations. During the starting lineups and a team pause, scroll the coaching details at a large text size and check that the primary action remains reachable without scrolling; verify it is absent after Final. This is a focused sample, not a complete VoiceOver gameplay evaluation.

Mark each step **Pass**, **Fail**, **Blocked**, or **Not exercised**. For failures, record step, expected result, observed result, and reproducible steps. Keep evidence tied to the exact commit. Use the [iOS readiness gates](IOS-TESTFLIGHT.md) before choosing private beta or public distribution.
