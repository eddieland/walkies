# WalkQuest

SwiftUI iOS 17+ app for Eddie's own phone (single user, no backend). Gamifies a treadmill-desk walking build-up.

## Layout
- `project.yml`: XcodeGen spec. The `.xcodeproj` is generated and not committed. Run `xcodegen generate` after adding or removing files.
- `WalkQuest/Plan.swift`: plan data (the 9-day table plus the post-plan ramp).
- `WalkQuest/Progression.swift`: pure game rules (advance/repeat, XP, level, streak). Keep it free of I/O and UI.
- `WalkQuest/Store.swift`: `@Observable` state persisted as JSON in Application Support.
- `WalkQuest/Health.swift`: HealthKit reads (steps today).
- `WalkQuest/TodayView.swift`, `Sheets.swift`: UI.
- `WalkQuestTests/`: XCTest unit tests for Progression and Plan.

## Commands
- Generate: `xcodegen generate`
- Test: `xcodebuild test -scheme WalkQuest -destination 'platform=iOS Simulator,name=iPhone 17'` (check names with `xcrun simctl list devices available`)

## Conventions
- YAGNI: no backend, no SwiftData, no third-party packages unless a feature needs one.
- Swift 5 language mode for now (`SWIFT_VERSION: "5.0"`), to avoid strict-concurrency churn.
- Every rule change in `Progression` gets a unit test.
- Bout minutes are the source of truth. Step counts from the ring or watch undercount on a treadmill desk and are shown for reference only.
