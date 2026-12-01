# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

Two people, weighted equally: Eddie and his wife. Each runs the app on their own iPhone with their own data. There is no account, sharing, or backend between them.

Both are building a walking habit. Either of them may walk at a treadmill desk while working, on a regular treadmill, or outdoors, and the app should not care which.

Eddie builds and maintains the app. His wife is a user, not a developer, so nothing may depend on reading the README or knowing how the rules work internally.

## Product Purpose

Walkies turns daily walking into a small game: a target for the day, timed walking sessions, and rewards (XP, levels, a streak) for meeting it. It starts with a 7-day build-up, which is what prompted the app, and then carries on for as long as they keep using it: the target grows to a daily cap and stays there.

Success means both of them keep opening it and walking. For Eddie's wife specifically, the app has to be something she wants to use; her motivation to open it is a product goal, not a side effect.

## Positioning

A private, two-person app made for exactly these users, so it can fit their taste and their routine instead of a general fitness audience. Walked minutes are what count, not step counts.

## Operating Context

- Used several times a day in short visits: start a session, stop it, glance at progress.
- Often used mid-workday at a desk, so starting and stopping a session must be fast.
- A once-a-day morning check-in asks about soreness before the day's target is set.
- Step counts come from Apple Health (ring or watch). They undercount on a treadmill desk and are shown for reference only.

## Capabilities and Constraints

Built today:
- A 7-day build-up, then +15 minutes a day up to 4 hours, then 4 hours a day for good. The app has no last day: XP, levels and the streak keep counting.
- A daily limit each person sets on their own phone, from the plan pill (20 to 180 minutes, or none). The plan never asks for more, and holds at that level until the limit is changed.
- Wording that follows the phase: "Day 5 of 7" in the build-up, "Day 9" while the target is still growing, "Full plan" at the cap, "Your limit" when the limit sets the day.
- A timer for walking sessions ("bouts"). Stop asks before crediting a timer that looks forgotten (keep, change the length or discard), and a timer stopped within a minute records nothing.
- Two reminders while a walk is timed, as local notifications: one at the planned length, one when the timer looks forgotten.
- Logging a walk by hand for today or yesterday, and deleting a walk from today's card or, through the week strip, from yesterday.
- Morning soreness check-in that advances the plan or repeats the day. The app says why a day repeats, and the answer can be changed from the plan pill.
- XP (2 per minute, +25 per full bout, +100 per finished day), levels every 500 XP, and a streak of days with the target met.
- Today's steps read from HealthKit.
- Untimed walks spotted in Health (sustained steps, or a walking workout) are offered as a suggestion; once confirmed they count as minutes like any other session.
- The stamp-card look on the Today screen and the sheets, in light and dark, with an app icon and launch colour.
- Two themes, Pink gingham and Teal ink, chosen on each phone from the palette button at the top of the Today screen. Each has its own Home Screen icon.
- A "How it works" sheet, opened from the plan pill, with the rules in short and XP toward the next level.
- A save file that cannot be read is set aside, never overwritten, and the app says so once. It also says once if a save fails.
- Saved days follow the calendar date when the phone changes time zone.

Constraints:
- SwiftUI, iOS 17+. No backend, no SwiftData, no third-party packages unless a feature needs one.
- State is local JSON on each phone.
- Walked minutes are the source of truth for progress.

Open decisions:
- **Walking context.** The plan's notes no longer mention speeds or a treadmill, but the check-in still asks about shins and feet, which came from the treadmill-desk build-up. Whether that question suits outdoor and regular-treadmill walking has not been checked with her.
- **Vocabulary.** "walk" (the code says "bout"), "XP", "level", "streak" and "stamp card" are all open to change.

Decided:
- **Name.** The app is called Walkies (it was WalkQuest).
- **Use after the build-up.** Eddie plans to keep using the app once the build-up is over, so nothing in it may treat the build-up as the whole app.
- **The 7-day table (a default, open to revision).** Eddie said the build-up should be 7 days, not 9, and gave no new table. The default taken: the first seven days of the old table unchanged (40, 60, 75, 60 easy, 90, 120, 120 minutes), with the old days 8 and 9 dropped. After Day 7 the target grows by 15 minutes a day to 4 hours, in walks of 60 minutes or less. The numbers live in one place, `Walkies/Plan.swift`.
- **Pacing: a daily limit (a default chosen by the build, open to revision).** Nobody was asked how she wants to set her pace; the build took the smallest option so the work could go on. Each phone has an optional daily limit in minutes, off until it is set, so Eddie's plan is unchanged and no preference of hers is invented. The plan never asks for more than the limit. A day that reaches the limit is held: the plan stays on that day until the limit is raised or removed, then carries on from there. The limit is recorded on each day, so changing it never re-scores a day already walked. If she would rather pick a level, a number of walks or a different plan, this is the piece to replace; the rule is in `Walkies/Plan.swift`.
- **More than one programme, later.** Other programmes are expected (Eddie named a Couch-to-5K style one). The build-up is shaped as one `Programme` value so another can be added; there is no second programme and no picker yet.
- **Walk reminders (a default taken by the build, open to revision).** The two reminders for a timed walk are local notifications. The app asks for permission the first time Start is tapped, and carries on without them if the answer is no.
- **A finished day keeps its limit (a default taken by the build, open to revision).** Changing the daily limit after today's card is complete leaves today as it was walked; the new limit starts with the next day.
- **A stop under a minute records nothing (a default taken by the build, open to revision).** A timer stopped within 60 seconds is treated as a slip of the thumb: no walk, no XP.
- **Days follow the calendar date across time zones (a default taken by the build, open to revision).** A saved day keeps its calendar date when the phone moves to another time zone. Walks keep their real times.
- **Two themes, chosen per phone.** Each phone picks its look from the palette button beside the + button on the Today screen, and the choice is saved with that phone's data. "Pink gingham" is the girly-pop theme and stays the default. "Teal ink" is the second theme, for Eddie: the same stamp card in deep teal, bone and rust, with a serif display face, no bounce and no bows, hearts or loose sparkles, and its own Home Screen icon. Its look is a first proposal chosen without references from Eddie, so it is open to revision once he says what he likes.

## Brand Commitments

- Visual direction stated by Eddie: a cutesy "girly pop" style that his wife will love and that motivates her to use the app. This is binding for her experience and takes priority over a neutral or stock-iOS look.
- No existing logo, icon, palette or typeface is binding.

## Evidence on Hand

- Game rules: `Walkies/Progression.swift`. Plan data, the long-run ramp and the daily limit: `Walkies/Plan.swift`. Spotting untimed walks: `Walkies/WalkDetection.swift`. Walk reminders: `Walkies/WalkReminder.swift`.
- Current UI: `Walkies/TodayView.swift`, `Walkies/Sheets.swift`, both in the stamp-card look described in `DESIGN.md`, with per-screen briefs in `.impeccable/surfaces/`.
- Unit tests for the rules, the plan, the stamp card, the store, walk detection and walk reminders in `WalkiesTests/`. The main states can be seen in the simulator with `-demo` (listed in `CLAUDE.md`). One has no scenario: the check-in at a daily limit.
- Not yet tried on a real phone by either user.
- No visual references, mood boards, or examples of apps or brands Eddie's wife likes have been collected yet. Future work must not invent her preferences; ask for references.

## Product Principles

1. **Wanting to open it is the feature.** If the app is correct but she doesn't enjoy it, it has failed.
2. **Minutes walked are the truth.** Rewards follow time walked, never step counts.
3. **Each person sets their own pace.** The app encourages; it does not dictate one plan for both users.
4. **Where you walk doesn't matter.** Treadmill desk, treadmill, or outside all count the same.
5. **Small and private.** Two users, two phones, no backend. Add machinery only when a feature needs it.
