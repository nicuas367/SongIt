# Song it Icon Audit

Prototype 19A replaces the legacy filled PNG set and text-symbol stand-ins with a custom rounded monoline SVG family. Every icon uses a 64 x 64 optical box, 4 px strokes, round caps and joins, and monochrome rendering so the shared theme can tint active, inactive and disabled states consistently.

| Screen / location | Previous icon | Status | Replace? | New source / asset | Notes |
| --- | --- | --- | --- | --- | --- |
| App, Windows and Android | `assets/images/logo_song_it.png` | Retired | Yes | `assets/brand/song_it_mark.svg` | Dark rounded base, purple core, white rounded play and required outer circle |
| BottomNav / Shop | Heavy filled storefront PNG | Retired | Yes | `icons/navigation/shop.svg` | Same optical box as every tab |
| BottomNav / Music | Filled note PNG | Retired | Yes | `icons/navigation/music.svg` | Distinct from the song placeholder |
| BottomNav / Home | Filled home PNG | Retired | Yes | `icons/navigation/home.svg` | Enlarged only through the existing active-tab layout |
| BottomNav / Friends | Filled group PNG | Retired | Yes | `icons/navigation/friends.svg` | Disabled tint remains explicit |
| BottomNav / Profile | Filled person PNG | Retired | Yes | `icons/navigation/profile.svg` | Rounded two-part silhouette |
| TopBar / Settings | Unicode gear/menu | Replaced | Yes | `icons/system/settings.svg` | Icon-only button with tooltip |
| TopBar / Songers | Text only | Improved | Yes | `icons/system/coin.svg` | Small supporting glyph, not an emoji |
| Music / Search | Field without a coherent glyph | Improved | Yes | `icons/system/search.svg` | Right-aligned inside the existing field |
| Music / Import | Text only | Improved | Yes | `icons/system/import.svg` | Leading action icon |
| Music / Test song | Text only | Improved | Yes | `icons/system/play.svg` | Uses the same play geometry as primary actions |
| Music / Recent and song cards | Legacy music PNG and text chevron | Replaced | Yes | `icons/music/song.svg`, `icons/system/chevron_right.svg` | Neutral placeholder and consistent affordance |
| Music / Online results | Text badge only | Improved | Yes | `icons/music/online.svg` | Compact provider-neutral source marker |
| Difficulty | Unicode check/circle | Replaced | Yes | `icons/system/check.svg`, `icons/system/circle.svg` | State is still distinguishable without color |
| Gameplay / Pause | Text bars | Replaced | Yes | `icons/system/pause.svg` | HUD geometry only; behavior unchanged |
| Pause menu | Text-only controls | Improved | Yes | resume, restart and back SVGs | Shared action language |
| Results / Stats | Text-only cards | Improved | Yes | score, accuracy and combo SVGs | One icon per metric |
| Results / Chest | Legacy treasure PNG | Replaced | Yes | `icons/system/chest.svg` | Matches the Home reward icon |
| Profile / Reset | Text only | Improved | Yes | `icons/profile/reset.svg` | Destructive meaning still comes from color and copy |
| Settings / Calibration and tutorial | Text only | Improved | Yes | play, check and tutorial SVGs | Numeric offset controls remain plain and readable |
| Shop / Empty state | No symbol | Improved | Yes | `icons/navigation/shop.svg` | Quiet brand-consistent empty state |
| Tutorial / Pause and actions | Text bars / text only | Replaced | Yes | pause, play and chevron SVGs | Tutorial mechanics unchanged |

The final assets are original project SVGs. Lucide, Phosphor, Tabler and Material Symbols were reviewed for optical sizing, rounded stroke discipline and small-size legibility; no external icon file was copied into the project.
