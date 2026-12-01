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
- Two reminders while a walk is timed, as local notifications: one when the stamp being filled is full (counting earlier walks' minutes in it), one when the timer looks forgotten.
- Day reminders, as local notifications: a morning line at 8:00 with the day's walks on a day the app has not been opened, a nudge at 13:00 if the card is not full, and one warning before it gets too late to finish by the hour she chose (9 pm unless changed). They are on by default and are turned off, or given another finish time, from the plan pill.
- Small walks add up to bigger ones: the stamps are the planned walks, filled in order from the day's minutes, so four 15-minute walks fill a 60-minute stamp and one 2-hour walk fills two. XP, the card, the target and the reminders depend only on the minutes, never on how they were split. Time two walks share (a walk logged by hand over a timed one) counts once.
- Logging a walk by hand for today or yesterday, and deleting a walk from today's card or, through the week strip, from yesterday.
- Morning soreness check-in that advances the plan or repeats the day. The app says why a day repeats, and the answer can be changed from the plan pill.
- XP (2 per minute of the day's total, +25 per full stamp, +100 per finished day), levels every 500 XP, and a streak of days with the target met.
- Today's steps read from HealthKit.
- Untimed walks spotted in Health (sustained steps, or a walking workout) are offered as a suggestion; once confirmed they count as minutes like any other session.
- The stamp-card look on the Today screen and the sheets, in light and dark, with an app icon and launch colour.
- Two themes, Pink gingham and Teal ink, chosen on each phone from the palette button at the top of the Today screen. Each has its own Home Screen icon.
- A "How it works" sheet, opened from the plan pill, with the rules in short and XP toward the next level.
- A "Your walking" sheet, opened from the Steps tile or the plan pill: the minutes walked with Walkies, Health's typical daily steps before the first Walkies day beside the days since, a line setting this week's minutes beside her first week's, and up to six rows built from her own figures (her step gain, where her steps sit now, hours walked, days walked among the last 7, walks today, weeks walked), each with a sourced sentence on what that amount is linked to.
- A save file that cannot be read is set aside, never overwritten, and the app says so once. It also says once if a save fails.
- Saved days follow the calendar date when the phone changes time zone.
- An Apple Watch app: today's stamp card, minutes of the target and the plan's words, Start and Stop with a live timer, the forgotten-timer question, and the morning check-in. The phone keeps the data; the watch shows what the phone last sent and sends its taps back.
- A watch-face complication: minutes walked against today's target (a ring, a line with the plan's words and a bar, one line of text, or a corner gauge), with a running timer ticking and counted in. Tapping it opens the watch app.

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
- **Day reminders (defaults taken by the build, open to revision).** Nobody was asked how either of them wants to be reminded. The build took these so the work could go on; the rule and its numbers are in `Walkies/DayReminder.swift`.
  1. They are on by default, so a phone that already allowed walk reminders starts getting them after the update, with no announcement.
  2. The day ends for walking at 9 pm. "Walking done by" (7 to 11 pm) is the only setting, and each phone has its own.
  3. One "Day reminders" picker in the plan pill's menu holds both off and the finish time. There is no bell button and no new sheet.
  4. The morning line is fixed at 8:00 and the nudge at 13:00, with no setting for either.
  5. The morning line and the nudge are silent. Only the low-on-time warning makes a sound.
  6. A day gets no morning line once the app has been opened and checked in that day, because the screen has already shown the target.
  7. There is one nudge a day, on any card that is not full. It is skipped within 90 minutes of a walk, or when the warning is due within the hour. It leads with the target, not with what is missing.
  8. Someone who always walks in the evening still gets the 13:00 nudge every day. No rule learns her habit.
  9. The warning fires 30 minutes before the last moment the remaining walks still fit, allowing 10 minutes of rest between walks, and names that last start time.
  10. There is one warning a day. Its time counts the minutes walked up to it, including the part of a walk still going then, so one long walk moves it as the same minutes in two walks would. A walk after it does not bring another, and nothing is fired late. The one exception: adding an earlier walk afterwards can bring one more, with the corrected minutes. That includes a walk logged afterwards that started a little before the warning.
  11. A morning line states the target the check-in would give when the app was last open. A walk added to yesterday afterwards, or a timer left running overnight, can change it. That is accepted.
  12. When tomorrow's target depends on the soreness answer, the line says "if your legs feel fine" and uses the feeling-fine target. The warning is timed for whichever answer needs the earlier start.
  13. Unopened days assume no minutes, because Health is not read in the background. The warning says "Nothing on today's card yet" and offers "Add a walk you've done".
  14. Reminders are set for today and the next three days only. The third unopened morning says Walkies will stay quiet until it is opened, and then it is.
  15. No notification mentions the streak, XP or a missed day.
  16. Tapping a notification just opens the Today screen. There are no action buttons, and nothing shows while the app is in front.
  17. Permission is asked at the first Start tap, after the morning check-in is answered, and when a reminder option is picked; never at launch. A fresh phone that does not tap Start gets no day reminders on its first day.
  18. A phone that said no to notifications is not told so in the app, and there is no link to Settings. "How it works" says they need to be allowed.
  19. Clock times in the words and the picker are English 12-hour ("9 pm"), whatever the phone's setting.
  20. Minutes left count to the full target, matching the numeral on the card, although the card fills at 90%.
  21. Turning day reminders off leaves the two walk-timer reminders on.
  22. A total that is a whole number of hours is said in hours in the morning line and the warning ("4 hours in all", "to fit 2 hours in"). The nudge keeps both figures in minutes ("60 of 120 minutes walked").
- **Your walking sheet (defaults taken by the build, open to revision).** Nobody was asked how the benefits of walking should be shown. The build took these so the work could go on; the rule, its numbers and the sentences are in `Walkies/WalkingGains.swift`.
  1. The sheet is called "Your walking". It is opened from the Steps tile, which is now always a button, and from "Your walking" in the plan pill's menu, above "How it works". Nothing was added to the Today screen.
  2. Steps are compared over two windows: the 28 days before the first Walkies day, and the days since it, at most the latest 28 (then the bar reads "Last 4 weeks").
  3. The figure for a window is the median day, so one long hike or one day in bed does not move it, rounded to the nearest 100. Days with no steps are left out, never counted as zero.
  4. A window needs 7 counted days. With fewer since the start the sheet says the comparison settles after a week, or, once the start is more than 28 days back, that Health has counted too few days lately to compare; with fewer before it says Health has too little to compare with.
  5. A change smaller than 500 steps, or than 10% of the before figure, reads as "about the same".
  6. Today's steps are never counted, because the day is not over. Today's walks do count: in the week line and the rows.
  7. Nothing is stored. Health is read each time the sheet opens, and the saved file is unchanged.
  8. "What your figures are linked to" (first called "What it's good for") is about her own effort, not general statements (Eddie, after the first version: "I was hoping for my specifics based on _my_ level-of-effort, not just generic things."). Each row leads with her figure and then says what that amount is linked to. Every row that qualifies shows, in this order, at most six, and none before the first walk:
     - Step gain, when steps are up: 1,000 or more a day ("+2,700 steps a day", with the 15% early-death figure), or 500 to 999 (the 7% heart-disease figure). The bars above already show both figures, so the row does not repeat them. Banach 2023.
     - Where her steps sit now, one at most: a typical day of 7,000 or more ("Past 7,000 a day" when steps are up from a before figure under 7,000, otherwise "About 7,400 a day"), or else steps up past 5,000 from below ("Past 5,000 a day"). "Past" is said only when steps are up: when the sentence above says "about the same", a row saying she has crossed a level would contradict it. Ding 2025.
     - Time walked, from 60 minutes in all ("20 hours walked"). WHO 2020.
     - Regular days, from 3 days with a walk among the last 7 ("Walked on all 7 of the last 7 days"). In the first week only the days since the start count ("Walked on all 6 of your first 6 days"), so no day before she started reads as missed. Pearce 2022.
     - Walks today, from 2 ("2 walks today"). The finding is a same-day effect of breaking up sitting, so the figure is today's walks, not a running total; the row is gone on a day with fewer than two. Buffey 2022.
     - Weeks of walking, from 4 whole weeks with a walk, counted in 7-day weeks from the first day that are over, with at least 12 days walked in the last 28 ("6 weeks of walking"). Weeks off are not counted, so a long break never inflates the figure. Murtagh 2015 (Preventive Medicine 72:34-43, PubMed 25579505), checked on PubMed: walking for 4 weeks or more raised aerobic fitness in people who were inactive.
  9. Every row names its source, says what published research or guidance found, and promises nothing about her. The closing line says the same: "Each line is from published research or guidance. Not a promise about you, and not medical advice." A row never names a figure she has not reached. Calories were left out on purpose (treadmill-desk energy figures are the most tempting and the least useful), and nothing mentions weight or a missed day.
  10. Steps defer to minutes: when steps are flat or down the sheet says so plainly, with no warning colour, and points to the minutes walked, because steps run low at a treadmill desk. That is said once: with fewer steps the footnote under the sentence leaves it out.
  11. The date in "since 12 November" carries its year once the first day is in an earlier year.
  12. With no steps in either window the sheet says Health has no steps "from earlier days", because the Steps tile may be showing today's.
  13. Under the total line: "This week: 410 minutes, up from 290 in your first week." The first week is the 7 days from the first day; this week is the week strip's 7 days. It shows from 13 days after the start (the fourteenth day), the first day the two weeks don't overlap, and only when this week is the bigger. It is never said as a fall.
- **A finished day keeps its limit (a default taken by the build, open to revision).** Changing the daily limit after today's card is complete leaves today as it was walked; the new limit starts with the next day.
- **Small walks add up (Eddie: "Multiple small walks must sum cleanly to bigger walks.").** The details are defaults taken by the build, open to revision; the rule is in `Walkies/Progression.swift` and `Walkies/StampCard.swift`.
  1. Each planned walk is a stamp, filled in order from the day's minutes. A planned stamp is full at 90% of the minutes up to its end, so the last one fills just as the card does. Minutes past the target add stamps one walk long, each full at 90% of its own length.
  2. XP is 2 per whole minute of the day's total, rounded down once, plus 25 per full stamp. On a day within its plan this is at least what the old per-walk rule gave, so such a day already walked lost no XP. Two cases can lose a little: walks that overlapped, which now count once, and walks past the plan each cut just short, which now need 90% of an extra stamp's own length.
  3. A stamp lists every walk whose minutes went into it, so tapping it can delete any of them; a long walk is in each stamp it filled.
  4. The timed-walk reminder comes when the stamp being filled is full, counting what earlier walks put in it ("That fills your stamp."). The forgotten-timer check still uses one planned walk.
  5. Untimed walks Health spots are still offered only from 10 minutes, so several short untimed walks are not suggested; they can be added by hand.
- **A stop under a minute records nothing (a default taken by the build, open to revision).** A timer stopped within 60 seconds is treated as a slip of the thumb: no walk, no XP.
- **Days follow the calendar date across time zones (a default taken by the build, open to revision).** A saved day keeps its calendar date when the phone moves to another time zone. Walks keep their real times.
- **Watch app (defaults taken by the build, open to revision).** Eddie asked for a watchOS companion. The build took these so the work could go on; the rules are in `Walkies/WatchSync.swift`.
  1. The phone is the single source of truth. The watch keeps a copy of the last snapshot the phone sent and the taps not yet answered, nothing else. There is no backend.
  2. A tap on the watch counts from the moment it was tapped, however late it reaches the phone. The phone checks it again: a second copy, a tap that arrives after a later one, a Start while a timer runs, a Stop for a timer that is no longer running and a check-in the phone isn't asking do nothing. So does a Start, Stop or Discard tapped before the timer was last started, stopped or discarded on the phone (a late Start must not begin a timer nobody is walking with), and a check-in that reaches the phone on a later day than it was tapped, or after a later card exists.
  3. Until the phone answers, the watch shows what the tap should do and says "Waiting" beside the clock. A tap the phone hasn't answered in 24 hours is dropped.
  4. Stop asks on the watch when the phone would ask: past twice the planned walk or 90 minutes, or after midnight. The watch offers "Keep N min" and "Discard walk"; changing the length stays on the phone. Keep records the walk up to the moment Keep was tapped, seconds and all, as "Keep all" does on the phone. A plain Stop that reaches the phone after the timer looks forgotten is not credited: the timer stays running for the phone to ask about.
  5. The watch shows the look chosen on the phone, in its dark colours. It has no look button of its own, and its icon is the Teal ink picture whichever look the phone uses (watchOS has no alternate icons). Eddie chose Teal ink for it on 2026-12-01. Teal ink's display face is the system serif on the watch.
  6. The watch has no step count, HealthKit, workout session or notifications of its own; the phone's notifications already reach the watch. Logging, deleting and changing a walk, the daily limit, the reminders, "Your walking" and "How it works" stay on the phone.
  7. The watch says to open Walkies on the iPhone before the phone has ever sent anything, and when the last snapshot is from an earlier day (so it never guesses today's check-in).
  8. On a watch under 240 points tall (40 to 44mm) the card is drawn tighter and the stamps have no minutes under them, so Start and Stop stay in view. The check-in's second answer needs a scroll on those watches.
  9. The complication shows what the watch app last showed, including taps the phone hasn't answered yet. It counts a running timer's minutes in the total, but shows the card as done only once the recorded walks fill it, as the phone does (a timer may yet be discarded). It uses the look's colours (gold once the card is full); a face that tints complications keeps the shapes. With no card it says to open Walkies on the iPhone, or "Check in" when the phone is asking. It redraws each minute while a timer runs (for up to an hour at a time) and at midnight. When something on the phone changes what the face shows (a timer started or stopped there, a walk added or removed, a check-in, the look), the phone wakes the watch app in the background to redraw it, within the daily allowance watchOS gives; past that, the face catches up when the watch app is next opened.
  10. Level and streak sit below the button, reached by scrolling.
- **Two themes, chosen per phone.** Each phone picks its look from the palette button beside the + button on the Today screen, and the choice is saved with that phone's data. "Pink gingham" is the girly-pop theme and stays the default. "Teal ink" is the second theme, for Eddie: the same stamp card in deep teal, bone and rust, with a serif display face, no bounce and no bows, hearts or loose sparkles, and its own Home Screen icon. Its look is a first proposal chosen without references from Eddie, so it is open to revision once he says what he likes.

## Brand Commitments

- Visual direction stated by Eddie: a cutesy "girly pop" style that his wife will love and that motivates her to use the app. This is binding for her experience and takes priority over a neutral or stock-iOS look.
- No existing logo, icon, palette or typeface is binding.

## Evidence on Hand

- Game rules: `Walkies/Progression.swift`. Plan data, the long-run ramp and the daily limit: `Walkies/Plan.swift`. Spotting untimed walks: `Walkies/WalkDetection.swift`. Walk reminders: `Walkies/WalkReminder.swift`. Day reminders: `Walkies/DayReminder.swift`.
- Current UI: `Walkies/TodayView.swift`, `Walkies/Sheets.swift`, both in the stamp-card look described in `DESIGN.md`, with per-screen briefs in `.impeccable/surfaces/`.
- Unit tests for the rules, the plan, the stamp card, the store, walk detection, the Your walking sheet's rule, walk reminders and day reminders in `WalkiesTests/`. The main states can be seen in the simulator with `-demo` (listed in `CLAUDE.md`). One has no scenario: the check-in at a daily limit.
- Not yet tried on a real phone by either user.
- No visual references, mood boards, or examples of apps or brands Eddie's wife likes have been collected yet. Future work must not invent her preferences; ask for references.

## Product Principles

1. **Wanting to open it is the feature.** If the app is correct but she doesn't enjoy it, it has failed.
2. **Minutes walked are the truth.** Rewards follow time walked, never step counts.
3. **Each person sets their own pace.** The app encourages; it does not dictate one plan for both users.
4. **Where you walk doesn't matter.** Treadmill desk, treadmill, or outside all count the same.
5. **Small and private.** Two users, two phones, no backend. Add machinery only when a feature needs it.
