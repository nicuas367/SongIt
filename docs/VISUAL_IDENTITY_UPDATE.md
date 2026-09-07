# Song it Visual Identity Update

## Direction

Song it uses a dark, restrained product surface with purple reserved for selected state, primary action and musical identity. Panels are separated by spacing and a quiet border instead of decorative gradients or glow. The interface keeps the UI v2 hierarchy while making its details feel authored and repeatable.

## Logo

The final mark lives at `assets/brand/song_it_mark.svg`. It combines a rounded dark application tile, a visible white outer circle, a purple musical core and a rounded white play symbol. The same asset is referenced by the Godot project, Windows export, Android launcher and Home branding, removing the previous cross-platform mismatch.

## Icon System

- Original monochrome SVGs in a 64 x 64 optical box.
- Four-pixel rounded strokes with round caps and joins.
- Navigation, system, music, profile and results families share scale and padding.
- Theme tinting supplies white active icons, secondary-gray inactive icons and a quieter disabled state.
- Unicode symbols and legacy filled PNGs are removed from visible UI.

## Final Colors

| Role | Value |
| --- | --- |
| Background | `#08090F` |
| Background alternate | `#0D0E17` |
| Panel | `#131522` |
| Panel light | `#1A1D2B` |
| Border | `#2A2D40` |
| Primary | `#7A35FF` |
| Primary light | `#9B6BFF` |
| Primary bright | `#A855FF` |
| White | `#F8F7FF` |
| Secondary text | `#A8AEC2` |
| Muted text | `#6F7487` |
| Perfect | `#FFD447` |
| Good | `#59D98E` |
| Miss / destructive | `#FF5A7A` |

## Product Decisions

The active BottomNav fill remains the strongest persistent navigation signal. Button icons are secondary to clear Catalan labels, small controls use icon-only treatment only when the symbol is conventional and a tooltip is available, and content cards keep asymmetric information hierarchy instead of becoming identical decorative blocks. Online source badges remain provider-neutral.

## Pending

- Physical Android launcher crop and safe-area review on the target device.
- A production signing key before public Android distribution.
- Final accessibility review for contrast and screen-reader descriptions.
- Optional native `.ico` pass if Windows shell rendering reveals a size-specific issue.
