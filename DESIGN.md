---
name: Walkies
description: A stamp-rally card on pink gingham. Every walk presses a stamp, and a full card is the win.
colors:
  ground: "#FF7FB0"
  ground-dark: "#4A0E2A"
  check: "rgba(255, 255, 255, 0.22)"
  check-dark: "rgba(255, 255, 255, 0.06)"
  card: "#FFF4EC"
  card-dark: "#FFE9EF"
  ink: "#6B1230"
  on-ground: "#6B1230"
  on-ground-dark: "#FFD9E6"
  outline: "#6B1230"
  outline-dark: "#E9B949"
  base: "#6B1230"
  base-dark: "#2A0716"
  accent: "#E8324F"
  on-accent: "#FFFFFF"
  accent-alt: "#17332E"
  gold: "#FFD23F"
  stripe: "#FF7FB0"
  paper: "#FFFFFF"
  track: "#FFD3E2"
  track-dark: "#F8CBDA"
  wash: "rgba(255, 244, 236, 0.4)"
  wash-dark: "rgba(0, 0, 0, 0.32)"
  button-fill: "#6B1230"
  button-fill-dark: "#FF7FB0"
  button-label: "#FFFFFF"
  button-label-dark: "#4A0E2A"
  button-motif: "#FF7FB0"
  button-motif-dark: "#6B1230"
typography:
  display:
    fontFamily: "Mochiy Pop One, ui-rounded, sans-serif"
    fontSize: "72px"
    fontWeight: 400
  headline:
    fontFamily: "Mochiy Pop One, ui-rounded, sans-serif"
    fontSize: "28px"
    fontWeight: 400
  title:
    fontFamily: "Mochiy Pop One, ui-rounded, sans-serif"
    fontSize: "22px"
    fontWeight: 400
  body:
    fontFamily: "SF Pro Rounded, ui-rounded, system-ui, sans-serif"
    fontSize: "15px"
    fontWeight: 700
  body-sm:
    fontFamily: "SF Pro Rounded, ui-rounded, system-ui, sans-serif"
    fontSize: "13px"
    fontWeight: 600
  label:
    fontFamily: "SF Pro Rounded, ui-rounded, system-ui, sans-serif"
    fontSize: "12px"
    fontWeight: 800
rounded:
  ribbon: "8px"
  strip: "20px"
  tile: "22px"
  card: "28px"
  pill: "999px"
spacing:
  tile-gap: "10px"
  stamp-gap: "12px"
  screen-margin: "16px"
  card-padding: "18px"
  section: "20px"
  card-top: "34px"
components:
  button-start:
    backgroundColor: "{colors.button-fill}"
    textColor: "{colors.button-label}"
    typography: "{typography.title}"
    rounded: "{rounded.pill}"
    height: "64px"
  button-stop:
    backgroundColor: "{colors.accent}"
    textColor: "#FFFFFF"
    typography: "{typography.title}"
    rounded: "{rounded.pill}"
    height: "64px"
  button-round:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    rounded: "{rounded.pill}"
    size: "46px"
  button-confirm:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.card}"
    typography: "{typography.body}"
    rounded: "{rounded.pill}"
    height: "44px"
    padding: "0 16px"
  ribbon-title:
    backgroundColor: "{colors.accent}"
    textColor: "#FFFFFF"
    typography: "{typography.headline}"
    rounded: "{rounded.ribbon}"
    padding: "8px 34px 8px 18px"
  pill-plan:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    typography: "{typography.body}"
    rounded: "{rounded.pill}"
    padding: "5px 12px"
  card-stamp:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    rounded: "{rounded.card}"
    padding: "34px 18px 20px"
  tile:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    typography: "{typography.title}"
    rounded: "{rounded.tile}"
    padding: "12px 6px"
  week-strip:
    backgroundColor: "{colors.wash}"
    textColor: "{colors.on-ground}"
    typography: "{typography.label}"
    rounded: "{rounded.strip}"
    padding: "10px 8px"
  badge-complete:
    backgroundColor: "{colors.gold}"
    textColor: "{colors.ink}"
    rounded: "{rounded.pill}"
    padding: "7px 12px"
---

# Design System: Walkies

This file describes the look of the app as it was actually built, so that new screens match it. Most of it covers the first theme, `Theme.girlyPop` ("Pink gingham" in the app). The second theme, `Theme.tealInk` ("Teal ink"), shares the shapes, layout and rules below and changes the colour values, the fonts, the motion and a few decorations; its own section, "Second Theme: Teal Ink", lists exactly what differs. Each phone picks its look from the round palette button at the top of the Today screen.

Sizes are iOS points. They are written as `px` in the block above only because the file format asks for it.

## Overview

**Creative North Star: "The Stamp Rally Card"**

Today is a paper stamp card, like the ones you carry around a stamp rally. Each planned walk has an empty slot waiting on the card. Finishing a walk presses a stamp into its slot, and a full card is the win. Everything sits on pink gingham, like a picnic cloth, with a cream card on top, a red ribbon for the title, bows, sparkles and thick dark-red ("garnet") outlines around every piece.

The look is cute, bold and flat. Shapes are filled with solid colour and outlined with one even line, the way a sticker or a rubber stamp is. There are no gradients, no blur and no soft shadows. Pieces that can be pressed sit on a solid dark slab, so they look like thick stickers you can push down.

The owner's stated references are Sailor Moon (Sailor Pluto), Hello Kitty and pink. They show up as moods, not as copies: Sailor Pluto as the garnet ink and the dark green second stamp colour, Hello Kitty as bows, thick outlines and red and yellow accents. All the art is drawn for this app. No characters or logos are copied.

**Key Characteristics:**
- Pink gingham ground with a cream card on top.
- One even outline around every card, tile, pill and stamp.
- Scalloped edges: the top of the card and the rim of every stamp.
- A chunky rounded display font for big words and numbers, the system rounded font for the rest.
- One bouncy motion for everything, replaced by a short fade when Reduce Motion is on.
- Light and dark appearances are both designed. Dark moves the ground to deep garnet and turns the outlines gold.

## Colors

Pink, cream and garnet do most of the work; red, yellow and dark green are the accents.

Every colour lives in `Walkies/Theme.swift` and has a light and a dark value. The names below are the names used in the code.

### Primary
- **Gingham Pink** (`ground`, `stripe`): the screen background and the lighter stripe of the candy bar. In dark appearance the background becomes **Deep Garnet** (`ground-dark`), while `stripe` stays pink.
- **Garnet Ink** (`ink`): all text and pictures drawn on a card, the outlines of stamps and bars, and the filled "Add" button. It is the same in light and dark, because cards stay light in both.

### Secondary
- **Ribbon Red** (`accent`): the title ribbon, the bow on the card, the Stop button, the filled part of bars, tile icons, and the first stamp colour.
- **Star Yellow** (`gold`): rewards only. The star on the progress bar, today's mini stamp in the week strip, and the bow and "Card complete!" badge once the day's target is met.

### Tertiary
- **Pluto Green** (`accent-alt`): the second stamp colour and the two small lines of text on the card that are not the main number ("of 90 minutes walked" and the stamp card heading).

### Neutral
- **Card Cream** (`card`): the fill of the card, tiles, pills and the round + button. Slightly pinker in dark appearance (`card-dark`).
- **Bar Pink** (`track`): the empty part of progress bars and the fill behind a finished stamp.
- **Outline** (`outline`): the line around cards, tiles, pills and the ribbon. Garnet in light appearance, gold in dark (`outline-dark`), so the pieces still stand out from the dark ground.
- **Slab** (`base`): the solid drop under the card, the ribbon and the main button. Garnet in light, near-black garnet in dark.
- **Text on the ground** (`on-ground`): words placed straight on the gingham instead of on a card. Garnet in light, pale pink in dark.
- **Paper** (`paper`) and **words on red** (`on-accent`): white. Paper is the face of an open stamp slot and the sparkles; words on red are the ribbon title and the Stop button. They are named in the theme so a second theme can change them.
- **Check** (`check`): the see-through white squares that make the gingham pattern.
- **Wash** (`wash`): the see-through panel behind the week strip. Cream-tinted in light, black-tinted in dark.
- **Main button colours** (`button-fill`, `button-label`, `button-motif`): garnet button with white words and a pink bow in light; pink button with garnet words and a garnet bow in dark.

### Named Rules
**The Theme Rule.** Views take every colour from the theme, never from a colour written into the view. A second theme must be able to replace the whole look by supplying one new `Theme`.

**The Light Card Rule.** Cards, tiles and pills stay light in both appearances, and what is drawn on them stays garnet. Dark appearance changes the ground, the outlines and the main button, not the cards.

**The Yellow Is A Reward Rule.** Yellow marks progress and winning: the star, today, a completed card. It is not used for ordinary decoration.

## Typography

**Display Font:** Mochiy Pop One (bundled at `Walkies/Fonts/MochiyPopOne-Regular.ttf`, SIL Open Font License; falls back to the system font)
**Body Font:** SF Rounded (the system font in its rounded design)

**Character:** The display font is chunky, soft and a little wobbly, like marker lettering on a sticker. The rounded system font next to it is calm and easy to read at small sizes, and it is always used bold or heavier so it holds up against the thick outlines.

### Hierarchy
- **Display** (Mochiy Pop One, 72): the minutes walked today. The biggest thing on the screen.
- **Headline** (Mochiy Pop One, 28): the screen title on the ribbon.
- **Title** (Mochiy Pop One, 22): the Start and Stop button, and the number in each tile. The "Card complete!" badge uses the same font at 16.
- **Body** (SF Rounded bold, 15 to 16): the plan pill, the caption beside the big number, suggestion text.
- **Body small** (SF Rounded semibold, 13): notes under the plan pill.
- **Label** (SF Rounded heavy, 11 to 12): text under stamps, tile labels, weekday names.

All text follows the phone's text size setting. Numbers that change (minutes, timer, tile values) use fixed-width digits so they do not jiggle.

### Named Rules
**The Short Words Rule.** The display font is for a title, a number or a button: a few words at most, never smaller than 16. Sentences and small labels use the rounded system font.

## Layout

One column, 16 from each screen edge, read from top to bottom in the order she uses it: title ribbon and + button, plan pill, the stamp card, the Start button, three tiles, the week strip.

- The Today screen fits on one iPhone 18 Pro Max screen without scrolling at the default text size. This is a requirement from the owner. On smaller phones and larger text sizes the screen scrolls.
- The card is the widest and tallest piece and the Start button sits directly under it. Nothing comes between them unless the app has a question to ask (the "Add it?" suggestion card appears below the button).
- Gaps grow with importance: 12 to 14 between small related pieces, 20 to 24 between sections, 34 above the card to leave room for its bow.
- Inside the card, padding is 18 at the sides. A dotted line runs the full width of the card to separate today's total from the stamps.
- Stamps sit in a grid of 3 or 4 columns depending on how many walks are planned; the count comes from the plan, so it does not change when slots go. Every planned walk has its slot from the start, so stamping never moves anything. The one exception is a card filled in fewer walks than planned: the slots left over go, and the stamps that earned it stay where they were, from the left.
- The three tiles share the width equally with 10 between them, and are the same height whether or not they carry a small bar.
- At very large text sizes the big number and its caption stack instead of sitting side by side. Stamps and tiles stop growing at the first accessibility size and the week strip at the largest standard size, so they keep their shape.
- Tappable things are at least 44 tall. The main button is 64.

## Elevation & Depth

Flat. There are no blurred shadows, no glows and no gradients anywhere in the build.

Depth comes from two things. First, layering: gingham at the back, the see-through wash panel on it, cream cards on top. Second, a solid slab: the card, the title ribbon and the main button each have a copy of their own shape in the slab colour, peeking out underneath.

### Shadow Vocabulary
- **Card slab** (same shape, slab colour, 6 lower): under the stamp card.
- **Button slab** (same shape, slab colour, 5 lower): under the Start and Stop button. Pressing the button moves it down 5 so it lands on its slab.
- **Ribbon slab** (same shape, slab colour, 4 lower): under the title ribbon.

### Named Rules
**The Slab Rule.** The slab always goes straight down, never sideways, and is always the exact shape of the piece above it. Only the card, the ribbon and the main button have one. Tiles, pills and stamps sit flat.

## Shapes

Soft, round and outlined. Nothing has a sharp corner except the points of the ribbon tail, the star and the sparkles.

- **Outline.** Every filled piece has one even line around it: 3 for the card, tiles, ribbon and buttons; 2.5 for stamps and the bow; 2 for pills, bars and the small week stamps. Line joins are rounded.
- **Scallops.** The top edge of the card is a row of round bumps about 26 wide. Stamps are circles with a ring of 16 bumps (12 on the small week stamps). Scallops belong to the card and to stamps only.
- **Corners.** Card 28, tiles and the suggestion card 22, week strip panel 20, ribbon 8. Pills, bars and buttons are fully rounded.
- **Dashes mean "not yet".** A dashed outline marks something unfinished or empty: a walk that fell short, a slot not reached, a day with nothing recorded. A solid outline means done or ready.
- **Drawn decorations** (all in `Walkies/Shapes.swift`): the bow, the four-point sparkle, the ribbon with its notched tail, gingham, and diagonal candy stripes. They are original drawings made of simple curves.
- **Stamps tilt.** Each pressed stamp is turned a few degrees (between 9 left and 9 right), like a real stamp. Nothing else on the screen is tilted except the "Card complete!" badge (7 degrees).

### Named Rules
**The Original Art Rule.** Bows, stars, hearts, sparkles and ribbons are fine. Anything that is recognisably a Sailor Moon or Hello Kitty character, logo, face or emblem is not. The references set the mood; the drawings are our own.

## Components

Pieces look like stickers: solid fill, one outline, rounded.

### Buttons
- **Start walk** (main button): full width, 64 tall, fully rounded, with the bow before the words in the display font. A 3 line in the card colour runs just inside its edge, and it sits on a slab. Garnet in light appearance, pink in dark.
- **Stop:** the same button in Ribbon Red with white words, a stop square, and the running time (minutes and seconds, with hours in front after the first hour). If the timer looks forgotten (it started on an earlier day, or ran past 90 minutes and twice the planned walk), Stop asks first with a standard iOS dialog: keep all the minutes, change the length, or discard the walk. Pressing and holding Stop offers "Discard walk" at any time. VoiceOver reads it as "Stop walk" with the time in words.
- **Pressed:** the button drops 5 onto its slab with the bounce, then springs back.
- **Round + button:** a 46 cream circle with a 3 outline and a heavy plus. Used for "Log a walk" in the top corner.
- **Round palette button:** the same circle with a filled paint palette, to the left of the + button. It is always in view so the look can be found without opening another menu. Tapping it opens a small menu headed "Look" that lists the themes (Pink gingham, Teal ink) with a tick on the one in use.
- **Small buttons inside a card** (used on the suggestion card): fully rounded, 44 tall. The yes button is filled garnet with cream words; the second choice is an outline only; the "no" choice is plain words.

### Chips
- **Plan pill:** cream, 2 outline, bold body text, such as "Day 5 of 7 · three 30-minute walks", with a small down chevron. After the 7-day build-up it drops the count ("Day 9 · three 50-minute walks"), and once the target has stopped growing it drops the day number too ("Full plan · four 60-minute walks"). Tapping it opens a small menu, like the stamp menu: it states this morning's check-in answer with one action to change it, then "Daily limit", which opens a list (No limit, then 20 to 180 minutes) with a tick on the one in use, then "Day reminders", which opens a list (Off, then "Walking done by 7 pm" to "11 pm") the same way, and last "Your walking" and "How it works", which each open their sheet. On the very first day there was no check-in, so the menu has the daily limit, the day reminders, Your walking and How it works only. The look is not in this menu; it has its own palette button. A limit changes today's card too, unless walking has already filled it: then today stays as it was walked and the limit starts with the next card. When the day is held at her limit the pill reads "Your limit · three 20-minute walks". At large text the words wrap and the pill becomes a rounded box (16 corners).
- **Line under the pill:** one short line in body small, straight on the gingham. It says why a day repeats ("Day 5 again because you were sore.", "You missed a day, so it's Day 5 again.", "Yesterday's card wasn't full, so Day 5 gets another go."), followed by the day's note if it has one. Once the card is full it says what comes next instead: "Card complete. Day 6 is next." in the build-up, "Build-up done! Next card adds 15 minutes." on its last day, "Card complete. Next card adds 15 minutes." while the target grows, "Card complete. Next card is the full 4 hours." on the last growing day, and "Card complete. Same again next time." on the full plan. If the limit was changed after the card was filled, it gives the next card's total: "Card complete. Next card is 1 hour." On the full plan a repeat is the same target, so no repeat line shows. The same goes for a day held at her limit: a full card says "Card complete. Same again next time.", and neither a repeat line nor the day's note shows, because the pill no longer names a day.
- **"Card complete!" badge:** yellow pill with a 2.5 garnet outline, display font, tilted 7 degrees over the top right corner of the card with a white sparkle on its top left corner. It sits to the right of the bow and never touches it: its words do not grow with the text size, and they shrink on a narrow phone. It pops in, and the bow turns yellow, when the recorded walks fill the card. A walk still being timed does not count until it is stopped.

### Cards / Containers
- **Stamp card:** cream, scalloped top edge, 28 bottom corners, 3 outline, 6 slab. A bow sits on the middle of the top edge, half above the card; it is red, and turns yellow when the card is complete.
- **Tile:** cream, 22 corners, 3 outline, no slab. A small red icon, the number in the display font, a label, and optionally a thin bar. VoiceOver reads the name before the number ("Level, 3"). The Steps tile shows a dash when Health has nothing. It is a button in every state: tapping it opens the Your walking sheet, which also says where to turn Health access on when there are no steps.
- **Suggestion card:** the same build as a tile, at full width, with text and small buttons.
- **Week strip:** a see-through panel with 20 corners and no outline, holding seven small stamps with weekday names. It is the quietest piece on the screen. Tapping a day opens a small menu, like the stamp menu: the day and its minutes ("Sunday · 45 of 60 minutes"), then one row per walk with its time and length. Yesterday's rows open to "Delete walk", because a walk can still be logged for yesterday; older days are for reading only, and today's walks are deleted from the card.

### Sheets
The morning check-in, the log-a-walk sheet, the How it works sheet and the Your walking sheet are standard iOS sheets with our own background and contents. Their brief is `.impeccable/surfaces/walkies-sheets-swift.md`.
- **Sheet ground:** the same gingham as Today, fully opaque. Half height at ordinary text sizes; full height at the accessibility sizes, so nothing is cut off. How it works and Your walking open at full height at every size. The content scrolls.
- **Sheet title:** the title ribbon one size smaller (22), top left. The far corner holds the round close button (a 46 cream circle with an x). The check-in cannot be closed, so its corner holds a small open stamp with a red bow instead. The title row stops growing at the second accessibility text size.
- **Sheet card:** the same build as a tile at full width: cream, 22 corners, 3 outline, no slab, 18 padding. All content is garnet, with the quieter second line in dark green.
- **Choice buttons** (check-in): full width, fully rounded, 48 tall. The usual answer is filled garnet with cream words; the other answer is a 2 outline only. Under them, one small line says what the second answer does.
- **Main action** (log sheet): the main sticker button on its slab, on the gingham under the card. The button reads "Add walk", or "Add to yesterday" when the day and time chosen put the walk on yesterday's card. A second, rarer action ("Discard walk") is plain bold words under it, on a full-width row 44 tall.

### Inputs / Fields
- **Minutes control:** a 64 display numeral with "minutes" under it, between a round minus and a round plus (46 circles in Bar Pink with a 3 garnet outline). One tap is one minute, holding repeats, and a button fades at the end of the range. VoiceOver reads it as one adjustable control. It stops growing at the second accessibility text size, where it is already large.
- **Date and time:** two standard iOS controls on the card, one for the day and one for the time, kept in light appearance because the card stays light. They sit on one row beside "Ended at"; at large text the label moves above them, and at the largest sizes each gets its own line. A dotted line separates them from the minutes control.

### Navigation
- **Title ribbon:** the screen title in white display font on a red ribbon with a notched tail, 3 outline and a 4 slab. There is no navigation bar. Extra screens open as standard iOS sheets.

### Stamp (signature)
One slot per planned walk, filled in order from the day's minutes however they were walked: small walks add up to a stamp, and a long walk fills more than one. Minutes past the day's target add stamps. Once the card is complete every planned stamp is full and no "next" or empty slot is left under "Card complete!". The slot shows where its minutes stand:
- **Not reached:** a faint dashed scalloped ring with a very pale picture inside.
- **Next:** a white scalloped circle with a solid garnet outline and a pale picture, labelled "next". A stamp that already holds some minutes shows as part-filled instead.
- **Walking now:** the same white circle with a red walking figure that gently pulses, labelled "now".
- **Pressed, full:** a pink-filled scalloped circle with a solid coloured outline and a solid picture, tilted, labelled with the minutes.
- **Part-filled:** a dashed coloured outline with no fill and a smaller picture, tilted, labelled with the minutes in it so far. It is the next stamp to fill.

Stamp colours go in turn: red, dark green, garnet. Pictures go in turn: bow, star, heart, sparkle. Tapping a stamp that holds minutes opens a small menu with each walk in it (its time and length) and Delete.

The week strip uses the same stamp shape, small and without pictures: red for a day the target was met, yellow for today, cream for a day it was missed, a dashed ring for a day with no walks.

### Progress bars
- **Candy bar** (on the card): 16 tall, fully rounded, 2 garnet outline. The walked part is red and pink diagonal stripes; the rest is Bar Pink. A yellow star with a garnet outline rides the end of the walked part and bounces when the target is met (`starBounces`; not with Reduce Motion on).
- **Tile bar:** 9 tall, plain red on Bar Pink, 1.5 outline.

### Motion and touch
- **One bounce.** Every movement uses the same quick spring that overshoots a little and settles (response 0.4, damping 0.55). It is defined once in the theme.
- **Stamp press.** A new stamp arrives large and settles down to size with the bounce, with a tap you can feel. Completing the card gives a stronger "success" tap, and the badge pops in from small.
- **Reduce Motion.** With that setting on, every bounce becomes a 0.2 second fade, the walking figure stops pulsing and the star stays still.
- **Changing numbers** roll over with a short fade; they do not bounce.

## Second Theme: Teal Ink

`Theme.tealInk` is the same stamp card for the other user. It is a first proposal: no references for his taste have been collected, so it was chosen to be a calm, plain counterpart to the pink theme and nothing more. Expect it to change once he says what he likes.

Everything not listed here is the same as above: the layout, sizes, outlines, scallops, slabs, corner radii, dashes for "not yet", stamp tilt, the sheets, and every rule.

### Colours
Deep teal, bone and near-black ink do most of the work; rust is the accent and amber is the reward.

| Name in code | Light | Dark | Used for |
|---|---|---|---|
| `ground` | #245A61 | #0B1E22 | screen and sheet background |
| `check` | white at 13% | white at 8% | the dots on the ground |
| `card` | #F4EEE1 | #EDE6D6 | cards, tiles, pills, round buttons |
| `ink` | #12292E | #12292E | everything drawn on a card |
| `on-ground` | #F4EEE1 | #D5E4E1 | words straight on the ground |
| `outline` | #12292E | #4F8F92 | line around cards, tiles, pills, ribbon |
| `base` | #12292E | #030B0D | slabs |
| `accent` | #C8551F | #C8551F | ribbon, Stop button, bars, tile icons, first stamp colour |
| `on-accent` | #FFFFFF | #FFFFFF | words on rust |
| `accent-alt` | #1F5F66 | #1F5F66 | second stamp colour, quiet lines on a card |
| `gold` | #F2B33D | #F2B33D | rewards only, as in the first theme |
| `stripe` | #DD7440 | #DD7440 | second stripe of the progress bar, close to the accent so the stripes are quiet |
| `paper` | #FFFDF7 | #FFFDF7 | open stamp slot |
| `track` | #D9E3DC | #D3DDD6 | empty bar, fill behind a finished stamp |
| `wash` | black at 16% | black at 34% | week strip panel |
| `button-fill` / `button-label` / `button-motif` | #12292E / #F4EEE1 / #DD7440 | #EDE6D6 / #12292E / #C8551F | Start walk |

Contrast, checked from the values: ink on card about 13:1, teal on card about 6:1, bone on the light ground about 6.7:1, pale text on the dark ground about 13:1, white on rust about 4.4:1 (used only for the ribbon title and the Stop button, which are large and bold), rust on card about 3.5 to 3.8:1 (used for icons and pictures, not for words).

The Light Card Rule holds: cards stay light and ink stays the same in both appearances. Dark changes the ground, the outlines (to a soft teal) and the main button (to bone with ink words).

### Type
- **Display:** Charter Black, a sturdy serif that ships with iOS, so nothing is bundled. Same sizes and the same Short Words Rule.
- **Body:** the system font in its standard design (SF Pro), not rounded. Same weights.

### Motion
One spring, as before, but it settles without overshooting (response 0.32, damping 0.9). The star on the progress bar does not bounce when the target is met (`starBounces` is off). Reduce Motion still gets the 0.2 second fade.

### Decorations
The theme decides these; views ask the theme and never name a bow or a heart themselves.

| Place | Pink gingham | Teal ink |
|---|---|---|
| Ground pattern (`pattern`) | gingham check, 18 squares | small dots on the same 18 grid |
| Top edge of the card (`cardEmblem`) | bow, red, yellow when complete | seal (the scalloped stamp shape, small, with a star in the middle), rust with a bone star, amber with an ink star when complete |
| Start walk button (`buttonEmblem`) | bow | walking figure |
| Pictures in stamps (`motifs`) | bow, star, heart, sparkle | shoe prints, star, four-point star, flag |
| Open stamp on the check-in sheet | the first motif (bow) | the first motif (shoe prints) |
| Loose sparkles by the title and on the badge (`sparkles`) | yes | none |
| Hearts either side of the card heading (`headingSymbol`) | yes | none |
| Day streak tile icon (`streakSymbol`) | heart | flame |

### Home Screen icon
`AppIcon-TealInk`: the walk stamp with two rust shoe prints on the dotted teal ground, on a slab, with no bow or sparkles. Choosing the look switches the icon; iOS shows its own notice when it does.

### Not themed
- The launch colour is one colour set in the asset catalog (pink, garnet in dark). iOS reads it before any code runs, so it cannot follow the choice: a phone on Teal ink sees a moment of pink at launch.
- Menus, the Stop dialog and the date controls are standard iOS and follow light and dark, not the theme.

## Do's and Don'ts

### Do:
- **Do** take every colour from the theme, and ask the theme for fonts (`display` and `body`) and for motion (`motion(reduced:)`).
- **Do** give every card, tile, pill and stamp one even outline in the outline or ink colour (3 for large pieces, 2 to 2.5 for small ones).
- **Do** keep cards light with garnet content in both light and dark appearance.
- **Do** use the display font for titles, big numbers and the main button only.
- **Do** give each planned item its place from the start, so finishing something fills a slot instead of moving the layout.
- **Do** use a dashed outline for "not yet" and a solid outline for "done or ready".
- **Do** check every new piece in dark appearance and at large text sizes; both are part of the design.
- **Do** keep the Today screen within one iPhone 18 Pro Max screen at the default text size.
- **Do** draw new decorations from simple curves in `Shapes.swift`, in the same family as the bow and sparkle.
- **Do** put a decoration that only one look should have behind the theme (`cardEmblem`, `buttonEmblem`, `motifs`, `sparkles`, `headingSymbol`, `pattern`), so the other look can swap it or leave it off.

### Don't:
- **Don't** copy or closely imitate any Sailor Moon or Hello Kitty character, logo, face or emblem.
- **Don't** write a colour straight into a view; the second theme would not be able to change it.
- **Don't** add blurred shadows, glows or gradients. Depth is the solid slab and layering only.
- **Don't** put a slab under tiles, pills or stamps, or push a slab sideways.
- **Don't** use yellow for plain decoration; it means progress or a win.
- **Don't** set sentences or small labels in the display font.
- **Don't** add a second kind of animation. Use the one bounce, and the fade when Reduce Motion is on.
- **Don't** add anything to Today that makes it scroll on an iPhone 18 Pro Max at the default text size.
