# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

Two people, weighted equally: Eddie and his wife. Each runs the app on their own iPhone with their own data. There is no account, sharing, or backend between them.

Both are building a walking habit. Either of them may walk at a treadmill desk while working, on a regular treadmill, or outdoors, and the app should not care which.

Eddie builds and maintains the app. His wife is a user, not a developer, so nothing may depend on reading the README or knowing how the rules work internally.

## Product Purpose

Walkies turns a walking build-up into a small daily game: a target for the day, timed walking sessions, and rewards (XP, levels, a streak) for meeting it.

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
- A 9-day build-up plan, then a ramp of +15 min/day up to 4 hours.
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
- **Name.** The app is called Walkies (it was WalkQuest). The bundle ID, the saved file and the code still use the old name, so existing installs keep their data.
- **Themes, hers first.** The look is swappable per phone. The girly-pop theme is designed and built first; a second theme for Eddie comes later.

## Brand Commitments

- Visual direction stated by Eddie: a cutesy "girly pop" style that his wife will love and that motivates her to use the app. This is binding for her experience and takes priority over a neutral or stock-iOS look.
- No existing logo, icon, palette or typeface is binding.

## Evidence on Hand

- Game rules: `WalkQuest/Progression.swift`, plan data: `WalkQuest/Plan.swift`.
- Current UI: `WalkQuest/TodayView.swift`, `WalkQuest/Sheets.swift`, both in the stamp-card look described in `DESIGN.md`.
- No visual references, mood boards, or examples of apps or brands Eddie's wife likes have been collected yet. Future work must not invent her preferences; ask for references.

## Product Principles

1. **Wanting to open it is the feature.** If the app is correct but she doesn't enjoy it, it has failed.
2. **Minutes walked are the truth.** Rewards follow time walked, never step counts.
3. **Each person sets their own pace.** The app encourages; it does not dictate one plan for both users.
4. **Where you walk doesn't matter.** Treadmill desk, treadmill, or outside all count the same.
5. **Small and private.** Two users, two phones, no backend. Add machinery only when a feature needs it.
