# What the probes measured

Glass Pearls' probes are ForeverProbe modules in `Tools/` (never packaged). Each finding has its build.

## LFGWhoProbe: exact /who from the group finder (#168)

`/fp steps lfgwho who` and `who2`. Deploy with
`pwsh C:\Projects\WoW\References\Tools\Deploy-Probe.ps1 -Path Tools\LFGWhoProbe`. The key is an override binding
(CTRL-SHIFT-F10) that clicks the probe's own button, because a probe can't ship a `Bindings.xml`.

### Round 1, 2026-11-29, 1.60.1.71139 (run #573)

The exact filter is `WHO_TAG_EXACT` (`"x-"`) plus `C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator(name)`. That
turns the space between a Forever first name and surname into `-`. The origin was `Enum.SocialWhoOrigin.Social` (1).

- **With the route left alone** (Browse shown, the Who tab never shown this session), the answer comes **only as
  chat**: no `WHO_LIST_UPDATE`. There are two `CHAT_MSG_SYSTEM` lines about 0.3 s after the send. Both were plain,
  outside an instance. The player's line carries a player link, then `]: Level 43 Troll Priest <guild> - Gadgetzan`;
  the second line is `1 |4player:players; total`. The finder stays on Browse (`selectedTab` 2), and the owner saw both
  lines in chat.
- **The area is the sub-zone**: "Gadgetzan" where `GetZoneText()` said "Tanaris", and "The Maker's Terrace" for
  another player.
- **Accepted from both triggers**: `SendWho` from a key press (an override binding's click) and from a
  `HookScript("OnClick")` on a listing row ran, with no `ADDON_ACTION_BLOCKED` or `_FORBIDDEN`. A member of a 3-person
  group with no `areaName` was found this way.
- **A name nobody has**: one `CHAT_MSG_SYSTEM` line, `0 |4player:players; total`, about 0.4 s later. No
  `WHO_LIST_UPDATE`.
- **The control, `SetWhoToUi(true)` first**: one `WHO_LIST_UPDATE`. `GetNumWhoResults` gave 1 of 1, and
  `GetWhoInfo(1).fullName` equalled the queried name, with the area "Gadgetzan". There was no chat line. Afterwards
  `LFGParentFrame.selectedTab` was **3** (Who), but the Browse page still showed and the Who page didn't. The owner
  saw no switch. That's `LFGWhoListMixin:UpdateWhoList`'s `PanelTemplates_SetTab(LFGParentFrame, 3)` (WhoList.lua:274)
  running while the frame was already shown.

### Round 2

Pending: does `GetWhoInfo` hold a chat-routed answer? Does a name nobody has empty the list? Is the Who tab drawn as
selected, and does the finder reopen on it, after a UI-routed answer?
