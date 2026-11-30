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
- Wording that follows the phase: "Day 5 of 7" in the build-up, "Day 9" while the target is still growing, "Full plan" at the cap.
- A timer for walking sessions ("bouts"), plus manual logging and deletion.
- Morning soreness check-in that advances the plan or repeats the day.
- XP (2 per minute, +25 per full bout, +100 per finished day), levels every 500 XP, and a streak of days with the target met.
- Today's steps read from HealthKit.
- Untimed walks spotted in Health (sustained steps, or a walking workout) are offered as a suggestion; once confirmed they count as minutes like any other session.

Constraints:
- SwiftUI, iOS 17+. No backend, no SwiftData, no third-party packages unless a feature needs one.
- State is local JSON on each phone.
- Walked minutes are the source of truth for progress.

Open decisions:
- **Pacing.** Eddie's wife controls her own pacing. The current plan is one hard-coded table tuned for Eddie's treadmill-desk build-up; how each user sets or adjusts their own plan is not designed yet.
- **Walking context.** The plan's copy and notes assume a treadmill desk (speeds, shin and arch soreness). These need to work for outdoor and regular-treadmill walking too.
- **Vocabulary.** "bout", "XP", "level", "streak" and "quest" are all open to change.

Decided:
- **Name.** The app is called Walkies (it was WalkQuest).
- **Use after the build-up.** Eddie plans to keep using the app once the build-up is over, so nothing in it may treat the build-up as the whole app.
- **The 7-day table (a default, open to revision).** Eddie said the build-up should be 7 days, not 9, and gave no new table. The default taken: the first seven days of the old table unchanged (40, 60, 75, 60 easy, 90, 120, 120 minutes), with the old days 8 and 9 dropped. After Day 7 the target grows by 15 minutes a day to 4 hours, in walks of 60 minutes or less. The numbers live in one place, `Walkies/Plan.swift`.
- **More than one programme, later.** Other programmes are expected (Eddie named a Couch-to-5K style one). The build-up is shaped as one `Programme` value so another can be added; there is no second programme and no picker yet.
- **Themes, hers first.** The look is swappable per phone. The girly-pop theme is designed and built first; a second theme for Eddie comes later.

## Brand Commitments

- Visual direction stated by Eddie: a cutesy "girly pop" style that his wife will love and that motivates her to use the app. This is binding for her experience and takes priority over a neutral or stock-iOS look.
- No existing logo, icon, palette or typeface is binding.

## Evidence on Hand

- Game rules: `Walkies/Progression.swift`, plan data: `Walkies/Plan.swift`.
- Current UI: `Walkies/TodayView.swift`, `Walkies/Sheets.swift`, both in the stamp-card look described in `DESIGN.md`.
- No visual references, mood boards, or examples of apps or brands Eddie's wife likes have been collected yet. Future work must not invent her preferences; ask for references.

## Product Principles

1. **Wanting to open it is the feature.** If the app is correct but she doesn't enjoy it, it has failed.
2. **Minutes walked are the truth.** Rewards follow time walked, never step counts.
3. **Each person sets their own pace.** The app encourages; it does not dictate one plan for both users.
4. **Where you walk doesn't matter.** Treadmill desk, treadmill, or outside all count the same.
5. **Small and private.** Two users, two phones, no backend. Add machinery only when a feature needs it.
