# Releasing (and how auto updates find it)

The game updates itself from this repo's GitHub releases (`autoload/updater.gd`).
At boot, an exported Windows build asks GitHub for the releases (pre-releases
too). If one has a higher tag than the build's own version, the title screen
offers **Update now / Later**. Saying yes downloads that release's
`...-Windows.zip`, checks its SHA-256 against GitHub's, unpacks it next to the
game, then restarts into the new version.

For that to work, every release needs:

1. **The version bumped first.** Set `application/config/version` in
   `project.godot` (e.g. `0.1.0-alpha.9`) *before* exporting. The tag must
   match it with a `v` prefix (`v0.1.0-alpha.9`). If you forget, the new build
   still thinks it's the old version and offers to "update" to itself.
2. **A zip asset whose name ends in `-Windows.zip`**, holding the game's files
   at its top level (G-Kart.exe, the DLLs, steam_appid.txt, Controls.txt, the
   launcher .bat). Files that are in the zip replace the old ones; files that
   aren't are left alone.
3. **Not a draft.** Drafts are ignored; pre-releases are offered.

Versions compare as numbers first, then `alpha` < `beta` < `rc` < no suffix.

## Testing an update without publishing

```
G-Kart.exe -- --fakeversion=0.1.0-alpha.6 --updatenow --updatezip=C:/path/G-Kart-v...-Windows.zip
```

`--fakeversion` makes the build think it's older, `--updatenow` skips the
question, and `--updatezip` installs a local zip instead of downloading (it is
still checked against the newest release's size and SHA-256, so it must be
that release's zip). `--noupdate` turns the check off. In the editor or a
debug run the game only checks (with `--updatecheck`) and never installs.
