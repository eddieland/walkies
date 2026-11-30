# WalkQuest

SwiftUI iOS 17+ app for Eddie and his wife, each on their own phone (no backend). Gamifies a walking build-up. Product context lives in `PRODUCT.md`.

## Layout
- `project.yml`: XcodeGen spec. The `.xcodeproj` is generated and not committed. Run `xcodegen generate` after adding or removing files.
- `WalkQuest/Plan.swift`: plan data (the 9-day table plus the post-plan ramp).
- `WalkQuest/Progression.swift`: pure game rules (advance/repeat, XP, level, streak). Keep it free of I/O and UI.
- `WalkQuest/Store.swift`: `@Observable` state persisted as JSON in Application Support.
- `WalkQuest/Health.swift`: HealthKit reads (steps today).
- `WalkQuest/TodayView.swift`, `Sheets.swift`: UI.
- `WalkQuest/Theme.swift`: colours, fonts and motion for a look, read from the environment (`\.theme`). Views take colours from the theme, never hard-coded.
- `WalkQuest/Shapes.swift`: drawn decorations (scalloped stamp and card, ribbon, bow, gingham).
- `WalkQuest/StampCard.swift`: pure rule for which stamp slots show on today's card.
- `WalkQuest/Fonts/`: bundled display font (Mochiy Pop One, OFL), registered in `project.yml` under `UIAppFonts`.
- `WalkQuestTests/`: XCTest unit tests for Progression, Plan and StampCard.
- `PRODUCT.md`, `.impeccable/surfaces/`: product context and per-screen design briefs.

## Commands
- Generate: `xcodegen generate`
- Demo data (debug builds only): launch with `-demo mid|walking|done|fresh`, e.g. `xcrun simctl launch booted com.eddieland.walkquest -demo mid`. Uses a throwaway file, not real data.
- Test: `xcodebuild test -scheme WalkQuest -destination 'platform=iOS Simulator,name=iPhone 17'` (check names with `xcrun simctl list devices available`)

## Conventions
- YAGNI: no backend, no SwiftData, no third-party packages unless a feature needs one.
- Swift 5 language mode for now (`SWIFT_VERSION: "5.0"`), to avoid strict-concurrency churn.
- Every rule change in `Progression` gets a unit test.
- The UI says "walk"; the code and data model say "bout".
- Bout minutes are the source of truth. Step counts from the ring or watch undercount on a treadmill desk and are shown for reference only.
