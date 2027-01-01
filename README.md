# Profit & Loss

A small gold tracker for World of Warcraft: Forever. Shows session income, spending, and net profit, with daily totals for today and the previous six days.

![Session and history preview](docs/preview.png)

## Install

Copy the `ProfitAndLoss` folder into `_forever_/Interface/AddOns`, or extract the [addon ZIP](dist/ProfitAndLoss-0.4.7.zip) there.

```text
_forever_/Interface/AddOns/ProfitAndLoss/ProfitAndLoss.toc
```

Restart WoW and enable **Profit & Loss** in the AddOns menu. When updating, replace the addon folder and keep your `WTF` folder.

Drag the title to move the tracker. Click the minimap logo for settings, right-click it for history, or drag it to move the button. Hover for session, today, and seven-day totals. Theme, scale, position, visibility, and lock settings are saved per character. Scale defaults to 0.75 and supports 0.25–2.

Settings offer Dark or Light themes. Compact mode shows just the session net: drag it to move, click for history, or right-click for settings. Selecting the Session tab returns to the compact view.

**Announce** shares your current session net in Say when solo, Party when grouped, or Raid when raiding. Matchmade groups use instance chat. The default message switches between "I've earned…", "I've lost…", and "I've broken even today." Enable or disable each context in settings and customise the message using `{gold}` for the balance in gold, including a minus sign for losses. Messages send only when you press Announce; disabled contexts don't fall back to another channel. Compact mode has a small `>` announce button. The message and channel preferences are saved per character.

Settings include separate options to hide the tracker in parties and raids. It returns when you leave the group, unless manually hidden. Gold tracking continues while hidden.

Same-day logins and `/reload` keep your session. Logging in or reloading on a new realm day starts it at zero. **Reset clears only the current session.** Daily history keeps accumulating across resets, with older days removed automatically. Dates follow realm time.

Totals track changes in carried gold, including trades, mail, and bank transfers. Unsold items aren't valued.

To export, choose **Export history** in settings. Copy the CSV into a text editor and save it as `.csv`. It includes seven daily rows and a total. WoW addons can't save arbitrary files directly.

## Commands

| Command | Action |
| --- | --- |
| `/pnl` | Toggle the tracker |
| `/pnl settings` | Open settings |
| `/pnl export` | Export history as CSV |
| `/pnl show` / `/pnl hide` | Show or hide the tracker |
| `/pnl session` / `/pnl history` | Switch tabs |
| `/pnl reset` | Start a new session |
| `/pnl lock` / `/pnl unlock` | Lock or unlock the position |
| `/pnl center` | Bring the tracker to the centre |
| `/pnl scale 0.75` | Set the scale |

`/profitandloss` also works.

[Publishing releases](docs/PUBLISHING.md)
