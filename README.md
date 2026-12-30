# Clip50

Clip50 remembers the last 50 things you copied: texts, images and small files. Press **Ctrl + Alt + V**, pick one, and it is pasted where you were typing.

![The Clip50 list with an image preview, its settings, and a second theme](docs/clip50.png)

**[Try it in your browser](https://qendrim-sadiku.github.io/clip50/)** before you download it.

## Download

| System | File | Notes |
| --- | --- | --- |
| Windows 11 | [clip50.exe](https://github.com/qendrim-sadiku/clip50/raw/main/clip50.exe) | One program, nothing to install |
| Ubuntu 24.04 and similar | [clip50_0.5.0_amd64.deb](https://github.com/qendrim-sadiku/clip50/raw/main/dist/clip50_0.5.0_amd64.deb) | Or the [.tar.gz archive](https://github.com/qendrim-sadiku/clip50/raw/main/dist/clip50-0.5.0-linux-amd64.tar.gz) |
| Mac | Not ready | The code is in [mac](mac), but it has not run on a Mac yet |

The programs are not signed, so Windows may warn you the first time. Choose **More info**, then **Run anyway**.

## What it does

- Keeps texts, images up to 20 MB, and files up to 10 MB per copy. Files still paste after the original is deleted.
- Shows a preview when you point at a row.
- Finds a copy as you type.
- Lets you change the shortcut, theme, accent color, size and row height, and how many copies to keep (50, 100 or 200).
- Can start together with your computer.
- Skips copies that a password manager marked as private.
- Never goes online. Everything stays in a folder on your computer:
  - Windows: `%USERPROFILE%\.clip50`
  - Linux: `~/.local/share/clip50`

The history is not encrypted, so anyone who can open your files can read it.

### Keys

| Key | Does |
| --- | --- |
| Up, Down, Page Up, Page Down | Move through the list |
| Enter, or a click | Paste the row |
| Delete | Remove the row |
| Esc | Clear the search, or close |

### On Wayland

- The shortcut is added to GNOME's own keyboard shortcuts. On other desktops, add a shortcut that runs `clip50`.
- The list opens in the middle of the screen.
- Some apps need Ctrl + V after you pick.

## Build it

Clip50 is written in [Blood](https://github.com/anomalyco/blood) 0.0.28, a very young language that still changes a lot. You also need Clang.

- **Windows:** install the Visual Studio C++ Build Tools and put Blood and LLVM in `%USERPROFILE%\blood-tools`, as [build.ps1](build.ps1) expects. Then run `.\build.ps1`, or `.\build.ps1 -Test` for the tests.
- **Linux:** install the development files named at the top of [linux/package.sh](linux/package.sh). Then run `linux/package.sh OUTPUT_FOLDER` to test, build and package it.

| Folder | Holds |
| --- | --- |
| (top) | The shared part: history, search, drawing, settings and previews |
| `windows`, `linux`, `mac` | What each system does its own way: windows, keys, clipboard |
| `docs` | The web page |

## License

[MIT](LICENSE). Use it, change it and share it.
