---
version: 1
slug: "walkies-todayview-swift"
primary_target: "Walkies/TodayView.swift"
related_targets: []
---

# Today screen: girly-pop theme

Scope: the Today screen (`Walkies/TodayView.swift`). Visitor mode: Operate. Status: brief confirmed by Eddie on 2026-11-30; first build done on 2026-11-30.

## Who and what for
- Eddie's wife (and Eddie, on the Teal ink theme) opening the app several times a day, often mid-work, to start or stop a walk and see how today is going.
- The screen must make the minutes walked today obvious and make starting a walk a single tap.

## Chosen direction: Stamp Card, Ribbon and Gingham
- A stamp-rally card: each planned walk is a stamp on today's card, filled from the minutes walked however many walks they took (small walks add up to a stamp), and a full card is the win.
- Pink gingham ground, a cream scallop-edged card, a red ribbon title, a bow on the card and on the Start button, sparkles, and garnet ink outlines throughout.
- Sailor Pluto appears as the garnet ink and the dark green second stamp colour; Hello Kitty as bows, thick outlines, and red and yellow accents. These are her stated references (with "pink").
- All art is original. Nothing copies Sailor Moon or Hello Kitty characters or logos.
- Sketch colours: pink #FF7FB0, cream #FFF4EC, garnet #6B1230, red #E8324F, yellow #FFD23F, dark green #17332E.
- Type: a chunky rounded display face for the title, numerals and button (Mochiy Pop One in the sketch); the system rounded font for everything else.
- The build matches the reference sketch of this composition. Considered and not chosen: Garnet and Gold (same card, dark garnet ground), Transformation Compact, Character Goods Catalog, Garnet Star Atlas.

## Layout, top to bottom
1. Ribbon title "Today", with two round buttons on the right: a palette button that opens the look choice (Pink gingham or Teal ink), then the + button for logging a walk by hand. The look has its own button so it can be found without being told where it is (Eddie, 2026-12-01).
2. A pill with the day and plan, such as "Day 4 of 7 · two 30-minute walks". The app carries on after the 7-day build-up: the pill then reads "Day 9 · three 50-minute walks" while the target grows, and "Full plan · four 60-minute walks" once it holds at 4 hours. It opens a small menu to change this morning's check-in answer, to set a daily limit in minutes, to set the day reminders ("Off", or "Walking done by 7 pm" to "11 pm") and, last, to open How it works; held at that limit, the pill reads "Your limit · three 20-minute walks". Under it, one short line when there is something to say: why the day repeats, the day's note, or what comes next once the card is full.
3. The card: large minutes numeral, "of 60 minutes walked", a candy-striped bar with a star marker, then one stamp slot per planned walk, filled in order from the day's minutes. Once the card is complete every planned stamp is full, whatever the number of walks.
4. Start walk button, which becomes Stop with a running timer.
5. Three tiles: Level, Day streak, Steps. The Steps tile is a button in every state, dash or number: it opens the "Your walking" sheet (VoiceOver hint "Shows your walking so far"). The old alert about Health access is gone; those words are in the sheet.
6. A week strip of mini stamps, one per day. Tapping a day lists its walks; yesterday's can be deleted there.

Everything fits one screen without scrolling on an iPhone 18 Pro Max at the default text size (Eddie's request). That rule is for the default case: an occasional state may scroll (Eddie, 2026-11-30). The one such state today is the suggested-walk card, shown under the Start walk button when Health saw a walk that wasn't timed. There is no separate list of walks: tapping a stamp shows the time and length of each walk in it, each with a Delete action, and tapping a day in the week strip shows that day's walks.

## Behaviour and motion
- Every planned walk has a slot from the start, so stamping never shifts the layout. Minutes past the target add stamps.
- Finishing a walk fills stamps with its minutes with a press-and-settle bounce and a haptic. Each stamp gets a different motif (bow, star, heart, sparkle).
- Filling the card triggers one bigger celebration.
- One motion rule for everything, and a plain crossfade when Reduce Motion is on.

## Stopping a forgotten timer
- Stop asks before crediting a timer that looks forgotten: keep all the minutes, change the length (the log sheet in timer mode), or discard the walk. Closing the dialog leaves the timer running.
- Pressing and holding Stop offers "Discard walk" at any time.
- The gold bow and the "Card complete!" badge follow the recorded walks, so a timer left running never shows a complete card.
- If the day changes while the app is open, the morning question appears straight away.

## States to design
- Before the morning check-in, no walks yet, mid-walk, a part-filled stamp, target met, and a repeated day.
- After the build-up: a day while the target is still growing, the full plan (day 20 or day 200 must read the same), and a full card in each, which never promises a bigger target once there isn't one.
- More minutes than the plan, and days with a different number of slots.
- Dark Mode and large text sizes.

## Boundaries
- The rules in `Progression` and the stored data stay as they are.
- Colours, fonts and decorations go through a theme layer. A second theme, Teal ink, uses it; `DESIGN.md` lists what it changes.
- Standard iOS controls and sheets underneath; the ornament is styling, not custom navigation.

## Unresolved decisions
- Defaults taken for the first build, not yet confirmed by Eddie: the UI says "walk" instead of "bout"; the Level tile carries a small XP bar; the Steps tile stays; the week strip shows the last seven days.
- Check-in and log sheets: covered by their own brief, `walkies-sheets-swift.md`.

## Direction contract

THESIS: Today is a stamp-rally card. Every walk presses a stamp and a full card is the win. It refuses the fitness-app arrangement of a progress ring over a grey grouped list.

OWN-WORLD: Pink gingham ground; a cream card with a scalloped top edge, one even garnet ink outline and a solid garnet drop; a red ribbon title; red bows; scallop-edged stamps in red, dark green and garnet; a yellow star marker; Mochiy Pop One for display, SF Rounded for everything else. Dark appearance swaps the ground to deep garnet.

STORY: She sees how many minutes she has walked, sees which stamp is next, and taps Start walk. Stopping presses the stamp. Filling the card celebrates.

FIRST VIEWPORT: Ribbon "Today" top left, the palette button and + top right. Plan pill beneath. The card fills the width: minutes numeral at display scale, candy-striped bar with star, then the row of stamp slots. Full-width Start walk button with a bow directly under the card. Three tiles, then the seven-day strip. Signature interaction: the stamp press, a quick overshoot-and-settle with a haptic; the same spring drives every other movement, and Reduce Motion gets a crossfade.

FORM: Stamp rally card, position 5 of 7 on the grounded list, decorated at the user's steer; seed:803b0a89a814dca0.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
