# Hopper Recovery

SD card health checks and footage recovery for college media staff. Part of the
Hopper collection: it looks exactly like [Hopper](https://github.com/Jaydan-JayTech/Hopper)
and uses the same style kit.

**Staff only.** It's meant for media and IT staff on staff computers, for college cards.

## What it does

1. **Put the card in.** Cards up to 512 GB. Bigger cards and external drives are refused.
2. **Pick where the copies go:** the footage drive or a big SSD. Never the card itself.
3. **One copy of the whole card is made.** The card is read once and never written to.
   Parts that won't read are noted and skipped, so a dying card gives up what it can.
4. **Health check:** read speed, bad areas, signs of a fake card, file system problems.
5. **Find lost footage:**
   - deleted files the card still lists come back with their real names (exFAT, FAT32, FAT16)
   - every free part of the card is searched for MP4 / MOV / CR3 / HEIC, JPEG and WAV files
6. **Save:** each file is saved, read back and compared byte for byte, then opened
   with FFmpeg if it's installed (Hopper Recovery uses Hopper's copy of FFmpeg).
7. Saved into `Recovered/2026-12-12 GREEN-FOX-18 - Recovered/` with Video, Photos and
   Audio folders, so Hopper's **Find my footage** can find it by its code.

## Safety rules

- The card is never written to. On macOS its volumes are unmounted first; on Windows
  the reader opens the disk with read access only.
- Lock switch: slide it down to LOCK before putting the card in, if it has one.
- Reading a raw card needs an admin: a password on macOS, a "Yes" on Windows. Only that
  small reader gets admin rights. Hopper Recovery itself runs as a normal app.
- Saving onto the card being recovered is blocked.
- Nothing is uploaded. No names, no logins.

## Two designs

Same as main Hopper: **Classic** (cream paper, chunky outlines) and **Pro** (dark, calm, like an
editing app), switched in Settings › Look & sound › Design. Pro is always dark, its start screen is a
dashboard, and every step after that has the steps down a sidebar on the left.

`test/screens_fit_test.dart` draws every screen in both designs at 1360×860 and 1280×720 and fails if
anything overflows.

## Updates

Same as Hopper: it checks this repo's GitHub Releases every few hours and installs new
versions by itself overnight (1–5 am) while no card is in. You can switch it to "Ask staff
first" or "Off" in Settings › Updates, and there's "Undo a bad update" and "Go back to an
older version" too. The repo must be **public** for updates to work.

## Building

GitHub Actions builds the Mac DMG and the Windows installer (see `.github/workflows/build.yml`).
To build on your own computer:

```
bash tool/setup_platforms.sh
flutter build macos --release      # or: flutter build windows --release
```

App icon and installer art: `python3 tool/make_art.py` (needs Pillow).
