# What the probes measured

Glass Pearls' probes are ForeverProbe modules in `Tools/` (never packaged). Each finding has its build.

## MuteProbe: the noisy sounds and MuteSoundFile (#200)

`/fp steps mute sounds`, 2026-12-09, 1.60.1.71346 (runs #1063-#1064). The candidates were traced from the client's
tables (SpellXSpellVisual, SpellVisualEvent, SpellVisualKitEffect, CreatureModelData, CreatureSoundData,
SoundKitEntry); the owner listened to each, then checked at Orgrimmar's auction house.

- **By ear, the Ghost Wolf noise is the wolf model's idle sounds** (each candidate played alone): CreatureSoundData
  43's fidget, soundkit 1018, files 564211 and 564217 (model 18430, every wolf model's sound data). Not the form's start (569026), its alert and
  aggro (564224, 564222), nor the spell's cast (569766) and precast (568938), which hundreds of spells share.
- **The crafting sounds**: Alchemy's soundkit 1105 (569793, 569802, 569812), First Aid's 6425 (569815) and 48
  (567944): all three heard at the mailbox.
- **At the auction house** with the wolves around: muting the form, the idle sounds, the alert and the aggro
  made the noise stop. The idle sounds alone weren't tried there, so the pearl's wolves group mutes the idle, alert
  and aggro sounds (all wolf-only), not the form's, which mounts share.
- **`MuteSoundFile` stops an instance already playing**: the precast, played for 6 s, stopped when muted 2 s in.
- **A muted file doesn't play**: `PlaySoundFile` returned `willPlay` nil and nothing was heard. `MuteSoundFile` and
  `UnmuteSoundFile` return nothing (nil) and didn't throw.
- **A mute survives `/reload`**: muted before it, still silent after (`willPlay` nil). Not measured across a
  logout or a client exit.
- **`UnmuteSoundFile` brings it back**: `willPlay` true, heard.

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

### Round 2, 2026-11-29, 1.60.1.71139 (run #578)

- **The API holds a chat-routed answer.** With the route left alone, `C_FriendList.GetNumWhoResults()` gave 1 of 1 and
  `GetWhoInfo(1).fullName` equalled the queried name, with its area, by the time the first `CHAT_MSG_SYSTEM` line
  arrived (0.3-0.4 s after the send), and still 8 s later. There was no `WHO_LIST_UPDATE`. Before the first send the
  list read 0 of 0. A member of a 4-person group (no `areaName`) was found in "Krol'dok Stronghold"; the owner clicked
  the row twice, 8 s apart, and both lookups answered the same way.
- **A name nobody has empties the list**: 1 of 1 (the previous answer) before, 0 of 0 at its "0 players total" line.
- **The UI route, again**: one `WHO_LIST_UPDATE` 0.3 s after the send, 1 of 1, the name matched, the area "Hammerfall"
  (the sub-zone; `GetZoneText()` said "Arathi Highlands"). No who line in chat. `selectedTab` went from 2 to 3 with the
  Browse page still shown, but **the tabs didn't show it**: the owner saw Browse's tab still selected (screenshot).
- **The finder doesn't reopen on Who.** Closed and opened again, it showed tab 1 (the category page: Dungeons,
  Quests & Zones, Battlegrounds, Custom), not Who.
- Other system lines arrive while waiting ("<player> has come online", with a player link, 1-2 s after a send). Only
  a line read together with an exact name match in the list counts.
