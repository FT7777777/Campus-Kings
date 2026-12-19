# Campus Kings — iOS and TestFlight readiness

## Gate A: Before paying for developer membership

- A current candidate must pass the Linux core tests.
- The **Unsigned iPhone device build (Release)** step must succeed for the same revision.
- A simulator build should also compile. The CI launch smoke test boots an available iPhone simulator, installs and launches the app, runs an exhibition, verifies the clock advances, and saves distinct portrait frames in the diagnostic artifact. This is limited gameplay coverage, not physical-device testing. Syntax parsing on Linux is not a substitute for either native build.
- Review Xcode logs for blocking errors. Download the diagnostic artifact from the matching GitHub Actions run if a step fails.
- A queued or canceled macOS job is not evidence of passing or failing compilation. On main, verify the core validation workflow and the independent native jobs in the iPhone compilation workflow. Eligible pushes automatically request macos-15-intel and macos-15 (Apple Silicon) in parallel with fail-fast disabled. Manual runs default to both; a single runner may be selected for troubleshooting. Artifacts and release screenshots carry the runner label to avoid collisions. A successful complete native job for the current gameplay revision is sufficient native evidence even if the other runner is canceled; inspect individual jobs rather than only the overall matrix conclusion. Earlier native builds and simulator captures are not evidence for a newer gameplay revision, signing, or physical-device readiness.

No signing certificates, Apple account credentials or paid membership are required to run these unsigned build checks. An unsigned device build cannot be installed on an iPhone.

## Gate B: Private wireless beta — GitHub only

The manual **Upload private TestFlight build** workflow first checks the exact dispatched main commit for a successful Linux core job and a successful native device, simulator and gameplay job. It accepts either architecture independently, even if the overall matrix has a canceled job. Only after that gate succeeds does it attempt an App Store Connect upload using Xcode automatic signing and Apple's cloud-managed signing support. The upload itself uses just one selected runner (default macOS 26 Intel) to prevent duplicate uploads. It has not been tested against an Apple developer account yet. No developer credentials are required for normal unsigned CI.

### One-time account setup (repository owner)

1. Enroll in the Apple Developer Program after the native and simulator readiness checks pass. Accept Apple's current agreements.
2. In [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list), register an explicit App ID using an available unique bundle identifier (suggestion: `com.ft7777777.campuskings`, subject to availability). Create the matching iOS app record in [App Store Connect](https://appstoreconnect.apple.com/apps). Do not use the project's example bundle identifier.
3. In App Store Connect **Users and Access → Integrations**, request API access if necessary. Create a dedicated team API key with the minimum privileges sufficient for automatic provisioning and cloud signing (Admin may be required). Save its Key ID, Issuer ID and one-time downloaded .p8 file securely. Find your Team ID in your Apple developer membership details.
4. In [GitHub repository environments](https://github.com/FT7777777/Campus-Kings/settings/environments), create a `testflight` environment and restrict deployments to the main branch. Set these environment variables: `APPLE_TEAM_ID` and `APP_BUNDLE_ID`. Set these encrypted environment secrets: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_PRIVATE_KEY` (the complete .p8 contents, including PEM header and footer). Never paste private keys into chat, commit them, or attach them to releases. Review repository write access and workflow changes before authorizing deployment; a team API key can have broad permissions. Revoke it if compromised.
5. Run the [Upload private TestFlight build](https://github.com/FT7777777/Campus-Kings/actions/workflows/testflight.yml) workflow from main. Confirm the candidate's core tests, native compilation and simulator smoke test have passed before proceeding; the workflow also enforces that requirement automatically for the exact commit. The workflow selects an Xcode 26+ SDK, archives and attempts cloud signing and upload, using a unique run-number-based build number. If automatic provisioning cannot create the archive, manual signing assets may be required; do not assume cloud signing is guaranteed.
6. In App Store Connect, resolve export-compliance questions based on the app's actual characteristics, create an internal TestFlight group and add your account. Enable automatic distribution for that group if desired. Install TestFlight on iPhone and accept the invitation.

Subsequent uploads can be initiated from GitHub Actions without opening Xcode once signing is working. Uploading a build does not publish it to the public App Store. Public App Review submission is intentionally not automated.

## Gate C: Public release

- Inspect simulator gameplay evidence, then run the [first-iPhone smoke test](IPHONE-DEVICE-SMOKE.md) on the exact candidate. Follow it with deeper portrait layout, one-handed controls, audio, accessibility, and performance checks on physical iPhones.
- Play an exhibition, season, dynasty and career match from start to finish, including halftime, timeout, substitution, final score, return to hub and resume after relaunch.
- Verify old save upgrades and new save round trips. Test malformed data only in disposable saves.
- Check tournament title recognition and career progression; compare expected stats with recorded results.
- Prepare genuine screenshots, app metadata, age rating, privacy policy, privacy disclosures and applicable required-reason API declarations. Review [the draft privacy policy and API inventory](PRIVACY.md) and bundled PrivacyInfo.xcprivacy against the final build. Validate all assets and signing.
- Test the exact distribution build through TestFlight, resolve release-blocking defects, and submit to App Review.

## Evidence log

Record revision, validation run URL, Xcode version, device/OS, test date, result and unresolved issue for each candidate. A published GitHub source prerelease alone is not release readiness. Do not mark checks complete without evidence.

This project does not yet contain signing credentials, a signed IPA, a TestFlight app record or verified physical-device results. Never commit Apple credentials, private keys, provisioning profiles or API keys to this public repository.

## Device scope
The app targets iPhone only (`TARGETED_DEVICE_FAMILY = 1`). Apple may permit iPhone compatibility mode on iPad; there is no dedicated iPad app or layout. Both native build paths verify the generated device family and portrait orientation.
