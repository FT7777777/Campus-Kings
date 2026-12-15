# Campus Kings — iOS and TestFlight readiness

## Gate A: Before paying for developer membership

- A current candidate must pass the Linux core tests.
- The **Unsigned iPhone and iPad device build (Release)** step must succeed for the same revision.
- A simulator build should also compile. The CI launch smoke test boots an available iPhone simulator, installs and launches the app, checks that its process survives startup for 10 seconds, and captures an actual startup screenshot in the diagnostic artifact. This is a launch check, not a gameplay or physical-device test. Syntax parsing on Linux is not a substitute for either native build.
- Review Xcode logs for blocking errors. Download the diagnostic artifact from the matching GitHub Actions run if a step fails.
- A queued or canceled macOS job is not evidence of a passing or failing compilation. After repeated cancellations before runner allocation on macos-15, the default CI image is macos-26. Manual workflow dispatch offers either standard macOS image. This is an alternate build environment, not a guarantee that GitHub can allocate a runner.

No signing certificates, Apple account credentials or paid membership are required to run these unsigned build checks. An unsigned device build cannot be installed on an iPhone.

## Gate B: Private wireless beta

1. Enroll in the Apple Developer Program if not already enrolled.
2. Download the validated source revision and open CampusKings.xcodeproj on a Mac with Xcode.
3. Sign in with the developer Apple Account. Select the appropriate team in Signing & Capabilities and choose a unique bundle identifier. Keep automatic signing enabled.
4. Create the matching app record in App Store Connect. The example project identifier is a placeholder; do not assume it is registered or available.
5. Select the generic iOS device destination, then Product > Archive. In Organizer, distribute the archive to TestFlight through App Store Connect.
6. Wait for processing and resolve any export-compliance questions using the app's actual characteristics. Create an internal testing group and add your account.
7. Install Apple's TestFlight app on iPhone and accept the internal testing invitation. No cable or physical iPhone connection to the Mac is needed.
8. Run the smoke tests below. Increase the build number for each subsequent upload.

## Gate C: Public release

- Inspect the real simulator startup screenshot and then test on physical iPhone and iPad; verify portrait-only iPhone and landscape iPad layouts, one-handed phone controls, two-handed tablet controls, audio, accessibility and performance. The startup image alone does not prove that the UI is correct.
- Play an exhibition, season, dynasty and career match from start to finish, including halftime, timeout, substitution, final score, return to hub and resume after relaunch.
- Verify old save upgrades and new save round trips. Test malformed data only in disposable saves.
- Check tournament title recognition and career progression; compare expected stats with recorded results.
- Prepare genuine screenshots, app metadata, age rating, privacy policy, privacy disclosures and applicable required-reason API declarations. Review [the draft privacy policy and API inventory](PRIVACY.md) and bundled PrivacyInfo.xcprivacy against the final build. Validate all assets and signing.
- Test the exact distribution build through TestFlight, resolve release-blocking defects, and submit to App Review.

## Evidence log

Record revision, validation run URL, Xcode version, device/OS, test date, result and unresolved issue for each candidate. A published GitHub source prerelease alone is not release readiness. Do not mark checks complete without evidence.

This project does not yet contain signing credentials, a signed IPA, a TestFlight app record or verified physical-device results. Never commit Apple credentials, private keys, provisioning profiles or API keys to this public repository.
