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

## Working alongside other sessions
More than one agent session often works on this repo at the same time. Sharing one checkout mixes their uncommitted changes together, so nobody can commit or build cleanly.

- Before changing any file, start in your own worktree on your own branch. Either launch with `claude --worktree <name>`, or run `git worktree add .claude/worktrees/<name> -b <name> master`.
- Do not edit the main checkout while another session may be using it. Reading it is fine.
- A new worktree has no Xcode project or build output, because both are generated. Run `xcodegen generate` in it first, and keep builds inside it with `-derivedDataPath build/dd`.
- Commit on your worktree's branch as you go. When the work is done and the user agrees, merge the branch into `master`, then remove the worktree with `git worktree remove .claude/worktrees/<name>`.
- If you find changes you did not make, leave them alone and tell the user.

## Conventions
- YAGNI: no backend, no SwiftData, no third-party packages unless a feature needs one.
- Swift 5 language mode for now (`SWIFT_VERSION: "5.0"`), to avoid strict-concurrency churn.
- Every rule change in `Progression` gets a unit test.
- Bout minutes are the source of truth. Step counts from the ring or watch undercount on a treadmill desk and are shown for reference only.
