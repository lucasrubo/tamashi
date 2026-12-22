# Tamashi

A Windows 11 app that swaps the taskbar for an island at the top of the screen. It opens with the mouse or the Windows key and brings together apps, search, controls, media, notifications, the tray, notes and Claude Code.

Built with Qt 6 (QML) and C++20. The app speaks Portuguese (pt-BR) and English.

## Install

Download `Tamashi-Setup.exe` from the [latest release](../../releases/latest) and run it. There is no account and nothing to buy. Tamashi checks this repository's releases, verifies each installer against its SHA-256 and updates itself.

If anything goes wrong, `Ctrl+Alt+Shift+T` closes Tamashi and brings the Windows taskbar back.

## Privacy

Tamashi sends no data to its authors. The log and crash reports stay in `%LOCALAPPDATA%\Tamashi`; attach them to an issue only if you want to. The app contacts GitHub for updates and, if you use Claude Code, Anthropic to read your usage.

## Build

You need:

- Windows 11, x64
- Visual Studio 2022 with the C++ workload
- CMake 3.21 or newer, and Ninja
- Qt 6.8.3 for MSVC 2022 x64, with Qt Shader Tools. The default path is `E:\Qt\6.8.3\msvc2022_64`; set `QTDIR` to use another one
- [Inno Setup 6](https://jrsoftware.org/isinfo.php), only for the installer

```bat
scripts\build.cmd        :: build\tamashi.exe
scripts\installer.cmd    :: dist\Tamashi-Setup.exe
```

The build also produces the tests: `claude_tests.exe`, `docks_tests.exe` and `presets_tests.exe`, in `build\`.

| Path | What it is |
|---|---|
| `src/` | C++: windows, shell hooks, services, updater |
| `qml/` | The interface |
| `shaders/` | Frame, island and Tama effects |
| `i18n/` | Translations ([how to add text](i18n/README.md)) |
| `site/` | The website, in Next.js ([README](site/README.md)) |
| `installer/`, `scripts/` | Installer, build and release scripts |

`supabase/` and `scripts/release-bridge.ps1` are temporary. Versions up to 0.7.8 looked for updates there, and they stay until those users have moved to GitHub updates.

## Contributing

Bugs, ideas and pull requests are welcome in the [issues](../../issues). You can also [donate](https://tamashi.rubo.tec.br/apoiar).

## Releasing

Bump the version in `CMakeLists.txt`, commit and push, then run `scripts\release.ps1 -Notes "..."`, one change per line. It creates the tag and the GitHub Release with the installer and its checksum.

## License

[GPL-3.0](LICENSE)
