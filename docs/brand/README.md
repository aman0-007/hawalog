# Wheezel brand kit

![Brand sheet with the logo, colours, AQI levels and type](brand-sheet.png)

**Name:** Wheezel, from *wheeze* and *weasel*. **Line:** The longer the weasel, the worse the air.

## Files

| File | Use it for |
| --- | --- |
| `logo-dark` | Light or periwinkle backgrounds |
| `logo-light` | Ink or other dark backgrounds |
| `mark-dark`, `mark-light` | The "w" alone, where the full name does not fit |
| `icon` | App icon and profile pictures |
| `faces/` | The six AQI levels |
| `weasel-3d.png` | The 3D weasel from the Android widget |
| `social-preview.png` | Link previews, 1280 × 640 |

Use the SVG files when you can. The PNG files have see-through backgrounds.

## Logo

- Keep free space around it of at least the height of the "w".
- Smallest width: 96 px for the logo, 24 px for the icon.
- Do not stretch, tilt, outline or recolour it. The nose, ears and tail tip always stay pink.

## Colours

| Name | Light mode | Dark mode |
| --- | --- | --- |
| Page | Periwinkle `#b4bfff` | Night `#17113d` |
| Cards | White `#ffffff` | Dusk `#241b57` |
| Text | Ink `#20174f` | `#f3f1ff` |
| Buttons | Ink `#20174f` | `#ff9cc6` |
| Nose, ears, tail tip | Nose pink `#ff86b8` | Nose pink `#ff86b8` |

| AQI level | Range | Light mode | Dark mode |
| --- | --- | --- | --- |
| Good | 0 to 50 | `#1e9e5a` | `#3cc47c` |
| Satisfactory | 51 to 100 | `#8dbf3f` | `#a9d65c` |
| Moderate | 101 to 200 | `#f0c419` | `#f5d04a` |
| Poor | 201 to 300 | `#f08a24` | `#f79d45` |
| Very poor | 301 to 400 | `#d93a2b` | `#f0604f` |
| Severe | 401 and above | `#7e1f2f` | `#b8475a` |

Use the level colours only for AQI, and always beside the number and the level's name. Never show AQI by colour alone.

## Type

[Fredoka](https://fonts.google.com/specimen/Fredoka), SIL Open Font License. SemiBold (600) for headings and numbers,
Medium (500) for buttons and names, Regular (400) for the rest. The font files are in `app/assets/fonts`.

## The weasel

- It is always white and flat, except in the Android widget, where it is 3D.
- Its length shows the AQI. Do not use a long weasel for clean air.
- Its eyes get more tired at each level. Wheeze lines appear from Poor.

## Words

Short, plain and calm. Say what the air is like and how sure we are. No jokes about people's health.

## Change it

`python docs/brand/build.py` makes every file here again, except `weasel-3d.png`.
