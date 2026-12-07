# Gallery Slice 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Lay the Gallery foundation: tokens, the Instrument Serif font in app and widget, restyled shared components, a flat background, the ivory tab bar, and the skin-name split later slices need.

**Architecture:** `Theme.swift` gets the Gallery palette and type helpers; existing token names are re-pointed so every screen picks up the new colours without being rewritten. The drifting `AmbientBackground` is deleted and replaced by a flat `PageBackground`. Shared components in `Components.swift` change look but keep their call signatures. The skin-name split is pure logic, so it lives in ValorantCore with tests.

**Tech Stack:** Swift 6.4 tools / Swift 5 language mode, SwiftUI (iOS 26), Swift Testing, XcodeGen, xtool (`tools/check-app.sh`), GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-08-gallery-redesign-design.md` (slice 1 of "Delivery slices").

## Global Constraints

- Tokens: ground `#101012`, surface `#1A1A1D`, hairline ivory 12 %, hairline strong ivory 20 %, text `#F4F1EA`, text dim `#A8A49C`, win `#7FD8C6`, loss `#F0868C`, heart `#E5484D`.
- Tier text colours: Premium `#E06A9F`, Select `#6AABEA`; other tiers use `Catalog.tierColor` unchanged.
- Radii: hero 28, cards 20, tiles 14, buttons and capsules fully round.
- Serif: Instrument Serif (SIL OFL), bundled in the app and the widget. Sans: the system font.
- Eyebrow: system semibold 11.5 pt, uppercase, tracking 0.1 em (1.15 pt), text dim.
- Liquid Glass only where the system draws it. No glass on cards, chips or hearts.
- No motion that never stops on its own; no drifting background.
- Every field a screen shows today stays.
- `ios/project.yml` pipeline-critical settings stay as they are (`docs/testflight-pipeline.md`).
- No third-party SDKs; the font is a bundled file.
- Comments: why, not what; match each file's density. No attribution lines in commits.

## Review Focus

1. **Font missing from the bundle at runtime.** `Font.custom` silently falls back to SF, so a broken resource step looks like "nothing changed". Expected: a Debug build stops at launch. Test: the `assert` in Task 2, step 5, which the CI launch screenshot would trip.
2. **Skin name that is only a gun name or has extra spaces** ("Vandal", "Prime  Vandal "). Expected: no empty first line. Tests: `bareGunNameKeepsItsName`, `extraSpacesAreIgnored` (Task 1).
3. **Melee and two-word knives** ("Kuronami no Yaiba", "Butterfly Knife"). Expected: full name, then "Melee". Test: `meleeKeepsFullName` (Task 1).
4. **Long serif titles on the small CI phone** ("Night Market"). Expected: one line, scaled down, never clipped. Check: screenshot `03-night-hidden` in Task 4.
5. **Contrast of dim text and tier text on ground and surface.** Expected: at least 4.5:1. Check: Task 3, step 6.

## File Structure

- Create `ios/Packages/ValorantCore/Sources/ValorantCore/SkinName.swift`: the collection/weapon split.
- Create `ios/Packages/ValorantCore/Tests/ValorantCoreTests/SkinNameTests.swift`.
- Create `ios/Resources/Fonts/InstrumentSerif-Regular.ttf`, `InstrumentSerif-Italic.ttf`, `OFL.txt`.
- Modify `ios/project.yml`: font folder as a resource of both targets, `UIAppFonts` in both Info plists.
- Modify `ios/Sources/Shared/Theme.swift`: palette, radii, `serif`, `eyebrow`, `tierText`.
- Modify `ios/Sources/App/Components.swift`: delete `AmbientBackground`, add `PageBackground`; restyle `ScreenTitle`, `TierBadge`, `CountdownChip`, `WishlistHeart`, `OwnedBadge`.
- Modify the 11 `AmbientBackground` call sites (AgentPage, BundlesView ×2, MapPage, MatchDetailView, MatchesView, NightMarketView, SettingsView, SkinDetailView, TodayView, WishlistView).
- Modify `ios/Sources/App/DailyStoreApp.swift`: tint, tab icons, font check.
- Modify `docs/ui-design.md` ("Language") and `docs/development.md` (test count).

---

### Task 1: Skin name split

**Files:**
- Create: `ios/Packages/ValorantCore/Sources/ValorantCore/SkinName.swift`
- Test: `ios/Packages/ValorantCore/Tests/ValorantCoreTests/SkinNameTests.swift`

**Interfaces:**
- Produces: `public struct SkinName: Equatable, Sendable { public let collection: String; public let weapon: String; public init(_ fullName: String) }`. Slices 2–6 use it in the app and widget.

- [ ] **Step 1: Write the failing tests** (`import Testing`, `@testable import ValorantCore`, as in `ParsingTests.swift`)

```swift
@Test func gunSkinSplitsOffTheWeapon() {
    #expect(SkinName("Prime Vandal") == SkinName(collection: "Prime", weapon: "Vandal"))
    #expect(SkinName("Radiant Entertainment System Operator").collection == "Radiant Entertainment System")
}
@Test func meleeKeepsFullName() {
    #expect(SkinName("Kuronami no Yaiba") == SkinName(collection: "Kuronami no Yaiba", weapon: "Melee"))
    #expect(SkinName("Butterfly Knife").weapon == "Melee")
}
@Test func bareGunNameKeepsItsName() {
    #expect(SkinName("Vandal") == SkinName(collection: "Vandal", weapon: ""))
}
@Test func extraSpacesAreIgnored() {
    #expect(SkinName(" Prime  Vandal ") == SkinName(collection: "Prime", weapon: "Vandal"))
}
@Test func gunNameInsideAWordIsNotAWeapon() {
    #expect(SkinName("Ghostface Knife").weapon == "Melee")
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `cd ios/Packages/ValorantCore && swift test --filter SkinName 2>&1 | grep -E "✘|error:|Test run with"`
Expected: compile error, `SkinName` not found.

- [ ] **Step 3: Implement `SkinName` in `SkinName.swift`**

Also a memberwise `init(collection:weapon:)` (internal is enough for the tests). Split the trimmed name on runs of whitespace; if the last word is one of `Classic, Shorty, Frenzy, Ghost, Sheriff, Stinger, Spectre, Bucky, Judge, Bulldog, Guardian, Phantom, Vandal, Marshal, Outlaw, Operator, Ares, Odin` and there are words before it, those words are the collection; a bare gun name is `(name, "")`; anything else is `(name, "Melee")`. One doc comment saying why: the catalog has only the full name.

- [ ] **Step 4: Run all core tests**

Run: `cd ios/Packages/ValorantCore && swift test 2>&1 | grep -E "✘|Test run with"`
Expected: `Test run with N tests passed`, no ✘ (N is the old count plus 5).

- [ ] **Step 5: Commit**

```bash
git add ios/Packages/ValorantCore/Sources/ValorantCore/SkinName.swift ios/Packages/ValorantCore/Tests/ValorantCoreTests/SkinNameTests.swift
git commit -m "Split skin names into collection and weapon"
```

### Task 2: Bundle Instrument Serif

**Files:**
- Create: `ios/Resources/Fonts/InstrumentSerif-Regular.ttf`, `ios/Resources/Fonts/InstrumentSerif-Italic.ttf`, `ios/Resources/Fonts/OFL.txt`
- Modify: `ios/project.yml` (both targets' `sources` and `info.properties`)
- Modify: `ios/Sources/App/DailyStoreApp.swift` (Debug font check)

**Interfaces:**
- Produces: PostScript names `InstrumentSerif-Regular` and `InstrumentSerif-Italic`, available in the app and widget processes. Task 3's `Theme.serif` uses them.

- [ ] **Step 1: Download the files** from the Google Fonts repository: `https://github.com/google/fonts/raw/main/ofl/instrumentserif/InstrumentSerif-Regular.ttf`, `.../InstrumentSerif-Italic.ttf`, `.../OFL.txt` into `ios/Resources/Fonts/`.

- [ ] **Step 2: Confirm the PostScript names**

Run: `python -c "from fontTools.ttLib import TTFont; import sys; [print(TTFont(p)['name'].getDebugName(6)) for p in sys.argv[1:]]" ios/Resources/Fonts/*.ttf` (`pip install --user fonttools` first if missing).
Expected: `InstrumentSerif-Italic`, `InstrumentSerif-Regular`. If they differ, use the printed names everywhere below.

- [ ] **Step 3: Add the fonts to both targets in `project.yml`**

Under `DailyStore.sources` and `DailyStoreWidget.sources` add `- path: Resources/Fonts` with `buildPhase: resources`. Under both `info.properties` add `UIAppFonts: [InstrumentSerif-Regular.ttf, InstrumentSerif-Italic.ttf]`. Touch nothing else; one comment on the app's entry: the widget registers its own copy because extensions don't share the app's bundle.

- [ ] **Step 4: Check the YAML still parses**

Run: `python -c "import yaml,sys; d=yaml.safe_load(open('ios/project.yml')); print([t for t in d['targets']], d['targets']['DailyStoreWidget']['info']['properties']['UIAppFonts'])"`
Expected: `['DailyStore', 'DailyStoreWidget'] ['InstrumentSerif-Regular.ttf', 'InstrumentSerif-Italic.ttf']`

- [ ] **Step 5: Add a Debug launch check in `DailyStoreApp.init` (or the app's existing init path)**

`#if DEBUG` `assert(UIFont(name: "InstrumentSerif-Regular", size: 12) != nil, "Instrument Serif is not in the bundle")` `#endif`. Why-comment: `Font.custom` falls back silently, and the CI launch screenshot is where a missing resource would otherwise go unnoticed.

- [ ] **Step 6: Compile check**

Run: `bash tools/check-app.sh`
Expected: `OK: app + widget, debug, ...: 0 errors`. (It compiles Swift only; the resource itself is proven by CI in Task 4.)

- [ ] **Step 7: Commit**

```bash
git add ios/Resources/Fonts ios/project.yml ios/Sources/App/DailyStoreApp.swift
git commit -m "Bundle Instrument Serif in the app and widget"
```

### Task 3: Tokens, background, shared components, tab bar

**Files:**
- Modify: `ios/Sources/Shared/Theme.swift`
- Modify: `ios/Sources/App/Components.swift:1-170`
- Modify: the 11 `AmbientBackground` call sites listed in File Structure
- Modify: `ios/Sources/App/DailyStoreApp.swift:18-19, 56-81`
- Modify: `docs/ui-design.md` ("Language"), `docs/development.md` (test count line)

**Interfaces:**
- Consumes: font names from Task 2.
- Produces (in `Theme`): `ground`, `surface`, `hairline`, `hairlineStrong`, `text`, `textDim`, `heart` (`Color`); `heroRadius = 28`, `cardRadius = 20`, `tileRadius = 14`; `static func serif(_ size: CGFloat, italic: Bool = false) -> Font`; `static let eyebrow: Font`; `static let eyebrowTracking: CGFloat = 1.15`; `static func tierText(_ hex: String) -> Color`. In `Components.swift`: `struct PageBackground: View`. Existing `ScreenTitle(kicker:title:)`, `TierBadge(tier:)`, `CountdownChip(label:end:systemImage:)`, `WishlistHeart(isOn:)`, `OwnedBadge()` keep their signatures.

- [ ] **Step 1: Palette and type in `Theme.swift`**

Add the Global Constraints colours. Re-point the old names so untouched screens follow: `ink = ground`, `inkRaised = surface`, `textDim = #A8A49C`, `textFaint` = text at 38 %, `win = #7FD8C6`, `loss = #F0868C`, `chipRadius = tileRadius`. `accent`, `violet`, `display`, `label` and the chart colours stay for now (later slices retire them screen by screen). `serif` returns `.custom("InstrumentSerif-Regular"/"-Italic", fixedSize: size)` (fixed like the current fonts, so the fit-on-one-screen pages don't grow). `eyebrow` is `.system(size: 11.5, weight: .semibold)`. `tierText` lifts `d1548d` → `#E06A9F` and `5a9fe2` → `#6AABEA`, else `Color(rgbaHex:)`.

- [ ] **Step 2: Replace the background**

Delete `AmbientBackground`. Add `PageBackground`: `Theme.ground.ignoresSafeArea()`. Replace all 11 `AmbientBackground(...)` uses with `PageBackground()`.

Run: `grep -rn "AmbientBackground" ios/Sources`
Expected: no output.

- [ ] **Step 3: Restyle the shared components in `Components.swift`**

- `ScreenTitle`: kicker in `Theme.eyebrow`, tracking `eyebrowTracking`, uppercase, `textDim`; title in `Theme.serif(46)`, as written (no uppercasing), `Theme.text`, one line, `minimumScaleFactor(0.6)`.
- `TierBadge`: `Theme.eyebrow` with `eyebrowTracking`, colour `Theme.tierText(tier.color)`. Keep the tier icon.
- `CountdownChip`: no glass; capsule with a 1 pt `hairlineStrong` stroke; label in `eyebrow`/`textDim`; time stays monospaced-digit semibold 13 in `Theme.text`.
- `WishlistHeart`: no glass; `heart` / `heart.fill` 17 pt semibold, `Theme.textDim` off, `Theme.heart` on; keep the symbol replace transition; pad to a 44 × 44 frame.
- `OwnedBadge`: no glass; seal in `Theme.owned`, same 44 × 44 frame.

- [ ] **Step 4: Tab bar in `DailyStoreApp.swift`**

Root `.tint(Theme.text)` instead of `Theme.accent`. Tab symbols: Today `bag`, Bundles `square.stack.3d.up`, Matches `scope`, Wishlist `heart`, Settings `slider.horizontal.3`. Keep both `.badge`s and `.tabBarMinimizeBehavior(.onScrollDown)`; `.background(Theme.ground)`.

- [ ] **Step 5: Compile check**

Run: `bash tools/check-app.sh`
Expected: `OK: app + widget, debug, ...: 0 errors`.

- [ ] **Step 6: Contrast check**

Run: `python -c "L=lambda h:(lambda c:0.2126*c[0]+0.7152*c[1]+0.0722*c[2])([((v/255)/12.92 if v/255<=0.03928 else ((v/255+0.055)/1.055)**2.4) for v in bytes.fromhex(h)]); r=lambda a,b:(max(L(a),L(b))+0.05)/(min(L(a),L(b))+0.05); [print(f,b,round(r(f,b),2)) for f in ['A8A49C','E06A9F','6AABEA','F5955B','FAD663','7FD8C6','F0868C','E5484D'] for b in ['101012','1A1A1D']]"`
Expected: every ratio ≥ 4.5 except `E5484D` (the heart is an icon, 3:1 is enough). Any text colour under 4.5: lighten it in `Theme` and note it in the spec.

- [ ] **Step 7: Docs**

`docs/ui-design.md` "Language": replace the Liquid Glass, `AmbientBackground` and type bullets with: flat `#101012` ground (`PageBackground`), solid surface cards with hairlines, glass only in system chrome, Instrument Serif titles plus system sans and eyebrow labels, ivory tab bar; point to the spec for the rest and say screens move over slice by slice. `docs/development.md`: update the core test count.

- [ ] **Step 8: Commit**

```bash
git add ios/Sources docs/ui-design.md docs/development.md
git commit -m "Gallery tokens, flat background, serif titles and ivory tab bar"
```

### Task 4: Ship and look

- [ ] **Step 1: Push and watch the compile check**

Run: `git push` then `gh run list -w ios-compile.yml -L 1` and `gh run watch <id> --exit-status`
Expected: green. A red "Install, launch and screenshot" step most likely means the font assert fired: fix the resource path, not the assert.

- [ ] **Step 2: Look at the screenshots**

Run: `gh run download <id> -n simulator-screenshots -D <scratch dir>`
Open `02-today`, `03-night-hidden`, `05-bundles`, `07-wishlist`, `08-settings`, `11-matches`, `09-widgets`. Expected: serif titles in sentence case, flat near-black background with no colour wash, ivory selected tab with outline icons, no glass circles behind hearts, "Night Market" on one line. Nothing clipped on Today (it must still fit without scrolling).

- [ ] **Step 3: TestFlight**

Run: `python scripts/testflight.py start`, then `python scripts/testflight.py watch <id>` in the background.
Expected: green, with a build number.

- [ ] **Step 4: Report** the build number and phone test steps: open each tab and check the serif titles, the flat background and the even ivory tab bar; heart a skin in skin detail and check the red heart; add the widget and check it still renders.
