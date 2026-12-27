# Profit & Loss

A tiny session gold tracker with seven days of daily history for **World of Warcraft: Forever**, targeting interface **16001**. No libraries, minimap button, bag scans, chat parsing, or configuration panel.

![Design preview](docs/preview.png)

The base layout is **280 × 224 UI units** on Session and **280 × 328** on History, displayed at **75% by default** (roughly 210 × 168 and 210 × 246 pixels with the default UI-scale compensation). The flat dark skin takes its cues from [ElvUI's dark panel styling](https://github.com/tukui-org/ElvUI/blob/main/ElvUI/Game/Shared/Defaults/Profile.lua): opaque charcoal panels, thin black borders, and a restrained blue active-tab accent. Regular text is **14-point**, the main net is **24-point**, and smaller headings are **13-point**, before scaling. The wider standard WoW font has no outline, and brighter labels/currency units improve contrast. Green/red numbers show profit/loss. Session has a recessed net panel and a centered flat Reset button. History keeps its seven simple rows, hover details, and combined net. The preview shows the base layout at 100%; WoW's font rendering may differ.

This is a standalone skin and does not require ElvUI or bundle its code, fonts, or textures. It uses WoW's built-in standard font and solid textures. Theme colors and font settings are centralized in `ProfitAndLoss/Theme.lua`. The visual update does not change accounting, saved sessions, or history.

The layout compensates for global UI scales below 100% so the text stays readable. It widens to fit longer amounts and responds when the game window or UI scale changes. A screen-space limit keeps the panel on screen; if the exact amount still cannot fit, it uses an explicitly approximate label such as `~+1.2kg` at the same font size. Hover the net panel, history day, or weekly total for the exact gold/silver/copper amount. Saved amounts always retain full precision.

The default scale is **0.75**. Use `/pnl scale 0.75` to restore it, `/pnl scale 0.5` for 50%, `/pnl scale 1` for 100%, or `/pnl scale 1.25` for 125%. Existing saved preferences are kept. The preference is saved per character; accepted values are **0.25 to 2**. Screen-space limits take priority on very small displays.

## Install

Extract `dist/ProfitAndLoss-0.3.3.zip` into your Forever client's `Interface/AddOns` directory. The final layout must be:

```text
_forever_/Interface/AddOns/ProfitAndLoss/ProfitAndLoss.toc
_forever_/Interface/AddOns/ProfitAndLoss/Ledger.lua
_forever_/Interface/AddOns/ProfitAndLoss/Theme.lua
_forever_/Interface/AddOns/ProfitAndLoss/Display.lua
_forever_/Interface/AddOns/ProfitAndLoss/History.lua
_forever_/Interface/AddOns/ProfitAndLoss/Addon.lua
```

Alternatively, copy the repository's `ProfitAndLoss` folder there. Fully restart the game after first installing, then enable **Profit & Loss** on the character selection screen.

When upgrading, replace the whole addon folder so `History.lua` and `Theme.lua` are included. Your saved per-character settings, session, and history remain compatible; leave your `WTF` saved-data folder intact.

## Use

Tracking starts automatically when you enter the world. Drag the heading to move the window. **Reset** starts a fresh session after confirmation. The **x** hides the window while tracking continues.

The current session is kept across logouts, disconnects, and `/reload` until you press Reset. Only gold changes observed while in the world are recorded. On login/reload, the current wallet establishes a fresh baseline without counting the wallet difference as income or spending.

| Command | Action |
| --- | --- |
| `/pnl` | Toggle the window |
| `/pnl show` / `/pnl hide` | Show or hide |
| `/pnl session` / `/pnl history` | Open the selected tab |
| `/pnl reset` | Confirm a new session |
| `/pnl lock` / `/pnl unlock` | Lock or unlock dragging |
| `/pnl center` | Recover the window to the center of the screen |
| `/pnl scale 0.75` | Restore the default 75% size; use `1` for 100% |

`/profitandloss` is an alias. Hover the heading for the accounting explanation.

## What the numbers mean

- **Session net:** recorded income minus spending since Reset, plus any explicitly restored net. Login and logout do not count as transactions.
- **In / Out:** positive and negative changes reported by the client, respectively.

Looted coins, vendor sales, repairs, travel, training, auction payments, mail, trades, and any bank transfers that change carried gold all affect the totals. This first version measures **cash flow**: it cannot distinguish a transfer from earnings, and it does not estimate the value of unsold items. If the client combines several changes into one money event, In and Out reflect that combined change. Net remains the wallet difference.

Each character keeps its own position, visibility, lock setting, session, and history. Reset clears only the session totals, keeping daily history intact.

## Session persistence and history protection

Version 0.2.0 started a new session on each login and read the wallet again during logout. If character data was unavailable then, a zero balance could be counted as spending the entire wallet. Version 0.2.1 saves the latest observed totals on every money event, pauses tracking when leaving the world, and saves that state at logout without reading the wallet again. Legitimate spending down to zero while in the world still counts.

Version 0.2.2 keeps those persistence fixes and makes history read-only through addon controls. Reset asks for confirmation, then zeros the current session's In, Out, and Net using the last observed wallet as its baseline. It does not record a gold movement or change any day's totals. The day's history continues accumulating actual gold changes across all session resets.

History changes only when actual gold changes are observed and when dates expire from the seven-day window. Tabs, visibility, position controls, login, logout, and Reset do not clear or rewrite it. The manual repair command introduced in 0.2.1 has been removed. There is no history reset, clear, or edit action.

Any totals already repaired with 0.2.1 remain compatible and unchanged on upgrade. They keep the known restored net separate from subsequently observed In/Out, since the original gross breakdown is unavailable. Existing incorrect data is not automatically guessed or rewritten from the bag balance.

WoW controls when SavedVariables reach disk. The addon keeps them current in memory, but a client crash or forced process termination can still lose changes since the game's last disk save.

## Seven-day history

History retains **today and the previous six calendar days**, using the realm's calendar and midnight, rather than the daily quest reset or your computer's local clock. Today's totals update as gold changes; all sessions on the same date contribute to the same daily entry. Positive net is profit; negative net is loss. The bottom **7-day net** combines the seven daily results.

Days without recorded activity show `0c`. History starts when version 0.2.0 is installed; earlier activity cannot be recovered. It tracks observed gold changes while the addon is running and does not infer earnings from wallet differences while logged out.

On login, each gold change, tab opening, and a lightweight once-per-minute calendar check, the addon rolls the window forward as needed. Money changes are assigned to the current realm date immediately. Idle rows refresh within a minute of midnight. Dates outside the seven-day window are removed, including after a long absence. Only seven small records containing income, spending, and an optional restored net are saved per character; there is no transaction log, scrolling list, or per-frame timer.

## Compatibility and validation

Forever uses a modern UI API. This addon targets `16001` and uses the global `GetMoney()` API documented in the [Forever client source](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua), basic frames with `BackdropTemplate`, and `PLAYER_MONEY`, `PLAYER_ENTERING_WORLD`, `PLAYER_LEAVING_WORLD`, and `PLAYER_LOGOUT` events. The [client's system event definitions](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemDocumentation.lua) include the lifecycle events. The [Forever addon kit's measured client baseline](https://github.com/Thunderz96/forever-addon-kit) documents the interface version and modern client architecture.

History uses `C_DateAndTime.GetCurrentCalendarTime()` and `AdjustTimeByDays()` from the [Forever calendar API definitions](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua), so the client handles month lengths, leap years, and calendar-day arithmetic.

Local validation:

```sh
lua5.1 tests/run.lua
luac5.1 -p ProfitAndLoss/Ledger.lua ProfitAndLoss/Theme.lua ProfitAndLoss/Display.lua ProfitAndLoss/History.lua ProfitAndLoss/Addon.lua
python3 scripts/package.py
```

The tests cover money movements, duplicate events, zero balance, saved-state recovery, reloads, zone changes, hidden tracking, reset confirmation, and session persistence across login. History checks cover daily income/spending, negative weekly totals, exactly seven dates, expiry after long absences, midnight rollover, year boundaries, leap days, DST dates, tab switching, and preservation across session resets and logins. Regression tests reproduce a +4g session with a 172g wallet during zero/unavailable-wallet logout and disconnect without a logout event. They also verify real spending to zero, compatibility with previously restored totals, that manual controls preserve every field of all seven dates, and that post-reset earnings continue contributing to daily history once. Readability checks cover compensation for a low global UI scale, narrow/short viewports, long totals, explicit approximate labels, size preference persistence, fixed readable font sizes, and unchanged accounting through layout changes. UI event tests use a small simulated WoW environment. **Version 0.3.3 has not yet been tested inside the Forever client.**

In-game acceptance check: sell something, buy something or repair, compare net against the observed wallet changes, then `/reload`. Confirm the totals survive, zoning does not reset them, hiding continues tracking, and logging out and back in preserves the session and history. Check dragging, position persistence, reset cancellation/acceptance, and your preferred UI scale.

On History, verify today's net changes by the same amount, hover to compare income/spending, then reset Session and confirm History remains unchanged. Confirm history survives logout/login and shows the right dates and totals when the realm date changes.

`docs/preview.svg` is a design reference, not a captured in-game screenshot. The install ZIP contains only the six addon files.
