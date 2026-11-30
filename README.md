# WalkQuest

A small iPhone app for building up treadmill-desk walking: the 9-day plan, a bout timer, XP, levels, a streak, and a morning soreness check-in that decides whether you move up a day or repeat it.

## First run (one-time setup)

1. **Install Xcode** from the Mac App Store. Open it once and let it install the iOS platform.
2. **Join the Apple Developer Program** ($99/yr) at developer.apple.com/programs, with the Apple ID you'll sign into Xcode with. Approval can take up to a day or two.
3. **Install XcodeGen** (it generates the `.xcodeproj` from `project.yml`):
   ```sh
   brew install xcodegen
   ```
4. **Generate and open the project:**
   ```sh
   cd walkquest
   xcodegen generate
   open WalkQuest.xcodeproj
   ```
5. **Signing:** select the WalkQuest target → Signing & Capabilities → choose your team. If Xcode says the bundle ID is taken, change `com.eddieland.walkquest` to something unique (it's in `project.yml`).
6. **Run on your phone:** plug in your iPhone, turn on Developer Mode (Settings → Privacy & Security → Developer Mode), pick the phone as the run destination and press ⌘R. Allow Health access when asked.

Today counts as Day 1. If you walked before installing, tap **+** and log the bout.

## How the rules work

- A bout counts as full at 90% of its planned length, and the day counts as done at 90% of the day's total.
- **Check-in each morning:** if your shins, arches or heels still ache, you repeat the day. You also repeat it if you missed yesterday's target or skipped a day.
- **XP:** 2 per minute walked, +25 per full bout, +100 for finishing the day. 500 XP per level.
- **Streak:** consecutive days with the target met. An unfinished today doesn't break it.
- After Day 9 the target grows by 15 min/day, up to 4 hours, in bouts of up to 60 min.

All game rules are in `WalkQuest/Progression.swift` and `WalkQuest/Plan.swift`.

## Working on it

```sh
xcodegen generate   # after adding/removing files or editing project.yml
xcodebuild test -scheme WalkQuest -destination 'platform=iOS Simulator,name=iPhone 17'
```

Use `xcrun simctl list devices available` if that simulator name doesn't exist.

## Roadmap

1. **Oura readiness:** OAuth sign-in (personal access tokens are gone), and hold the day when readiness is low.
2. **Write bouts to Apple Health as walking workouts,** so Activity rings and Oura (which imports Health workouts) give you credit.
3. **Home-screen / Lock Screen widget** with the streak and minutes left.
4. **Read the treadmill over Bluetooth (FTMS)** so bouts log themselves.
