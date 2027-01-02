<p align="center">
  <a href="README.md">简体中文</a>　·　<strong>English</strong>
</p>

<h1 align="center">
  <img src="docs/images/aegis-grid-en.jpg" alt="Aegis Grid · 星轨协议" width="100%">
</h1>

<p align="center">
  <strong>Windows x64 · Linux x64 · Web</strong> · Solo / 2–4 player desktop co-op · English / 简体中文 · Demo 0.11.0
</p>

<p align="center">
  <a href="#play-the-demo">Play</a> · <a href="#ace-trial">Ace Trial</a> · <a href="#desktop-co-op">Co-op</a> · <a href="docs/Play.md">Flight manual</a> · <a href="#run-from-source">Source</a>
</p>

**Aegis Grid (星轨协议)** is a 2D bullet hell shooter built around momentum. Release <kbd>W</kbd> and your ship keeps moving. Swing the nose around to fire at a pursuer, or press <kbd>Shift</kbd> in a fast turn to catch incoming rounds in your drift trail. Beams cut straight through it.

## Play the demo

**[Play solo on itch.io](https://timechess.itch.io/aegis-grid)** · **[Download for desktop](https://github.com/timechess/aegis-grid/releases)** · [0.11.0 release notes](docs/releases/0.11.0.md)

Use a keyboard and mouse. All solo modes are available in the browser. For LAN co-op, everyone needs the same release on Windows or Linux.

**First flight**　Hold Space or the left mouse button to speed through startup. Press **1** or **2** when prompted to choose your assistant’s personality, then press any key at the link prompt. Select **Solo flight → Aegis Grid** to start a run. For seven short lessons on flying, drifting and ramming, open **Procedures → Flight training**.

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/bridge-en.jpg"><img src="docs/images/0.11.0/bridge-en.jpg" alt="Choose solo or fleet operations on the bridge" width="100%"></a><br>
      Choose solo or fleet operations on the bridge
    </td>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/departure-en.jpg"><img src="docs/images/0.11.0/departure-en.jpg" alt="Launch into orbit" width="100%"></a><br>
      Launch into orbit
    </td>
  </tr>
</table>

<details>
<summary>Downloads, launch instructions and local Web hosting</summary>

Choose a ZIP under **Assets**. Extract the entire desktop archive and keep the WebRTC library beside the executable.

| Platform | Archive | Launch |
| --- | --- | --- |
| Windows x64 | `Aegis-Grid-Windows-x86_64.zip` | Run `Aegis Grid.exe` |
| Linux x86_64 | `Aegis-Grid-Linux-x86_64.zip` | Run `./AegisGrid.x86_64` |
| Web | `Aegis-Grid-Web.zip` | Host the files on a web server or upload the ZIP to itch.io |

If the Linux executable loses its permissions, run `chmod +x AegisGrid.x86_64`. For local Web play, run `python3 -m http.server 8000 --bind 127.0.0.1` inside the extracted Web folder and open [the local page](http://127.0.0.1:8000/) in a WebGL 2 browser. Click inside the game to enable input and audio.

</details>

## A solo voyage

### Fly through 15 waves

Pick a Patrol, Hostile or Critical sector. Defeat the wave 15 boss to finish the voyage. Each voyage draws four different bosses from a roster of seven for waves **4, 8, 14 and 15**. Clear the escorts first, then look for a chance to interrupt the boss. In the final battle, the boss marks three positions along your flight path and strikes them a moment later. Check your wake before doubling back.

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/butterfly-en.jpg"><img src="docs/images/0.11.0/butterfly-en.jpg" alt="Mirror Moth · Shatter the blue reflection to interrupt a dive" width="100%"></a><br>
      Mirror Moth · Shatter the blue reflection to interrupt a dive
    </td>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/jellyfish-en.jpg"><img src="docs/images/0.11.0/jellyfish-en.jpg" alt="Lantern Jelly · Follow the golden eyes to track the real one" width="100%"></a><br>
      Lantern Jelly · Follow the golden eyes to track the real one
    </td>
  </tr>
</table>

### Refit in port

Choose a strategy, then see what’s in stock this run. The catalog spans **18 protocols and 148 modules**. Your ship has **eight slots**. Merge three identical standard modules into an elite and pick one of three bonus rewards. Scout the next formation before deciding whether that last slot goes to shields or firepower.

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/shop-en.jpg"><img src="docs/images/0.11.0/shop-en.jpg" alt="Refresh the shop or freeze stock for the next port" width="100%"></a><br>
      Refresh the shop or freeze stock for the next port
    </td>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/loadout-en.jpg"><img src="docs/images/0.11.0/loadout-en.jpg" alt="Swap modules between cargo and the eight slots on your ship" width="100%"></a><br>
      Swap modules between cargo and the eight slots on your ship
    </td>
  </tr>
</table>

- **Comet** turns drifts into fire trails with three pieces equipped. Sweep the flames across the same ship three times in two seconds to trigger a blast.
- **Vanguard** rewards close passes. Approach under shield and boost just before impact. Aim again after each rebound and fire another boost to chain up to five rams.
- **Boss rewards** come with a price. The first three boss victories offer free modules at tiers 3, 5 and 6 respectively. Each choice brings an Ordeal that lasts for the rest of the run, making enemies tougher or their shots more dangerous.

## Ace Trial

Clear a Critical sector in **Aegis Grid** or **Autopilot**, then open **Solo flight → Ace Trial**. Keep up to **19 winning builds**. Replacing one leaves its original voyage record intact.

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/trial-en.jpg"><img src="docs/images/0.11.0/trial-en.jpg" alt="Choose modifiers · Press F for an overview or Tab for details" width="100%"></a><br>
      Choose modifiers · Press F for an overview or Tab for details
    </td>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/lyre-en.jpg"><img src="docs/images/0.11.0/lyre-en.jpg" alt="Star Lyre · Change course before the strings tighten" width="100%"></a><br>
      Star Lyre · Change course before the strings tighten
    </td>
  </tr>
</table>

Set your risk with **46 general modifiers and seven boss modifiers**, up to a maximum of 134. Make the spine of Ouroboros invulnerable and only the head takes damage. Give the Star Lyre its Symphony of Fate and at half health it adds new strings to its regular attacks.

**Beat all seven bosses in a row to earn a clear mark for each tier you selected.** Keep going for a longer streak. Even if you lose later, the marks are yours. Save after a victory if you need a break. Starting the next fight consumes the save. Defeat or leaving mid-fight ends the attempt.

## Other solo modes

| Mode | How it plays |
| --- | --- |
| Expedition | Fly by hand without docking. Pick one of three supplies after each wave. Continue past wave 15 to face a boss every fourth wave |
| Autopilot | Choose a strategy and refit in port. Your assistant flies and fires. Your strategy sets starting Defense and wave 15 decides the run |
| Proving ground | Try different loadouts and practice maneuvers without advancing waves or losing Defense |

## Desktop co-op

Fly manually or run Autopilot with **2–4 players on a Windows or Linux LAN**. Defend your own lane, then take over for a teammate who needs help. All four bosses share health across lanes, right down to individual parts. Break a segment of Ouroboros and it disappears for everyone.

<table>
  <tr>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/dragon-en.jpg"><img src="docs/images/0.11.0/dragon-en.jpg" alt="Focus fire on a segment of Ouroboros" width="100%"></a><br>
      Focus fire on a segment of Ouroboros
    </td>
    <td width="50%" align="center">
      <a href="docs/images/0.11.0/link-en.jpg"><img src="docs/images/0.11.0/link-en.jpg" alt="Share a minor protocol before the final battle" width="100%"></a><br>
      Share a minor protocol before the final battle
    </td>
  </tr>
</table>

Before wave 15, each pilot can share one active minor protocol. The crew gets the highest piece count and stack count separately. Combine Volley at three pieces and 99 stacks with another pilot’s two pieces and 125 stacks, and everyone gets **three pieces and 125 stacks**.

The crew pools its remaining Defense for the finale. After three minutes, each point buys another second. If you fall, watch a teammate hold the line. If a teammate holds out for **30 seconds**, you’ll return with full armor, shields and fuel.

**Host a game**　Select a mode under **Fleet operations** and choose **Open to LAN**. Leave the port blank to assign it automatically. Friends can join from **LAN games** or enter `IP:port` directly. The captain picks the difficulty and launches once everyone is ready. Rooms have no password, so use a trusted network. See the [flight manual](docs/Play.md) for co-op rules and controls.

## Controls

| Action | Input |
| --- | --- |
| Turn and aim | Move the mouse |
| Thrust, release to coast | <kbd>W</kbd> |
| Fire continuously | Hold the left mouse button |
| Boost, or ignite during a sharp turn at speed to drift | <kbd>Shift</kbd> |
| Activate overdrive | <kbd>Space</kbd> |
| Reroll or freeze the shop | <kbd>R</kbd> or <kbd>F</kbd> |
| Discovery | Click to take a reward or select with <kbd>←</kbd> <kbd>→</kbd> and confirm with <kbd>Enter</kbd> |
| Enemies | Arrows or wheel to browse, <kbd>Space</kbd> to switch tactics or boss skills |
| Ship loadout | <kbd>Esc</kbd> for modules and protocols. Pauses solo combat. In Ace Trial, pause to inspect modifiers |
| Co-op stickers | Tap <kbd>T</kbd> to open the tray, or hold, point and release to send |
| Mute all audio or just the music | <kbd>M</kbd> or <kbd>B</kbd> |

Open **Settings** from the console or pause menu. The game starts in Simplified Chinese on Chinese systems and in English elsewhere. Switch language, go fullscreen, reduce motion or adjust the audio mix. Choose Ann or Ash here. Assistant voice and captions have separate controls. Desktop builds offer window sizes. The Web build fits the embedded player. You can rebind eight actions. Aim and pause stay fixed. Choose **Apply** to save or <kbd>Esc</kbd> to cancel.

<details>
<summary>Saving, resuming and backups</summary>

Solo voyages, Expedition and solo Autopilot resume at the start of the wave if you leave mid-battle. In Ace Trial, you can save after a win. Starting the next fight consumes the save. Losing or leaving combat ends the run. Close the game before backing up `voyage-*`, `survival-*`, `auto-*`, `rush-*` and `settings.cfg` in the appropriate folder below.

```text
Windows    %APPDATA%\Godot\app_userdata\星轨协议 · 试玩版
Linux      ~/.local/share/godot/app_userdata/星轨协议 · 试玩版
```

Web saves use browser storage and stay separate from desktop saves. On Linux, XDG_DATA_HOME overrides ~/.local/share.

</details>

## Run from source

Import [project.godot](project.godot) in the standard edition of **Godot 4.8**. Wait for the initial asset import, then press <kbd>F5</kbd>. The project uses the GL Compatibility renderer and starts in [Game.tscn](src/app/Game.tscn).

<details>
<summary>Tests and local builds</summary>

Run these commands in PowerShell 7 at the repository root. Put the Godot console executable on PATH, or pass its full path with `-Godot`. Packaging needs Python 3.9 or later and the matching Godot 4.8 export templates.

Desktop releases use Godot 4.8 stable with GDNC. Run `python tools/install_gdnc.py` on the Windows x64 build host before the first export and after compiler updates. The export script compiles the game and co-op code in a staging project and checks the native library and WebRTC dependencies. Extract the complete archive, including the PCK and shared libraries. Web uses the single-threaded 4.8 template.

The installer keeps the four original archives in `.local/gdnc-archives/` and checks each SHA-256 digest before every use. Upstream can replace files under the same names. If a digest changes, restore the pinned ZIPs from a backup or review the new add-on, host and both runtimes together before updating the pins. Running the release workflow on `main` lets later tag builds reuse its cache.

```powershell
# List groups and run the regular headless checks
./tools/Test-FlightLab.ps1 -List
./tools/Test-FlightLab.ps1

# Run selected groups or add the graphical checks
./tools/Test-FlightLab.ps1 -Group Core,AI
./tools/Test-FlightLab.ps1 -Group Coop
./tools/Test-FlightLab.ps1 -Graphics

# Run a separate balance study and save per-wave data
./tools/Test-FlightLab.ps1 -Group Balance -Runs 60 -Seed 20261222 -CurveCsv ./curve.csv

# Two game processes, one 15-wave voyage over WebRTC
python tools/test_coop.py --godot Godot_v4.8-stable_win64_console.exe --players 2

# Export, smoke-test and package the game in build/
./tools/Export-FlightLab.ps1

# Build just the Linux archive with an itch app launcher manifest
./tools/Export-FlightLab.ps1 -Platforms Linux -Itch -OutputDirectory ./build/itch
```

[Test-FlightLab.ps1](tools/Test-FlightLab.ps1) runs Core, Coop and AI by default. Balance is opt-in. Use `-Suite Pilot,Visual` to select individual checks. [Export-FlightLab.ps1](tools/Export-FlightLab.ps1) accepts `-OutputDirectory` for a custom destination. On Linux, run `python3 tools/export.py --godot godot --platforms linux web`. Omit the platform list to build all three targets.

</details>

### Publish on GitHub

Choose **Actions → Game Release → Run workflow** and select the branch. By default, the workflow reads the project version, runs the tests, builds all three ZIPs, checks the Web entry point and launches the desktop builds on Windows and Ubuntu. It then publishes all three ZIPs and `SHA256SUMS.txt` to GitHub Releases.

- To test a build, uncheck **发布到 GitHub Releases**. The packages are available under **Artifacts** on the workflow run.
- Pushing a matching version tag such as `v0.11.0` also publishes a release. Use a new build number such as `v0.11.0+1` to repackage the same version. The workflow leaves existing tags in place.

[Release workflow](.github/workflows/release.yml) · [Flight manual](docs/Play.md)

## Soundtrack

The 13-track score covers the title screen, archives, dock, three stretches of regular combat and seven boss fights. The game mixes four layers in response to combos and overdrive, then moves to a new arrangement at each boss phase. The source tracks were generated with Suno, edited locally, split into layers and mixed for the game. The project includes the finished audio. See the [flight manual](docs/Play.md) and [music controller](src/audio/FlightMusic.gd).

## Combat audio

Listen for Sunray sweeping across the stereo field on each of its four passes. Break one of Star Lyre’s pins early to silence its string and cancel the beam. A short metal knock confirms a hit. When aiming manually, look for amber marks around the reticle on a weak point hit. Nearby hits share one sound during sustained fire, and the music dips briefly for incoming attacks.

The [sound design tools](tools/ForgeCombat.py) edit and layer ElevenLabs recordings with synthesized sounds offline. The game includes the finished effects and plays them locally.

## License

Except where third-party notices specify otherwise, this project is licensed under the [GNU General Public License, version 3 only](LICENSE) (`GPL-3.0-only`).

- Flight Lab CN is a renamed subset of Source Han Sans CN Medium 2.005, distributed under the [SIL Open Font License](assets/fonts/OFL.txt).
- The Godot engine is distributed under the [MIT License](docs/licenses/GODOT_LICENSE.txt) with [third-party notices](docs/licenses/GODOT_COPYRIGHT.txt).
- Desktop builds include [Godot WebRTC Native](addons/webrtc_native/NOTICE.md) and the licenses for its dependencies.
