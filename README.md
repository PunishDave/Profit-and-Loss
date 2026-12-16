# Profit & Loss

A tiny session gold tracker for **World of Warcraft: Forever**, targeting interface **16001**. No libraries, minimap button, bag scans, chat parsing, or configuration panel.

![Design preview](docs/preview.png)

The window is **236 × 174 UI units** before your WoW UI scale. A charcoal background, thin border, muted gold heading, green profit, and coral losses keep it readable without competing with the game. Net gold is the main number; income, spending, net per hour, and session time sit underneath. The preview shows the intended layout at twice its native size; WoW's font rendering may differ.

## Install

Extract `dist/ProfitAndLoss-0.1.0.zip` into your Forever client's `Interface/AddOns` directory. The final layout must be:

```text
_forever_/Interface/AddOns/ProfitAndLoss/ProfitAndLoss.toc
_forever_/Interface/AddOns/ProfitAndLoss/Ledger.lua
_forever_/Interface/AddOns/ProfitAndLoss/Display.lua
_forever_/Interface/AddOns/ProfitAndLoss/Addon.lua
```

Alternatively, copy the repository's `ProfitAndLoss` folder there. Fully restart the game after first installing, then enable **Profit & Loss** on the character selection screen.

## Use

Tracking starts automatically when you enter the world. Drag the heading to move the window. **Reset** starts a fresh session after confirmation. The **x** hides the window while tracking continues.

| Command | Action |
| --- | --- |
| `/pnl` | Toggle the window |
| `/pnl show` / `/pnl hide` | Show or hide |
| `/pnl reset` | Confirm a new session |
| `/pnl lock` / `/pnl unlock` | Lock or unlock dragging |
| `/pnl center` | Recover the window to the center of the screen |

`/profitandloss` is an alias. Hover the heading for the accounting explanation.

## What the numbers mean

- **Session net:** income minus spending, matching the change in your character's carried gold since this session began.
- **In / Out:** positive and negative changes reported by the client, respectively.
- **/ hr:** session net divided by elapsed session time, including idle time. It can fluctuate sharply at the start.
- **Time:** elapsed time in the current session. Loading between zones counts; time spent reloading the UI is excluded.

Looted coins, vendor sales, repairs, travel, training, auction payments, mail, trades, and any bank transfers that change carried gold all affect the totals. This first version measures **cash flow**: it cannot distinguish a transfer from earnings, and it does not estimate the value of unsold items. If the client combines several changes into one money event, In and Out reflect that combined change. Net remains the wallet difference.

Each character keeps its own position, visibility, and lock setting. `/reload` preserves the session; a new login starts fresh. Reset clears the current session without keeping a history.

## Compatibility and validation

Forever uses a modern UI API. This addon targets `16001` and uses the global `GetMoney()` API documented in the [Forever client source](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua), basic frames with `BackdropTemplate`, and `PLAYER_MONEY`, `PLAYER_ENTERING_WORLD`, and `PLAYER_LOGOUT` events. Session handling uses the entering-world reload flag, avoiding a reset on zone changes. The [Forever addon kit's measured client baseline](https://github.com/Thunderz96/forever-addon-kit) documents the interface version and modern client architecture.

Local validation:

```sh
lua5.1 tests/run.lua
luac5.1 -p ProfitAndLoss/Ledger.lua ProfitAndLoss/Display.lua ProfitAndLoss/Addon.lua
python3 scripts/package.py
```

The tests cover money movements, duplicate events, zero balance, negative rates, saved-state recovery, reloads, zone changes, hidden tracking, reset confirmation, and a fresh login. UI event tests use a small simulated WoW environment. **This has not yet been tested inside the Forever client.**

In-game acceptance check: sell something, buy something or repair, compare net against your starting gold, then `/reload`. Confirm the totals survive, zoning does not reset them, hiding continues tracking, and logging out and back in starts at zero. Check dragging, position persistence, reset cancellation/acceptance, and your preferred UI scale.

`docs/preview.svg` is a design reference, not a captured in-game screenshot. The install ZIP contains only the four addon files.
