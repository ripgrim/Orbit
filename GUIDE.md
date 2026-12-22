# Orbit Admin for Vortex

Orbit is a self-contained preview with 45 commands. It runs inside a Vortex game. Only the owner and assigned staff see the dashboard.

## Install in three steps

1. Open [Orbit-Installer.html](https://github.com/ripgrim/Orbit/releases/latest/download/Orbit-Installer.html) in a browser. Paste your Vortex profile URL or numeric user ID. Check the linked profile, then download your package. The installer runs offline and does not verify who owns the profile. The ID you choose gets full control of Orbit.
2. Open your existing game in Studio and import the downloaded **Orbit - ID.vrtx** once. Press **Play** and check that Orbit shows **Owner**, your username and **Storage connected**. If the button is missing, check the signed-in account and Output before publishing.
3. Publish and join the live game. To add someone, choose **Players → Staff** on their row, then **Moderator** or **Admin**. For offline users, choose **Staff → Find account** and confirm their name and ID. Studio playtests save to local storage, so assign live staff in the published game.

For a standalone project with a floor and spawn, select **Download standalone demo** in the installer. Open the file through Welcome and press Play as the owner. Commands and Theme open together. Never import the demo alongside the game package.

For manual setup, download [Orbit.vrtx](https://github.com/ripgrim/Orbit/releases/latest/download/Orbit.vrtx) or [Orbit-Demo.vrtx](https://github.com/ripgrim/Orbit/releases/latest/download/Orbit-Demo.vrtx). Replace the zeros in `local OWNER = 0000000000000000` in **ServerScriptService → Orbit** with your numeric user ID before pressing Play. Both templates stop on startup until an owner is configured.

## Daily use

Press **;** to open the private command bar or select **Orbit** on screen. Enter a command and press Return. **Escape** closes the admin windows. You can drag, resize and collapse windows individually.

- **Commands** or `;cmds` lists the commands the server allows you to run. Search by name, alias, description or usage. Switch between Rank, Category and None. Hover for help. Choose a name to open a utility or fill in the command bar. **Players → Actions** supplies the target ID for player commands.
- **Theme** or `;theme` opens the green theme editor. Select a swatch or its label, enter a six-digit hex color and press Return or **Apply**. **Reset Defaults** previews the original colors. **Save Theme** makes your changes persist.
- **Keybinds** or `;keybinds` changes the private bar shortcut. Save the shortcut to keep it. Both save buttons store the current colors and shortcut together under your user ID in `OrbitAppearance_v1`. Wait six seconds between saves.
- **Ranks** lists online players by rank. **Logs** groups this server's last 30 successful actions by staff member when you select Player. Use **R** to refresh a list.
- **Bans** lets you enter a player, duration and reason, then review and confirm the ban. **Unban** prepares the command for review in the private bar.

| Role | Available actions |
| --- | --- |
| Player | When public chat commands are enabled, use `;cmds`, `;credits`, `;info`, `;keybinds`, `;numplayers`, `;ping`, `;ranks`, `;theme` and `;timedate` |
| Moderator | Send hints, messages and notifications, view logs and bans, go to, bring, freeze, unfreeze, warn, kick, issue a new temporary ban up to seven days |
| Admin | Moderator actions plus alerts, server announcements, health, movement, unequip, server time, longer bans up to 365 days, permanent bans and unban |
| Owner | All actions, staff management and the public chat switch |

Staff cannot act on peers or higher roles. You can use character commands on yourself. Banning someone removes their staff access. Unbanning does not restore the role. Warnings go to the target privately. Reasons pass through Vortex text filtering.

Try these in the bar. Use exact usernames, numeric IDs or `me`. Prefix an ambiguous username with `@`. Public chat commands start disabled. Enabling them under Settings lets staff prefix commands with `;` in public, filtered chat. Use the private bar for moderation. Enabling chat also lets players see the ranks of online players. Players never receive offline staff records, bans or the action log.

`hint`, `message`, `notify` and `alert` send filtered text to one eligible player. Add the prefix `server` to reach the current server, for example `serverhint Round starts in 30 seconds`. Short aliases are `h`, `m`, `n` and `a` for individual messages. Text is limited to 120 bytes. One submission runs one command.

| Example | Result |
| --- | --- |
| `speed me 32` | Change walking speed |
| `unspeed me` | Restore the original speed on this character |
| `heal all` | Heal eligible players, including yourself |
| `bring others` | Bring eligible players to you |
| `time 18` | Set this server's clock to 18:00 |
| `ban @alex 2h Spamming` | Ban an account for two hours |
| `unban @alex` | Lift the ban |

The command list also includes `goto`, `freeze`, `unfreeze`, `warn`, `kick`, `kill`, `jump`, `sit`, `stand`, `unequip`, `health`, `power`, `unpower`, `maxhealth`, `unmaxhealth`, `day`, `night`, `staff` and `chat`. Mass targeting works for heal, bring, jump, sit, stand, speed, power, maxhealth and their resets. Moderation takes one exact target. Character changes end on respawn and game scripts can override them.

## Recovery and limits

To update or recover from a wrong ID, remove the following objects if present in Studio and import one new package. Check the owner before publishing. Remove the same objects to uninstall. Saved roles and bans remain in the game's DataStore across replacements, including changes of owner. Review staff after changing owners. Do not distribute a personalized file as a generic installer.

- ServerScriptService → Orbit and OrbitCommands
- StarterPlayerScripts → OrbitClient
- ReplicatedStorage → OrbitEvent and the OrbitUI folder

The owner ID is embedded in the server script. There is no first-join claim or Studio-wide permission bypass. Server checks cover command access, target rank, filtering and saved changes. A duplicate with the same server object names stops initialization.

This preview targets small games. One versioned DataStore record (`OrbitAdmin_v1`, key `policy`) holds up to 64 staff, 200 active bans and the public chat preference. Changes use UpdateAsync and may queue. Other servers poll every 30 seconds. Access changes can take that long or longer during outages. Bans are enforced in game by kicking players after the ban list loads. A player may enter before that check. If storage is unavailable, the owner retains local controls, saved edits stop and other staff lose access until recovery. Cached bans continue to apply. A new server without a successful read cannot enforce existing bans yet.

## Source and credits

Orbit adapts [OrangeCash090’s VRTX Admin](https://github.com/OrangeCash090/VRTX-Admin/tree/bfc5909629ee07a8217c7633b112f16cf02017e2) at `bfc5909` under the [MIT license](VRTX-Admin.LICENSE). The package includes the license, VTGui, WindowUtils, all eight window modules, the shared rank, category and parser helpers, and RBXUtility with its original JSON attribution. The launcher uses RBXUtility.Create. The upstream project also credits Dear ImGui, Roblox Core-Scripts, Adonis and Waset’s avatar headshot method.

Orbit adds a theme editor and keybinds. Its server handles roles, owner ID, targeting rules, storage and remote events.

## Build and verify

Use Node 24 or newer. Run `npm ci --ignore-scripts`, then `npm test` to build both templates and the offline installer in `dist/` and run the installer, serialization and Luau tests. To generate personalized files locally as well, run `npm run build -- 12345` with your own ID. Keep those files private.

CI builds the Go compressor in `Tools/vrtx` and passes its path in `VRTX_CLI`. Local builds use Node's Zstandard encoder when that variable is unset. Pushing a version tag such as `v0.2.0` publishes the tested files with SHA-256 checksums.

Automated tests run the packaged VTGui code with simulated services and players. They check layout coordinates, actions and state changes. Native rendering and live multiplayer still need a playtest. Before production use, test a separate copy with two accounts. Check the owner badge, verify the second account has no controls, promote it, reconnect to check persistence, then revoke access. Check ban enforcement and expiry in a private test game.
