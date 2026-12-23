# Larcenauts (PCVR) Revival Mod
The servers may be offline, but the fight isn't over.

The Larcenauts Revival Mod is an unofficial community project dedicated to bringing Larcenauts back to life following the shutdown of its official servers. Experience the fast-paced, team-based VR combat once again through offline matches against AI-controlled opponents.

Return to the original social lobby, select your favorite Specialist, and jump into action without relying on online servers.

# Features
- Offline Gameplay – Play independently of the official servers.
- AI-Controlled Players – Battle alongside and against computer-controlled Specialists.
- Original Social Lobby – Access offline gameplay directly through the existing game terminal.
- Multiple Game Modes – Enjoy Team Deathmatch, Refuel, Uplink, and experimental Heist support.
- Randomized Map Rotation – Experience a variety of maps and game modes.
- Continuous Gameplay – Automatically transition into the next match after completing a round.
- One-Click Installation – Automatically detects your Steam installation and installs the required mod dependencies.

# Project Goal
The goal of the Larcenauts Revival Mod is to preserve the game and keep it playable for years to come, regardless of the availability of its original online services.

# Requirements
- A legitimate Steam copy of Larcenauts
- Windows 10/11 (64-bit)
- A compatible PCVR headset

# Disclaimer
This is an unofficial, fan-made preservation project and is not affiliated with or endorsed by Impulse Gear. The mod is currently under active development. Some gameplay mechanics, AI behaviors, and objectives may differ from the original online experience.

Online multiplayer is currently unsupported.

This mod was created using AI.


# Larcenauts Revival Mod v0.23 installer source

## Build on Windows

1. Extract the entire ZIP to a writable directory.
2. Install [NSIS](https://nsis.sourceforge.io/Download) with the amd64-unicode target, System and nsExec plug-ins. The original build used Debian NSIS 3.11-1.
3. Double-click **Build.cmd**. Alternatively, run `makensis revival.nsi` from this directory.

The output is **Larcenauts-Revival-Mod-v0.23-Setup.exe** beside the build script. Building does not run the installer. No Visual Studio project is required. The only change to the original installer source is a relative output path in revival.nsi.

## Project files

- **revival.nsi** defines the Windows installer, extracts the files to a temporary directory and launches Windows PowerShell.
- **run.ps1** starts the installation and reports the outcome to NSIS.
- **setup.ps1** finds Steam libraries, checks prerequisites, backs up existing files, updates Engine.ini and installs the mod. The rollback covers game and configuration files. It does not uninstall a Microsoft runtime.
- **payload/ue4ss/Mods/CanalProbe/scripts/main.lua** contains the Revival Mod. Keep the CanalProbe directory name for compatibility with existing installations.
- **payload/Collect-Revival.cmd** collects diagnostics.
- **payload/ue4ss/Mods/mods.txt** enables the mod on clean installs. Existing installations keep their other mod entries.

The entire payload directory is embedded recursively. Keep unrelated files outside it.

## Test the installer logic

From a disposable copy of this folder, run `pwsh -NoProfile -File ./test.ps1` with PowerShell 7 and Larcenauts closed. The test uses temporary game directories, stubs the Visual C++ runtime check and writes engine.new and mods.new in the current directory. It tests library detection, conflict handling, clean installs, repeated installs, UTF-16 configuration, backups and rollback. It does not exercise the Windows UI, runtime download or gameplay.

## Dependencies

The ZIP includes the compiled loader and support files from [UE4SS v4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0), with a customized mods.txt. See payload/ue4ss/LICENSE for its MIT license. [Upstream loader source](https://github.com/UE4SS-RE/RE-UE4SS/tree/v4.0.0) is maintained separately.

Setup uses Windows PowerShell and requires write access to the game folder. If required runtime DLLs are missing, setup downloads the Microsoft Visual C++ x64 redistributable from Microsoft and checks the publisher signature. That step requires internet access and may request elevation.

Original distributed installer SHA-256

`ecd1771e4f289327c91595427e8b23a9fecfb6638b69a7403ac13a670be91454`

Different compiler builds and file timestamps can change the resulting EXE hash.
