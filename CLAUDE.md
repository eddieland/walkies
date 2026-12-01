# Walkies

SwiftUI iOS 17+ app for Eddie and his wife, each on their own phone (no backend). Gamifies daily walking: a 7-day build-up, then it carries on for good. Product context lives in `PRODUCT.md`.

The app was called WalkQuest until 2026-11-30. Everything is named Walkies now: folders, targets, the scheme, the bundle ID (`com.eddieland.walkies`) and the saved file (`walkies.json`).

## Layout
- `project.yml`: XcodeGen spec. The `.xcodeproj` is generated and not committed. Run `xcodegen generate` after adding or removing files. The app's version is `MARKETING_VERSION` here (1.0.0) and the build number is `CURRENT_PROJECT_VERSION`; both reach the installed app's Info.plist.
- `Walkies/Plan.swift`: the plan as a `Programme` value (the 7-day build-up table, the ramp after it and the cap), plus the phase rule (build-up, ramp, steady). Nothing outside this file knows the table's length or the ramp numbers.
- `Walkies/Progression.swift`: pure game rules (advance/repeat, XP, level, streak). Keep it free of I/O and UI.
- `Walkies/Store.swift`: `@Observable` state persisted as JSON in Application Support. It also raises a one-time notice when the saved file had to be set aside or a save failed, and moves saved days to the same calendar dates when the phone's time zone has changed.
- `Walkies/Health.swift`: HealthKit reads (steps today, walking workouts, and a day's steps for the weeks around the first Walkies day, read for the "Your walking" sheet each time it opens and never saved).
- `Walkies/WalkingGains.swift`: pure rule for the "Your walking" sheet: the minutes walked, Health's typical daily steps before the first Walkies day beside the days since, the rows built from her own figures (steps gain, steps level, hours, days, walks today, weeks walked), each with a sourced sentence, the this-week-against-the-first line, and the sheet's sentences. Its constants (the 28-day windows, the 7 counted days, the flat band, the row thresholds) live there and nowhere else. The row sentences were checked against their sources; don't reword them or add claims.
- `Walkies/WalkDetection.swift`: pure rule for spotting untimed walks in Health data and offering them as bouts.
- `Walkies/WalkReminder.swift`: the two local notifications for a timed walk (the stamp being filled is full, counting minutes earlier walks put in it; timer looks forgotten). A pure function gives the times and words; a thin scheduler sets and clears them. `TodayView` drives it from one `onChange` of `activeBoutStart`.
- `Walkies/DayReminder.swift`: the day reminders as local notifications (a morning line with the day's target on a day the app has not been opened, a nudge at 13:00, one warning before it gets too late to finish). A pure function gives the times and words from `Store.dayReminderInput`; a thin scheduler sets and clears them. Its constants (the hours, the four-day window, the rest between walks) live there and nowhere else. `TodayView` drives it from one `onChange` of that input, and the "Day reminders" picker in the plan pill's menu turns them off or sets the finish-by hour (`GameState.remindersOff`, `GameState.finishByHour`).
- `Walkies/WalkiesApp.swift`: app entry point, demo mode and the Home Screen icon switch.
- `Walkies/Models.swift`: the stored types (`GameState`, `DayRecord`, `Bout`).
- `Walkies/TodayView.swift`, `Walkies/Sheets.swift`: UI (the Today screen; the morning check-in, log-a-walk, "How it works" and "Your walking" sheets).
- `Walkies/Theme.swift`: colours, fonts, motion and decorations for a look, read from the environment (`\.theme`). Views take colours from the theme, never hard-coded, and ask it which decoration goes where (`cardEmblem`, `buttonEmblem`, `motifs`, `pattern`). Two themes: `Theme.girlyPop` ("Pink gingham", the default) and `Theme.tealInk` ("Teal ink"). `Look` lists them; the phone's choice is `GameState.look`, set from the palette button on the Today screen with `Store.setLook`.
- `Walkies/Shapes.swift`: drawn decorations (scalloped stamp and card, ribbon, bow, seal, gingham, dot grid), plus `Ground` and `DecorationView`, which draw whichever the theme asks for.
- `Walkies/StampCard.swift`: pure rule for which stamp slots show on today's card. Stamps are the planned walks, filled in order from the day's minutes (`Progression.stampEnd`/`fullStamps`), never one stamp per walk: small walks add up to bigger ones, and every walked total comes from `Bout.coveredMinutes`, which counts shared time once.
- `Walkies/Fonts/`: bundled display font (Mochiy Pop One, OFL), registered in `project.yml` under `UIAppFonts`.
- `Walkies/Assets.xcassets/`: the `LaunchGround` launch colour (light and dark), and one app icon set per theme (light, dark and tinted). `Tools/AppIcon.swift` draws them: each theme has its own picture there, drawn in the theme's colours. Change the theme or the script and rerun it, don't edit the PNGs by hand. A theme other than the first sets `alternateIcon` and adds its own picture to the script's `icons` list (`AppIcon-TealInk` is Teal ink's); the app switches the Home Screen icon to match at launch and when the look changes. The launch colour cannot follow the look: iOS reads it before any code runs.
- `WalkiesTests/`: XCTest unit tests for Progression, Plan, StampCard, WalkDetection, WalkingGains, WalkReminder, DayReminder and Store.
- `PRODUCT.md`, `.impeccable/surfaces/`: product context and per-screen design briefs.

## Commands
- Generate: `xcodegen generate`
- Redraw the app icons (on the Mac, after changing theme colours): `swiftc -parse-as-library Walkies/Theme.swift Walkies/Shapes.swift Tools/AppIcon.swift -o build/appicon && build/appicon`
- Demo data (debug builds only): launch with `-demo mid|walking|done|fresh|suggest|checkin|log|timer|overrun|repeat|graduate|ramp|steady|limit|first|checkin-steady|ramp-done|steady-done|done-early|log-yesterday|how|gains|gains-small|gains-flat|gains-down|gains-soon|gains-first|gains-nohistory|gains-none`, e.g. `xcrun simctl launch booted com.eddieland.walkies -demo mid`. Some show life after the build-up: `graduate` is a full card on Day 7, `ramp` is Day 9 with the target still growing, `steady` is a month into the 4-hour cap. `limit` is `mid` with a 60-minute daily limit set. `first` is the very first day, before any check-in. `ramp-done` is a full card on the ramp's last day, `steady-done` is a full card at the cap, and `checkin-steady` is the morning check-in at the cap. `done-early` is a card filled in two walks of a planned three. `log-yesterday` is the log sheet set to this time yesterday. `how` opens the "How it works" sheet. The `gains` scenarios open the "Your walking" sheet with seeded steps, one for each of its states: `gains` (steps up by about 2,700, over the `steady` data, showing every row), `gains-small` (up by about 600), `gains-flat`, `gains-down`, `gains-soon` (over `mid`, too few days since the start), `gains-first` (the first day, steps from before only), `gains-nohistory` (steps since the start only) and `gains-none` (no steps at all). No demo launch reads HealthKit for that sheet. Demo launches never set or clear walk or day reminders. Uses a throwaway file, not real data, and leaves the Home Screen icon alone, so the icon switch can only be tried with real data (launch without `-demo`).
- Show a look without choosing it (debug builds only): add `-theme girlyPop|tealInk`, e.g. `xcrun simctl launch booted com.eddieland.walkies -demo mid -theme tealInk`. It changes what is drawn, not the saved choice or the Home Screen icon.
- Test: `xcodebuild test -scheme Walkies -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' -derivedDataPath build/dd` (check names with `xcrun simctl list devices available`)

## Working alongside other sessions
More than one agent session often works on this repo at the same time. Sharing one checkout mixes their uncommitted changes together, so nobody can commit or build cleanly.

- Before changing any file, start in your own worktree on your own branch. Either launch with `claude --worktree <name>`, or run `git worktree add .claude/worktrees/<name> -b <name> main`.
- Do not edit the main checkout while another session may be using it. Reading it is fine.
- A new worktree has no Xcode project or build output, because both are generated. Run `xcodegen generate` in it first, and keep builds inside it with `-derivedDataPath build/dd`.
- Commit on your worktree's branch as you go. When the work is done and the user agrees, merge the branch into `main`, then remove the worktree with `git worktree remove .claude/worktrees/<name>`.
- If you find changes you did not make, leave them alone and tell the user.

## Conventions
- YAGNI: no backend, no SwiftData, no third-party packages unless a feature needs one.
- Swift 5 language mode for now (`SWIFT_VERSION: "5.0"`), to avoid strict-concurrency churn.
- Every rule change in `Progression` gets a unit test.
- The UI says "walk"; the code and data model say "bout".
- Design: the look is the stamp card. The first theme is girly pop (references: Sailor Moon's Sailor Pluto, Hello Kitty, pink); the second, Teal ink, is a first proposal with no references behind it. All art is original; never copy those characters or logos. Read the screen's brief in `.impeccable/surfaces/` and `DESIGN.md` before changing UI, and use `/impeccable` for design work.
- The Today screen must fit one iPhone 18 Pro Max screen without scrolling at the default text size. Check with a simulator screenshot after layout changes. This applies to the default case; a state that only shows sometimes (e.g. the suggested-walk card) may make it scroll.
- After UI changes, look at the result: run the simulator with `-demo`, in both themes (`-theme`), in light, Dark Mode and a large text size. Screenshots go in `.impeccable/review/`, which is in `.gitignore`: they stay on this Mac and are never committed.
- The morning check-in and log-a-walk sheets follow `.impeccable/surfaces/walkies-sheets-swift.md`. See them with `-demo checkin`, `-demo log`, `-demo timer`, `-demo how` and the `-demo gains` scenarios.
- Bout minutes are the source of truth. Step counts from the ring or watch undercount on a treadmill desk and are shown for reference only.
