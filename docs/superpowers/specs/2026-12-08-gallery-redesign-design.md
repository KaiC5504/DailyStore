# Gallery redesign

## Intent

The owner asked for a full UI change that follows the four principles of good layout
(contrast, repetition, alignment, proximity). Five directions were mocked up on a design
canvas. The owner ranked Gallery first and Tactical second, and picked **Gallery**.

The canvas (https://claude.ai/artifact/Se2XKizq3yUNRLeguLihxo) has a playable Gallery
prototype on the "Finalists" page. It is the reference for look and motion. Where it and
this document disagree, this document wins.

Gallery in one line: a calm gallery wall. One near-black ground, the skin art does the
talking, a serif headline voice against a plain sans, hairlines instead of boxes, and
motion that develops things into place rather than dealing or pulsing them.

## Goals

- Every screen in the app moves to the Gallery language: tokens, type, surfaces, motion.
- Today becomes the hero layout: one large tilting card plus three small cards.
- The common case looks right: on most days no store skin is on the wishlist, and the
  screen must not look empty or "missing a badge" then.
- Every tab is equally easy to press (owner's feedback on the mockup's tab bar).
- The fit-on-one-screen rule still holds for Today, Night Market and Bundles.

## Non-goals

- No change to data, networking, the Riot login, Keychain handling, the widget timeline
  or what each screen shows. This is a visual and motion change. **Every field a screen
  shows today stays, restyled**, even where a section below doesn't list it; the
  sections describe layout and emphasis, not a complete field list.
- No light mode. The app stays dark only.
- No new features, with one exception the owner chose: tappable hearts on Today and
  Night Market cards. Things the prototype faked (search, act picker) keep their current
  behaviour.

## Anti-goals

- A tab bar where only the selected tab shows its label or where tabs change size.
- Motion that never stops on its own: pulsing or breathing symbols, a drifting mesh
  background, loops other than a real loading state.
- A Today screen that scrolls on the CI screenshot phone.
- Text below 4.5:1 contrast on its background.

## Constraints

- SwiftUI, iOS 26, built and signed only by GitHub Actions; local check is
  `bash tools/check-app.sh`. Ship flow in `CLAUDE.md`.
- Today, Night Market and Bundles keep `FitPage` and `FillGrid`: no fixed card heights,
  nothing driven by scroll position (`docs/ui-design.md`, "The fit-on-one-screen rule").
- Matches sections each fit in one or two screens, with terse labels (owner's rule).
- `ios/project.yml` pipeline-critical settings stay as they are; adding a font resource
  must not touch them (`docs/testflight-pipeline.md`).
- No third-party SDKs. Fonts are bundled files, not a package.

## Approaches considered

1. **Restyle in place, slice by slice (picked).** New tokens and shared components first,
   then rewrite each screen's view body in the Gallery language. Models and data stay.
   Each slice ships as its own TestFlight build, so the owner judges it on the phone.
   For a while some screens are old and some new; with one user that is acceptable.
2. **A parallel Gallery view layer behind a switch.** Old and new UI side by side until
   all screens are done. No mixed state, but roughly double the view code to keep
   compiling and a cleanup pass at the end.
3. **Tokens only.** Swap fonts and colours, keep every layout. Cheapest, but it misses
   the Today hero, the hairline rows and the calmer motion, which are most of what the
   owner picked.

The owner handed over the how ("totally change the UI"), so approach 1 is my call.

## The design

### Tokens (`Theme.swift`)

| Role | Value | Notes |
|---|---|---|
| ground | `#101012` | every screen; replaces `AmbientBackground` |
| surface | `#1A1A1D` | cards, tiles, sheets |
| hairline | ivory at 12 % | row dividers, card borders (1 px) |
| hairline strong | ivory at 20 % | outlined buttons, wallet capsule |
| text | `#F4F1EA` (ivory) | |
| text dim | `#A8A49C` | 7.4:1 on ground |
| win | `#7FD8C6` | replaces `Theme.win` |
| loss | `#F0868C` | replaces `Theme.loss` |
| heart | `#E5484D` | filled wishlist heart only |
| tier colours | from `Catalog.tierColor` | text and glow only; Premium text lightened to `#E06A9F`, Select to `#6AABEA` for contrast |

`Theme.accent` red stops being the general highlight. Selection and emphasis use ivory
(the selected tab, the section underline, primary buttons). Red stays for the heart,
sign-out, and errors. Attack, defense, ability, gold, owned and new-item colours stay
as they are.

Corner radii: hero 28, cards 20, tiles 14, buttons and capsules fully round.

### Type

- **Serif voice:** Instrument Serif (SIL OFL), bundled in the app and the widget. Used for
  page titles (46 pt), skin collection names, map and agent names, big stat numbers,
  and italic day headers ("*Today*", "*Yesterday*").
- **Sans:** the system font (SF Pro), regular to semibold. The prototype used Inter; on
  iOS SF is the closer native match, so this is my call.
- **Eyebrow labels:** SF semibold 11.5 pt, uppercase, tracking +0.1 em, dim. Replaces
  `Theme.label`'s expanded width.
- `Theme.display` (black, compressed, uppercase) is retired.
- Skin names split into collection (serif, first line) and weapon (sans, dim, second
  line), as in the prototype, so long names never run to three lines. The catalog only
  has the full name, so the split is done in ValorantCore (`SkinName`, shared by app and widget):
  if the name ends with a gun's name from a fixed list (Classic, Shorty, Frenzy, Ghost,
  Sheriff, Bandit, Stinger, Spectre, Bucky, Judge, Bulldog, Guardian, Phantom, Vandal, Marshal,
  Outlaw, Operator, Ares, Odin), that is the weapon line and the rest is the collection.
  Anything else is a melee: the full name on the first line and "Melee" on the second.
  My call; it needs no data change.
- Every number that changes or sits in a column uses monospaced digits.

### Surfaces and repetition

- Cards are solid `surface` with a 1 px hairline border, no shadow, no glass.
- Lists are hairline rows on the ground, not cards (Matches history, Wishlist, Settings,
  bundle items, stat rows).
- Liquid Glass stays only where the system draws it: the tab bar, navigation and toolbar
  buttons, sheet chrome.
- One static radial glow is allowed per screen, behind its focal element (the hero card's
  tier colour, the skin in a detail sheet). It never moves.

### Tab bar

Keep the system `TabView`. On iOS 26 it is already a Liquid Glass bar with five equal
tabs, every label visible, and a selection highlight that slides, which is what the owner
asked for. Tint it ivory, outline SF Symbols (`bag`, `square.stack.3d.up`, `scope`,
`heart`, `slider.horizontal.3`), keep both badges and `tabBarMinimizeBehavior`. The
prototype's custom bar is not ported. My call: it matches the "Pill" option on the canvas;
the owner can switch to "Hairline" or "Ink" later if the system bar feels off on the phone.

### Today

Top to bottom inside `FitPage`:

1. Eyebrow date line. Refresh stays pull-to-refresh only (no new button; the
   prototype's button was a stand-in).
2. Title "Today's *four*" (serif, the "four" italic) with the wallet beside it: VP in an
   outlined capsule, Radianite and Kingdom Credits as a dim line under it, as
   `WalletStack` shows them now.
3. **Hero card**, about 60 % of the remaining height. Which skin: the priciest wishlisted
   skin in today's store; if none is wishlisted, the priciest skin. Eyebrow shows the tier
   in its colour, plus "· on your wishlist" only when it is. Art centred over a static
   tier glow, collection name (serif) and weapon, price at the right, heart at the top
   right. The card tilts toward the finger while it is touched (up to 7°, with a moving
   highlight) and settles back on release.
4. **Three small cards** in one row, sorted by price: tier eyebrow, art, collection,
   weapon, price, heart.
5. Countdown line: "Next four in 05:23:10" with rolling digits, and "Resets 8:00 AM".
6. Night Market capsule (outlined, serif label, "6 to reveal · 9 days"), only while one is
   live, as today.
7. The "Updated … · pull to refresh" line, dim, at the bottom.

Hearts on Today cards are buttons (see "Hearts on Today cards" below).

The separate wishlist-hit banner on Today is removed (the Wishlist screen keeps its own); the hero placement and filled heart carry
that. If two or more store skins are wishlisted, the priciest takes the hero and the rest
show filled hearts. Status banners (loading, signed out, error) keep their current logic
in the Gallery style. Loading shows skeletons shaped like the hero and the three cards.

### Night Market

Same behaviour (2x3 face-down cards that flip, "Reveal all", end countdown). Gallery look:
surface cards with hairlines, serif title and skin names, discount as a plain number in
win colour, no glow except behind a card in the instant it flips.

### Bundles

Same structure: one card per featured bundle fitting the screen. Each card is the
bundle banner with a bottom fade, serif name, price with the struck-through original,
and time left as an eyebrow. Detail: banner hero, then item rows on hairlines (name,
kind, price; free items in win colour; owned and new-item styles kept in Gallery type).

### Skin detail

Kept as a sheet or zoom destination as it is now. Restyled: static tier glow behind the
art, serif collection name, weapon line, price and "wallet after" rows on hairlines, one
full-width button: ivory "Add to wishlist", or tonal "On your wishlist" with a red heart.
Chromas, levels, video and sound keep their behaviour.

### Wishlist

Serif title, eyebrow "3 skins · none in store today". Search field as a rounded surface
with a 28 % ivory border. Rows: art, collection (serif), "tier · weapon", and "· in store
today" in ivory when it is; heart at the right. Un-hearting a row dims it in place rather
than removing it until the tab is left, so a mistaken tap is easy to undo. Owned tag and
seal keep their meaning.

### Matches

- Header: eyebrow scope button ("ACT V · COMPETITIVE ▾", opens the existing scope menu)
  over the serif title.
- Section strip: plain text tabs with a 1 px ivory underline that slides to the selected
  one (260 ms, no bounce). Swiping between sections stays.
- **History:** rank block (emblem, "Diamond 1" serif, big RR number, 2 px RR bar that
  fills on appear, wins · losses and "38 to Diamond 2"); keep the RR sparkline under it.
  Day headers in italic serif with the day's W/L, RR and K/D at the right. Match rows
  are hairline rows: map banner thumbnail with the agent avatar on its corner and a thin
  result-coloured edge on its left, map name (serif), result word in win or loss colour
  · agent · time (queue first when the scope is every queue), then K/D/A · PS · HS · ADR
  · badge on the third line, and the score (serif, dim on a loss) over the RR change.
  Rows stay three lines (about 78 pt), so a day of four games still fits a screen. Tapping opens the existing match
  detail with its zoom transition; the prototype's inline expansion is not used, because
  match detail already shows far more.
- **Overview, Agents, Maps, Guns, Rounds:** keep every figure and chart they have now.
  Restyle: big numbers in serif, eyebrow labels, hairline rows, 2 px ivory bars that grow
  in, surface tiles for stat grids. Chart colours (win, loss, attack, defense, ability)
  stay distinct.
- Agent page, map page, match detail, round sheet and player sheet get the same tokens
  and type; their layouts stay.

### Settings and login

Serif title, italic serif section headers, hairline rows, switches tinted ivory, sign out
as a tonal red button. Login sheet: tokens only.

### Widget

Tokens and the serif for skin names. Families and layouts unchanged. Wishlisted skins
keep an outline, now ivory instead of red.

### Motion

| Moment | Motion |
|---|---|
| Content appears | develop: from blur 6, 8 pt lower, scale 0.97, opacity 0, to sharp; 560 ms ease-out, rows staggered 70–90 ms, only what is on screen |
| Tab switch | system |
| Matches section switch | content slides 36 pt in the direction of travel, 300 ms, no bounce |
| Card press | scale 0.96, ease-out 220 ms back |
| Hero touch | tilt up to 7° toward the finger, highlight follows, springs back on release |
| Wishlist heart on | heart scales in with overshoot, ring burst and seven dots (the prototype's heart) and a light haptic |
| Countdown | rolling digits (`.contentTransition(.numericText())`) |
| Bars and RR fill | grow from zero, 900 ms ease-out, 250 ms delay |
| Sheets | system sheet; scrim blurs the page behind |
| Loading | shimmer skeleton shaped like the content; the only loop allowed |

Removed: the drifting mesh background, 3D deal-in, pulsing or breathing SF Symbols.
Reduce Motion turns develop, slide and tilt into short fades.

## Delivery slices

Each slice is one TestFlight build with test steps for the phone.

1. Tokens, fonts (app and widget), shared components, tab bar, background. Old screens
   pick up the new colours where they use `Theme`.
2. Today and Night Market.
3. Bundles, skin detail, Wishlist, Settings, login.
4. Matches: History and the scope header and section strip.
5. Matches: Overview, Agents, Maps, Guns, Rounds, agent and map pages, match detail and
   its sheets.
6. Widget, then `docs/ui-design.md` rewritten to describe the Gallery language.

## Hearts on Today cards (owner's pick: tappable)

Before this, a heart showed only on wishlisted skins and couldn't be tapped. The owner
chose tappable hearts on every card, the one new behaviour in this redesign:

- Every Today card (hero and the three small ones) has a heart button in a corner: an
  outline in dim ivory when the skin isn't wishlisted, filled red when it is. The hit
  area is at least 44 pt.
- Tapping it toggles the wishlist through the same model call skin detail uses, with the
  burst animation and a light haptic on add, and a plain fade back to outline on remove.
  It updates the Wishlist tab, its badge and the widget exactly as a toggle in skin
  detail does.
- The heart's tap wins over the card's tap (which opens skin detail), and touching the
  heart does not tilt the hero or start pull-to-refresh.
- Adding the hero's skin changes its eyebrow to "· on your wishlist". The hero does not
  swap to another skin while the screen is open; the hero choice is made when the store
  loads or refreshes, so a tap never moves cards under the finger.
- Night Market cards get the same heart once revealed.
- Owned skins never appear in the store, so the owned seal does not apply here.

## Left to the builder

- How the font is registered (Info.plist `UIAppFonts` or registering at launch), as long
  as both targets get it and `project.yml`'s pipeline-critical settings are untouched.
- Component names and how shared pieces are split across files.
- Exact hero/small-card height split, as long as Today fits on the CI screenshot phone.
- SF Symbol choices beyond the five tab icons.
