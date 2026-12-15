# Campus Kings — draft privacy policy and implementation inventory

## Draft policy (review before publication)

Campus Kings is a fictional college basketball game. The current source implements local-only game saves, settings, player names, custom leagues and statistics. The game does not include advertising, analytics SDKs, an online account system, or developer-operated telemetry. It does not intentionally transmit player data to a developer-operated server.

Settings and saved careers are stored on the device using Apple platform storage. The player can delete game saves through the game's reset features or remove the application; device backups and operating-system services may retain data according to the user's Apple settings.

The game can import and export league files selected by the player. Imported data is used to construct the chosen fictional league. Exported files may be shared at the player's discretion through system interfaces. The app checks the size of the selected import to reject oversized documents.

No location, contact, microphone, or camera access is needed for the current features. Apple handles App Store distribution and optional TestFlight feedback under Apple's own terms.

This is a draft for the current source, not a published or approved privacy policy. Before release, the developer must supply a contact method, effective date, publicly accessible policy URL, and verify the actual distribution build and App Store privacy answers.

## Required-reason API inventory

- UserDefaults / SwiftUI AppStorage: local settings and game saves; reason CA92.1.
- User-selected file metadata: LeagueMenu import size check; category FileTimestamp, reason 3B52.1, which covers metadata of user-authorized files.
- No declared tracking domains or collected data types based on the current source review. Reassess if networking, advertising, analytics, SDKs, cloud saves or account features are introduced.

References:
- https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api
- https://developer.apple.com/documentation/technotes/tn3183-adding-required-reason-api-entries-to-your-privacy-manifest

CI lints the manifest and verifies it is present in the unsigned device app bundle. Actual Apple upload and review remain separate release gates.
