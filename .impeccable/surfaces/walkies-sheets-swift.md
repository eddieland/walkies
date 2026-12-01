---
version: 1
slug: "walkies-sheets-swift"
primary_target: "Walkies/Sheets.swift"
related_targets: []
---

# Sheets: morning check-in, log a walk, How it works and Your walking

Scope: the sheets in `Walkies/Sheets.swift` (the check-in, log a walk, and How it works, which was added later and is Read mode), and the line shown on Today behind the check-in. Visitor mode: Operate. Status: written on 2026-11-30 from the agreed MVP plan. Eddie asked not to be interviewed for this pass, so the open choices below were taken by judgement and are listed under "Unresolved decisions".

## Who and what for
- Either of them, once each morning, answering one question that decides whether today moves up a day or repeats. It must be readable half awake, in Dark Mode and at large text sizes, and a wrong tap must not be the likely tap.
- Either of them, now and then, adding a walk that was not timed, or correcting a timer that was left running. It should take a few seconds: set the minutes, set when it ended, add it.

## Direction
The sheets are part of the stamp-rally world on Today, not a separate stock form.
- They stay standard iOS sheets (medium and large sizes, drag indicator, swipe to close where closing is allowed). Only the background and the contents are styled.
- Background: the same gingham as Today, fully opaque.
- Title: the red ribbon from Today, one size smaller, top left.
- Top right, where Today has its round + button: a round close button on the log sheet. The check-in cannot be closed, so that corner holds a small drawn stamp with a bow instead.
- Content sits on one cream card, built like the suggestion card (22 corners, 3 outline, no slab). Everything on the card is garnet.
- The scalloped edge stays reserved for the stamp card and stamps.

## Morning check-in
1. Ribbon "Morning check-in" and the stamp.
2. Card: the question in bold body text, then "Tired muscles don't count." in the quieter green.
3. "Feeling fine" as the filled in-card button and "Still sore" as the outlined one, both full width and at least 44 tall.
4. Under the buttons, one line that says what "Still sore" does: "If you're still sore, today repeats Day N." On the full plan the answer cannot change the target, so the line says "Today's target is the same either way."

The yellow is not used here: nothing has been won yet.

## Log a walk
1. Ribbon "Log a walk" and the close button.
2. Card: a large minutes numeral in the display font between a round minus and a round plus. Each tap moves it by 1 and holding a button repeats. It starts at today's planned walk length, or at the suggested length when adjusting a walk Health spotted.
3. Dotted line, then "Ended at" with the standard day control and time control, limited to yesterday and today up to now. A walk is filed under the day it starts, so a walk that ended just after midnight yesterday is moved later until it starts yesterday.
4. Under the card, on the gingham: the main sticker button "Add walk", on its slab. It reads "Add to yesterday" when the walk will be filed under yesterday, since that card is not on screen.

### Timer mode
Opened when a timer looks forgotten and she chooses to change its length.
- Ribbon "How long?".
- The card says how long the timer has run, then the same minutes control. It cannot go above the time the timer ran. There is no date.
- "Save walk" as the main button. "Discard walk" as plain words under it.
- Closing the sheet leaves the timer running.

## How it works
Opened from the bottom of the plan pill's menu. Visitor mode: Read. It is a short reference for someone who will never see the README, not a tutorial, and it is never shown unasked.
1. Ribbon "How it works" and the close button. It opens at full height, since it is a page of reading.
2. One card. At the top, where she stands: a yellow scalloped stamp with a star, "Level N" in the display font, the bar from the Level tile, and the live figure in the quieter green: "240 of 500 XP toward Level 4". This is the only place the XP amount is shown. Yellow is allowed here because it marks progress.
3. Seven rows under dotted lines: Stamps, Mornings, Fixing a walk, XP and levels, Streak, Day reminders, Changing things. Each is a bold title and one or two plain sentences in body type. A small stamp picture from the theme's `motifs` sits beside each title, taken in the card's order.
4. Every number in the words comes from `Progression` (`HowItWorks.lines`), so the sheet cannot disagree with the rules.

At accessibility text sizes the stamp and the row pictures go, the text takes the full width and the sheet scrolls. At the default size the seven rows are a little taller than one iPhone 18 Pro Max screen, so the last row, Changing things, is reached by scrolling.

## Your walking
Opened from the Steps tile on Today and from "Your walking" in the plan pill's menu, above "How it works". Visitor mode: Read. It says what her walking has added up to and what her own figures are linked to. It is never shown unasked, and it stores nothing: Health is read each time it opens. The rule, the numbers and every sentence are in `Walkies/WalkingGains.swift`.
1. Ribbon "Your walking" and the close button. Full height, like How it works.
2. One card. At the top: a yellow scalloped stamp with shoe prints, the minutes walked as a display numeral with "minutes" beside it, and under it in the quieter colour "20 hours 40 minutes, on 18 days, since 12 November." Under an hour the line starts at the days ("On 1 day, since 12 November."), since the numeral has already said the minutes. Once the first day is in an earlier year the date carries its year ("since 12 November 2026."). Under it, in the same quiet style, "This week: 410 minutes, up from 290 in your first week." from 13 days after the start (when the two weeks first don't overlap), only when this week is the bigger. Before the first walk: "0 minutes" and "Your first walk starts this page." Yellow is allowed because the minutes are progress.
3. Dotted line, then "Steps a day" in the display font. Two bars built like the level bar, scaled to the larger figure: "Before Walkies" in the quieter colour and "Since you started" in the accent ("Last 4 weeks" once there are more than 28 days; "So far (3 days)" while there are fewer than seven counted days; past 28 days that reads "Last 4 weeks (3 days)" and the sentence says Health has counted too few days lately to compare, since it is a gap in Health and not a new start). Each has its figure at the right. Then one bold sentence for the state, and a footnote in the quieter colour whenever a bar shows. With fewer steps the footnote stops after "Today isn't counted.", because the sentence above it has already said steps run low at a treadmill desk. Fewer steps gets no warning colour and no celebration; the sentence points to the minutes. With no steps at all there are no bars, and the sentence says Health has no steps from earlier days (today's steps, on the tile, are never counted here) and where to turn Health access on. While Health is being read: "Reading Health…".
4. Dotted line, then "What your figures are linked to": up to six rows in the How it works row style (a stamp picture, her own figure as the bold title, such as "+2,700 steps a day", "152 hours walked" or "Walked on all 7 of the last 7 days", then what that amount is linked to; the figures under the bars and in the total line are not repeated in the row text) with the source under each as a smaller line in the quieter colour. Then a dotted line and the closing line, small and quiet: "Each line is from published research or guidance. Not a promise about you, and not medical advice." This whole part, closing line included, shows only once at least one row qualifies: it is left out before the first walk, and also when there are walks but no row yet (for example a first walk under an hour with steps still too soon to compare).
5. The row sentences were checked against their sources. Do not reword them, and do not add claims, calories or weight. A row only names a figure she has reached; which rows show, and their thresholds, are in `PRODUCT.md` under "Your walking sheet".

At accessibility text sizes the stamp and the row pictures go and each bar's figure sits under its label. At the default size the sheet scrolls once the benefits show.

VoiceOver: the minutes block is one element; the bars, the sentence and the footnote are one element that reads both figures; the two headings are headers; each row (figure, sentence and source) is one element; the week line is read with the minutes.

## Behind the check-in
Today shows its ribbon and one line on the gingham: "Answer one question to set today's target." On the full plan the answer no longer sets the target, so the line reads "Answer one question to start today's card." No system symbol, no second sunrise. The line shows only when a check-in is due: on the very first launch there is no question, so for the moment before Day 1 appears the screen shows the ribbon alone.

## States to check
- Check-in and log in light, Dark Mode and a large text size.
- How it works (`-demo how`) in both themes, light, Dark Mode and an accessibility text size.
- Your walking in both themes: steps up (`-demo gains`, every row and the week line; also in Dark Mode and at an accessibility text size), up a little (`gains-small`, the 500-step row), about the same (`gains-flat`), down (`gains-down`), the first week (`gains-soon`, the days row counted over the days since the start, no weeks row and no week line), the first day (`gains-first`), no steps from before (`gains-nohistory`) and no steps at all (`gains-none`).
- The largest accessibility text size: the title row and the minutes control stop growing at the second accessibility size, and the day and time controls stack.
- Log with a suggestion (starts from its minutes and time), and timer mode.
- 1 minute (minus disabled), the top of the range (plus disabled), and "1 minute" singular.
- VoiceOver: the minutes control is one adjustable element.

## Boundaries
- Rules stay in `Store` and `Progression`. The sheet calls `checkIn`, `logBout`, `stopBout(creditingMinutes:)` and `discardBout`.
- Colours, fonts and motion come from the theme so Eddie's theme can re-skin both sheets.
- The standard date control keeps a light appearance because the card stays light in Dark Mode.

## Unresolved decisions
- Wording of the question and of the "repeats Day N" line.
- A walk can be logged for today or yesterday only.
- The close button on timer mode keeps the timer running. Discard has no second confirmation.
- How it works: the seven rows and their wording were chosen without Eddie; it has no first-launch showing.
- Your walking: its name, both ways in, the sizes of the type and the bar colours were chosen without Eddie. The product choices are listed in `PRODUCT.md` under "Your walking sheet".
- The stamp in the check-in's corner is decoration; if it reads as a button on a phone, replace it with sparkles.
