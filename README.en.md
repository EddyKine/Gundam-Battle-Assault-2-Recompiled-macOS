# Gundam Battle Assault 2 Recompiled for macOS

[Español](README.md)

Unofficial Apple Silicon build recipe based on [omegakatana92's Gundam Battle Assault 2 Recomp](https://github.com/omegakatana92/GundamBattleAssault2Recomp) and [PSXRecomp](https://github.com/RetroPortingToolKit/psxrecomp), created by mstan.

## Build and play

1. Install Apple's command-line tools with `xcode-select --install` if needed.
2. With [Homebrew](https://brew.sh/) installed, run `brew install cmake ninja python pkgconf sdl3`. An internet connection is required to fetch the pinned source and build dependencies.
3. Use your own **US disc (SLUS-01418)** in **CUE + one BIN** format, with both the MODE2/2352 data track and the audio track. A plain ISO or a different region is not supported by this recipe.
4. In the repository folder, run:

   ```bash
   bash ./Compilar.command "/path/to/Gundam Battle Assault 2.cue"
   ```

Open **Gundam Battle Assault 2.app** from the folder printed at the end. Keep the app and **Runtime** folder together. The original disc image is neither moved nor copied. If its path changes, the launcher asks for the CUE again. OpenGL and 3× internal resolution are the defaults. The Xbox controller Menu button and the Enter key worked as Start on the tested original build.

Builds are kept under `.work/` by default. Set `GUNDAM_OUTPUT_DIR` to choose another location. The app is signed locally and is not notarized. See `compilacion.*` for build logs and `Runtime/ultimo-arranque.log` for the game log.

The original project is pinned to `078f730a76ed3d8f7225ae4e5c75efb3592d3d80` and PSXRecomp to `001ea94717874704a925b85be9739265e0d60477`. The first data track is checked against SHA-1 `e586735b7da7d9097968aa29d514afd33092d5cd`. The build uses OpenBIOS from the engine, retaining its license. No retail BIOS is needed or distributed.

**Validation:** the original ARM64 build was tested on a Mac mini M4 with OpenGL at 3× and an Xbox controller. A clean macOS run of this repackaged build recipe remains to be tested. This repository does not ship a disc image, game assets or recompiled binaries. Game and trademarks belong to their respective owners.
