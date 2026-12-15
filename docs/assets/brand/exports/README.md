# Selected WoTEx identity exports

These artwork files come from the selected identity page in the October edition. The
maintainer selected the supplied default mark. Dark and monochrome treatments,
minimum sizes and application layouts are design proposals for review.

The [original SVG](../wotex-logo-light.svg) remains byte-for-byte unchanged;
its SHA-256 is
`db6988632bafbc369ccf12cbb939a0b097886b424d8135d7e6a5cd4fbc19bc9c`.
The SVG exports below are renderings of that source. Their bytes differ from the original. Keep the [asset notice](../NOTICE) with them.

The additional [supplied Carbon fold variants](../supplied/README.md) preserve
the maintainer's neutral light/dark gradients. Check those supplied variants
against the current FigCraft guide before adopting them. This table preserves
the earlier source frame IDs as provenance for the exact exported files.

Open `WoTEx Brand.figcraft` for current editable artwork. See
`00 Brand guidelines` for the marks, applications and reproduction studies,
and `01 Artwork library` for shared vectors. The
[brand design plan](../../../packages/wotex-lab/plans/brand-and-lab-design.md)
owns acceptance. Repository source baseline:
`ac35db6860c2b648296ca5d44558407b2d10dedf`, package `packages/wotex-lab`.

## Treatments and destinations

Use Default on white/pale surfaces and Dark on charcoal surfaces. Dark changes
only the two darkest gradient colors: `#181D27` to `#D6DBE3`, and `#303644` to
`#9097A5`. Monochrome uses one solid foreground. The mark has no added box,
caption, outline or shadow; preserve its aspect ratio and transparent bounds.

Standalone marks have a proposed minimum width of 24 pixels; compact product
chrome uses 28 pixels. Keep one quarter of the visible mark height clear around
its artwork. Favicon exports use their dedicated 32-pixel composition.

SVG masters, application PNGs and favicons are transparent. Choose the light or
dark PNG for its destination background. Social cards use an opaque white
canvas with the mark alone. The repository card follows
[GitHub's 1280 × 640 guidance](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/customizing-your-repositorys-social-media-preview).
The 1200 × 630 social card is a layout choice, not an Open Graph requirement.
No repository setting, application manifest or deployment was changed.

## Files and source frames

The PNG sizes and checksums below describe the repository copies after
removing the exporter name. The compressed image data is unchanged.

| File | Bounds | Bytes | SHA-256 | Original node |
| --- | --- | --- | --- | --- |
| [wotex-mark-default.svg](wotex-mark-default.svg) | 1077 × 765 | 3272 | `fd9aafdab34554b4ffd11764125a796718c2adb6c87ad9c8ba93f1d953026769` | `19:350` |
| [wotex-mark-dark.svg](wotex-mark-dark.svg) | 1077 × 765 | 3272 | `aeb52cd1b79f3a23a54955fc57823146edc087bc052502553d24c25a1de49b37` | `19:363` |
| [wotex-mark-monochrome.svg](wotex-mark-monochrome.svg) | 1077 × 765 | 1897 | `68dc14e7d46c5c1124dc6846097770ed65ad6ade2049a4a5a9cd89240f331b25` | `19:376` |
| [wotex-favicon-32.png](wotex-favicon-32.png) | 32 × 32 | 622 | `9097e199238a4fff2b36cd62a368a5a815c4668eb040a0f7ad0207786538219b` | `19:389` |
| [wotex-app-192.png](wotex-app-192.png) | 192 × 192 | 8635 | `3d2d0b7b489d2306d50f5a702546cca221ff3b07bdeb2b2054332253d56c8dcd` | `19:402` |
| [wotex-app-512.png](wotex-app-512.png) | 512 × 512 | 40720 | `0ae0afe52d13f29563254439287902fac802e91ae972bed420b6f2b1edf5d997` | `19:415` |
| [wotex-repository-social.png](wotex-repository-social.png) | 1280 × 640 | 66762 | `d6b3476689a3e93c85df0211d78e63fa66c13677056bee9a60e5e12a0566b682` | `19:428` |
| [wotex-social-card.png](wotex-social-card.png) | 1200 × 630 | 59834 | `c9cadb978cf554c8eddaf0dcaa25d5480dfbda91bd8d0278b7bdb6aa31532e3b` | `19:441` |
| [wotex-favicon-dark-32.png](wotex-favicon-dark-32.png) | 32 × 32 | 562 | `fdbe23ed3f407b3ab61e06788cf3ddb9e26cec2fb3bf0c3e0b1b27c4935c3ba4` | `25:219` |
| [wotex-app-dark-192.png](wotex-app-dark-192.png) | 192 × 192 | 8604 | `ae4a305a574f2813722640195a6be2486a9485e5ea482937837fd6a5dc93e8a1` | `25:232` |
| [wotex-app-dark-512.png](wotex-app-dark-512.png) | 512 × 512 | 39497 | `2eeeda6784e54053e0812ada47bdb43bca6c99daf3f6c136a953b748254bc66e` | `25:245` |

## Export checks

On 2026-10-21, the three SVGs passed XML/reference checks with no scripts,
external images, text or raster content. All three have the same six path data
values and `0 0 1077 765` viewBox; their paint treatments differ. The original
source hash above was checked separately.

All eight PNGs passed signature, chunk-integrity and dimension checks. Favicon
and application exports retain transparent pixels. Each light/dark pair has
identical alpha geometry. Their visible artwork fits a centered circle of
radius 40% of the canvas size. The measured maximum radii were 10.1242 of 12.8
pixels for the favicon, 62.6139 of 76.8 for the 192-pixel icon, and 167.0045 of
204.8 for the 512-pixel icon. The crop rule follows the
[Web Application Manifest Working Draft of 16 October 2026](https://www.w3.org/TR/2026/WD-appmanifest-20261016/#icon-masks).
It is an artwork check, not manifest/browser conformance. Native treatment,
size, application and social specimens were visually reviewed. No font binary
is distributed in these exports.
