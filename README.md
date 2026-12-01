# Walkies

A small iPhone app for building a walking habit: a short build-up plan that keeps growing afterwards, a walk timer, a stamp card for each day, XP, levels, a streak, and a morning check-in that decides whether you move up a day or repeat it. It counts minutes walked, wherever you walk.

## First run (one-time setup)

1. **Install Xcode** from the Mac App Store. Open it once and let it install the iOS platform.
2. **Join the Apple Developer Program** ($99/yr) at developer.apple.com/programs, with the Apple ID you'll sign into Xcode with. Approval can take up to a day or two.
3. **Install XcodeGen** (it generates the `.xcodeproj` from `project.yml`):
   ```sh
   brew install xcodegen
   ```
4. **Generate and open the project:**
   ```sh
   cd walkies
   xcodegen generate
   open Walkies.xcodeproj
   ```
5. **Signing:** select the Walkies target → Signing & Capabilities → choose your team. If Xcode says the bundle ID is taken, change `com.eddieland.walkies` to something unique (it's in `project.yml`).
6. **Run on your phone:** plug in your iPhone, turn on Developer Mode (Settings → Privacy & Security → Developer Mode), pick the phone as the run destination and press ⌘R. Allow Health access when asked.

Each phone is set up the same way: plug it in, trust the Mac, turn on Developer Mode, then run from Xcode. Or install from the command line (`xcrun devicectl list devices` shows each phone's ID):

```sh
xcodebuild build -scheme Walkies -configuration Release -destination 'platform=iOS,id=<UDID>' -derivedDataPath build/dd-device -allowProvisioningUpdates -allowProvisioningDeviceRegistration
xcrun devicectl device install app --device <UDID> build/dd-device/Build/Products/Release-iphoneos/Walkies.app
```

The install stops opening when its provisioning profile expires (about a year on the paid programme). Install a fresh build over it; never delete the app first.

Today counts as Day 1. If you walked before installing, tap **+** and log the walk.

Your progress is stored on the phone only. Deleting the app erases it; installing a new build over the app keeps it. Days follow the calendar date, so a day walked before a trip is still that date in another time zone.

## How the rules work

- **The plan:** each plan day has a total number of minutes, split into walks of equal length. The build-up is 7 days: 40, 60, 75, 60, 90, 120 and 120 minutes. After Day 7 the total grows by 15 minutes a day, in walks of 60 minutes or less, until it reaches 4 hours on Day 15. From then on it is 4 hours every day, and the app keeps going for as long as you use it.
- **What the pill says:** "Day 5 of 7" during the build-up, "Day 9" while the total is still growing, and "Full plan" at 4 hours.
- **Minutes count, steps don't.** A walk counts as full at 90% of its planned length, and the day's card is complete at 90% of the day's total. The step count from Apple Health is shown for reference only.
- **Check-in each morning:** you move up a day if yesterday's card was complete and nothing still aches. You repeat the day if your shins or feet are still sore, if yesterday's card wasn't complete, or if you skipped a day. The app says which one it was. On the full plan a repeat is the same 4 hours, so the app says nothing about it.
- **Changing your answer:** from the second day on, tap the plan pill on the Today screen to switch the check-in answer. Today's day is worked out again; walks already done today stay.
- **Look:** tap the palette button at the top of the Today screen and pick a look, Pink gingham or Teal ink. Each phone keeps its own choice, and the Home Screen icon changes to match.
- **Daily limit:** tap the plan pill and pick a daily limit (20 to 180 minutes) to set your own pace. The plan never asks for more than that. The limit is split into equal walks of at least 15 minutes, and never into more walks than the day had. Once a day reaches your limit the pill says "Your limit" and the plan stays on that day until you raise the limit or pick No limit, so it carries on from where you were. While a day is held the app doesn't show the day's note or say why a day repeats. The limit applies from today on; days already walked keep their targets, XP and streak, and so does today once its card is complete. Each phone has its own limit, and it is off until you set it.
- **Timer:** Start and Stop record a walk. A timer stopped within a minute records nothing. If the timer was started on an earlier day, or ran longer than both 90 minutes and twice the planned walk, Stop asks whether to keep it, change the length or discard it.
- **Reminders:** while a walk is being timed, the phone sends one notification when the walk reaches its planned length and one if the timer is still running at the point where Stop would ask about it. The app asks for permission the first time Start is tapped; if you say no, it carries on without them.
- **Day reminders:** on a day you haven't opened the app, a silent note at 8:00 with the day's walks. A silent nudge at 1 pm if the card isn't full, and one heads-up, with a sound, 30 minutes before the last moment the remaining walks still fit before 9 pm. After three unopened mornings the app goes quiet until it is opened. Tap the plan pill and pick Day reminders to turn them off or to choose another finish time (7 to 11 pm). Each phone has its own setting. They use the same permission as the walk reminders; the app also asks after the morning check-in.
- **How it works:** tap the plan pill and pick How it works for these rules in short, and your XP toward the next level.
- **Logging by hand:** **+** adds a walk for today or yesterday, in whole minutes. A walk added to yesterday can still move today up a day, as long as today has no walks yet.
- **Suggested walks:** if Health shows at least 10 minutes of walking that wasn't timed, the app offers to add it. It waits until the walking has stopped for 5 minutes, and it never adds anything without asking.
- **XP:** 2 per minute walked, +25 per full walk, +100 for a complete card. 500 XP per level.
- **Streak:** days in a row with a complete card. An unfinished today doesn't break it.

The rules are in `Walkies/Progression.swift` (advance or repeat, XP, level, streak, timer check), `Walkies/Plan.swift` (the plan) and `Walkies/WalkDetection.swift` (suggested walks). The code calls a walk a "bout".

## Working on it

```sh
xcodegen generate   # after adding/removing files or editing project.yml
xcodebuild test -scheme Walkies -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max' -derivedDataPath build/dd
```

Use `xcrun simctl list devices available` if that simulator name doesn't exist.

Debug builds can show sample data without touching real data. With the app installed on a booted simulator:

```sh
xcrun simctl launch booted com.eddieland.walkies -demo mid
```

The scenarios are `mid`, `walking`, `done`, `fresh`, `suggest`, `checkin`, `log`, `timer`, `overrun`, `repeat`, `graduate`, `ramp`, `steady`, `limit`, `first`, `checkin-steady`, `ramp-done`, `steady-done`, `done-early`, `log-yesterday` and `how`. `CLAUDE.md` says what each one shows. Add `-theme girlyPop` or `-theme tealInk` to see a look without choosing it. Neither option changes saved data or the Home Screen icon.

## Roadmap

1. **Write walks to Apple Health as walking workouts,** so the Activity rings give you credit.
2. **Home Screen / Lock Screen widget** with the streak and minutes left.
3. **Read the treadmill over Bluetooth (FTMS)** so walks log themselves.
4. **Optional: Oura readiness.** OAuth sign-in (personal access tokens are gone), and hold the day when readiness is low.
