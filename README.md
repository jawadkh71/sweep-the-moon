# Sweep the Moon: The Meridian Expedition

A portrait Godot exploration game. Recover an observatory, repair equipment, and bring six worlds back into contact. Restore the Solar Gantry by routing its circuit, recover parts from a wreck and a crystal hollow, then tow them back to camp to prepare the Silent Array.

## Play locally

1. Install [Godot 4.3 Standard](https://godotengine.org/download/archive/4.3-stable/).
2. In the project manager, import `project.godot`. Wait for import to finish.
3. Press **F5**. Click or tap to walk, drag to steer, or select a landmark in **Atlas** and set course. On desktop, WASD/arrow keys move, Space scans, Shift glides, and E uses the nearby instrument.

The source runs without an account, ads, purchase credentials, a network connection, or add-ons. Optional platform integration code is dormant in this checkout and is not required to play. No store binaries, mobile export/signing setup, or service configuration are included. This source edition has a separate desktop save folder so opening it does not overwrite a save from the original edition.

## What to explore

- The six-world campaign and field instruments live in `autoloads/Expedition.gd` and `scenes/Field/`.
- Economy, offline earnings and save/recovery logic live in `autoloads/GameManager.gd` and `autoloads/SaveManager.gd`; edit `data/` to experiment with balance.
- Collectors earn offline for up to eight hours. Boosted income applies only for the portion of the absence when the boost is still active.

## Local tests

The Windows PowerShell runner imports the project, creates a disposable profile, and runs the headless expedition scenario in Godot 4.3. It does not touch your regular save.

```powershell
.\tools\run-qa.ps1 -Godot "C:\path\to\Godot_v4.3-stable_win64_console.exe"
```

The scenario deliberately resets its save. It exits early unless it detects the dedicated test profile.


Contributions are welcome. For a bug report, include the Godot version, platform, steps to reproduce, and expected behavior. Do not include private saves, store credentials, or signing files.

See [LICENSE](LICENSE) for original code and [ASSETS.md](ASSETS.md) for asset provenance and scope.