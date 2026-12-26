# Profit & Loss

A tiny session gold tracker with seven days of daily history for **World of Warcraft: Forever**, targeting interface **16001**. No libraries, minimap button, bag scans, chat parsing, or configuration panel.

![Design preview](docs/preview.png)

The window is **236 × 176 UI units** on Session and **236 × 252** on History, before your WoW UI scale. A charcoal background, thin border, muted gold heading, green profit, and coral losses keep it readable without competing with the game. Session shows net gold, income, spending, and a centered Reset button. History shows seven simple daily net rows and their combined net at the bottom. Hover a day for its income and spending. The preview shows both tabs at twice their native size; WoW's font rendering may differ.

## Install

Extract `dist/ProfitAndLoss-0.2.0.zip` into your Forever client's `Interface/AddOns` directory. The final layout must be:

```text
_forever_/Interface/AddOns/ProfitAndLoss/ProfitAndLoss.toc
_forever_/Interface/AddOns/ProfitAndLoss/Ledger.lua
_forever_/Interface/AddOns/ProfitAndLoss/Display.lua
_forever_/Interface/AddOns/ProfitAndLoss/History.lua
_forever_/Interface/AddOns/ProfitAndLoss/Addon.lua
```

Alternatively, copy the repository's `ProfitAndLoss` folder there. Fully restart the game after first installing, then enable **Profit & Loss** on the character selection screen.

When upgrading, replace the whole addon folder so the new `History.lua` file is included. Your saved per-character settings and session data remain compatible.

## Use

Tracking starts automatically when you enter the world. Drag the heading to move the window. **Reset** starts a fresh session after confirmation. The **x** hides the window while tracking continues.

| Command | Action |
| --- | --- |
| `/pnl` | Toggle the window |
| `/pnl show` / `/pnl hide` | Show or hide |
| `/pnl session` / `/pnl history` | Open the selected tab |
| `/pnl reset` | Confirm a new session |
| `/pnl lock` / `/pnl unlock` | Lock or unlock dragging |
| `/pnl center` | Recover the window to the center of the screen |

`/profitandloss` is an alias. Hover the heading for the accounting explanation.

## What the numbers mean

- **Session net:** income minus spending, matching the change in your character's carried gold since this session began.
- **In / Out:** positive and negative changes reported by the client, respectively.

Looted coins, vendor sales, repairs, travel, training, auction payments, mail, trades, and any bank transfers that change carried gold all affect the totals. This first version measures **cash flow**: it cannot distinguish a transfer from earnings, and it does not estimate the value of unsold items. If the client combines several changes into one money event, In and Out reflect that combined change. Net remains the wallet difference.

Each character keeps its own position, visibility, lock setting, and history. `/reload` preserves the session; a new login starts a fresh session. Reset clears only the session totals, keeping daily history intact.

## Seven-day history

History retains **today and the previous six calendar days**, using the realm's calendar and midnight, rather than the daily quest reset or your computer's local clock. Today's totals update as gold changes; all sessions on the same date contribute to the same daily entry. Positive net is profit; negative net is loss. The bottom **7-day net** combines the seven daily results.

Days without recorded activity show `0c`. History starts when version 0.2.0 is installed; earlier activity cannot be recovered. It tracks observed gold changes while the addon is running and does not infer earnings from wallet differences while logged out.

On login, each gold change, tab opening, and a lightweight once-per-minute calendar check, the addon rolls the window forward as needed. Money changes are assigned to the current realm date immediately. Idle rows refresh within a minute of midnight. Dates outside the seven-day window are removed, including after a long absence. Only seven small records containing income and spending are saved per character; there is no transaction log, scrolling list, or per-frame timer.

## Compatibility and validation

Forever uses a modern UI API. This addon targets `16001` and uses the global `GetMoney()` API documented in the [Forever client source](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua), basic frames with `BackdropTemplate`, and `PLAYER_MONEY`, `PLAYER_ENTERING_WORLD`, and `PLAYER_LOGOUT` events. Session handling uses the entering-world reload flag, avoiding a reset on zone changes. The [Forever addon kit's measured client baseline](https://github.com/Thunderz96/forever-addon-kit) documents the interface version and modern client architecture.

History uses `C_DateAndTime.GetCurrentCalendarTime()` and `AdjustTimeByDays()` from the [Forever calendar API definitions](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua), so the client handles month lengths, leap years, and calendar-day arithmetic.

Local validation:

```sh
lua5.1 tests/run.lua
luac5.1 -p ProfitAndLoss/Ledger.lua ProfitAndLoss/Display.lua ProfitAndLoss/History.lua ProfitAndLoss/Addon.lua
python3 scripts/package.py
```

The tests cover money movements, duplicate events, zero balance, saved-state recovery, reloads, zone changes, hidden tracking, reset confirmation, and a fresh login. History checks cover daily income/spending, negative weekly totals, exactly seven dates, expiry after long absences, midnight rollover, year boundaries, leap days, DST dates, tab switching, and preservation across session resets and logins. UI event tests use a small simulated WoW environment. **This has not yet been tested inside the Forever client.**

In-game acceptance check: sell something, buy something or repair, compare net against your starting gold, then `/reload`. Confirm the totals survive, zoning does not reset them, hiding continues tracking, and logging out and back in starts at zero. Check dragging, position persistence, reset cancellation/acceptance, and your preferred UI scale.

On History, verify today's net changes by the same amount, hover to compare income/spending, then reset Session and confirm History remains unchanged. Confirm history survives logout/login and shows the right dates and totals when the realm date changes.

`docs/preview.svg` is a design reference, not a captured in-game screenshot. The install ZIP contains only the five addon files.
