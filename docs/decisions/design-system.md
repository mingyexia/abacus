# Abacus design system

Use **Pacific** for the dashboard, native Mac navigation and compact, keyboard-friendly tables for data entry. The dashboard should answer two questions at a glance. What am I worth today? How close am I to financial independence?

Take visual cues from the [shadcn/ui dashboard](https://ui.shadcn.com/examples/dashboard) for spacing, card layout and typography. Build the interface with SwiftUI and Swift Charts, following [Apple’s macOS conventions](https://developer.apple.com/design/human-interface-guidelines/designing-for-macos). Keep reusable views in Abacus. The [tech stack](tech-stack.md) requires no third-party UI kit.

## Dashboard

| Position | Content | Presentation |
| --- | --- | --- |
| Top | Net worth, FIRE target, FIRE progress | Three lightly tinted cards with a short label and one prominent value each |
| Middle | Wealth over time | A full-width chart with net worth and the changing target on the same dollar axis |
| Bottom left | FIRE progress over time | A percentage chart that can extend beyond 100% |
| Bottom right | Current wealth by account type | Labeled amounts by type, ordered for easy comparison |

Keep projections, balances due and penalty warnings in **Tax Planning**. Use a native sidebar to move between the dashboard, accounts, spending and tax planning.

At narrow window widths, stack the summary cards and lower charts in reading order. Keep full amounts visible. Reduce chart tick density before shrinking labels.

## Snapshot screens

Keep the dashboard heading and **Record Snapshot** action in place before the first save. Use the net-worth card for the first-snapshot prompt until a saved total is available.

Use the same canvas, title, tinted summary card and bordered table in the snapshot editor and replacement review. Lead with the selected date during entry and the new total during review. Use shared column headings for wide tables and labeled rows at narrow widths. Keep the editor actions visible while scrolling.

## Pacific palette

Follow the Mac’s light or dark appearance automatically. Give each financial measure the same color across cards, charts, legends and selected values. Define the colors once as named assets in sRGB.

| Role | Light | Dark | Visual cue |
| --- | --- | --- | --- |
| Net worth | `#1764EB` | `#70ADFF` | Solid blue line with a soft fill beneath it |
| FIRE target | `#E76810` | `#FF983E` | Dashed orange line |
| FIRE progress | `#009880` | `#32D8B9` | Teal line and percentage label |
| Dashboard background | `#F6F8FC` | `#13151B` | Canvas behind the cards |
| Card background | `#FFFFFF` | `#1D2028` | Base for charts and tinted cards |
| Primary text | `#182130` | `#F5F6FD` | Headings, labels and amounts |
| Secondary text | `#536074` | `#B5BFD1` | Dates, units and axis labels |
| Divider | `#E1E6ED` | `#383D49` | Card edges and chart gridlines |

Start with the selected preview’s **8% tint** for summary cards. Mix the measure color into the card background at 8% for the surface and 23% for the border. For large values, mix 77% of the measure color with 23% primary text. Keep small labels in the primary text color.

Use standard Mac controls and shortcuts. VoiceOver and full keyboard navigation are optional. Use system colors for native controls, focus and selection. Give warnings an icon and explicit text so an orange FIRE target never reads as an alert.

## Reusable views

Use the system font (San Francisco), tabular digits for financial values and SF Symbols for familiar actions. Start with 12-point card corners, 16 points of internal padding and 12–16 points between cards. Use subtle borders and leave room around the main chart.

| View | Behavior |
| --- | --- |
| Metric card | Use a short label above a large semibold value. Keep currency symbols, signs and percent marks visible. |
| History chart | Match legend swatches to line styles. On selection, show the date and exact values. |
| Money field | Right-align amounts, show cents during editing and preserve a typed zero. Give invalid entries a specific explanation beside the field. |
| Balance table | Show account, type, balance and last update. Keep the active field visible. |
| Import preview | Show parsed dates and values, flag affected rows and let the user review changes before saving. |
| Tax summary | Give federal and California results the same layout. Label tax, withholding and amount due or refund. Show penalty risk separately and name any missing inputs. |

## Review the workflows

- **Record a snapshot.** Choose a date once, enter all balances and save them together. A single-account edit should leave every other account’s last-update date visible.
- **Read historical data.** Show imported totals and percentages exactly as recorded. If account detail is unavailable, explain why. Keep missing amounts visually distinct from recorded zeros.
- **Check a projection.** A balance due and an incomplete penalty assessment can appear together. Both should remain understandable without color.
- **Check both appearances.** Use synthetic data with long amounts, negative values and progress above 100%. Verify contrast, focus indicators and chart labels at narrow and wide window sizes.
