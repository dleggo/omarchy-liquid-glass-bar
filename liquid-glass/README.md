# Liquid Glass press

iOS 26-style press for bar buttons: a glass capsule swells out of the button,
lifts and magnifies its content, lights up from the pressed point, then springs
back with a jelly wobble and melts away. A button drawn only with text (the
clock, workspace numbers, font icons) is redrawn over the glass at the lens's
size, so it stays sharp; anything else is magnified from a snapshot.

Pop-outs (the panels bar buttons open) spring out of their button the same
way: they swell from about half size, overshoot a touch and settle, with a
glass sheen on the card and light blooming from the button. They shrink back
toward it on close.

- `LiquidGlassPress.qml` - the button press; tuning knobs are at the top.
- `LiquidPopouts.qml` - finds each panel's card as it opens (the panels
  themselves are stock) and attaches `PopoutSpring.qml`, whose knobs are at
  the top.
- `press.frag`, `sheen.frag` - the shaders. Run `./build-shader.sh` after
  editing either (needs `qt6-shadertools`).
- `bar.patch` - the only changes made to the cloned `../Bar.qml`.
- `base/Bar.qml` - the stock `Bar.qml` the patch was made against, from the
  Omarchy version in `base-version`.

**Apply changes with `omarchy restart shell`.** Saving reloads the plugin, but
the cloned bar keeps running the old code until the shell restarts.

## Rebasing onto a newer stock bar

Every file but `Bar.qml`, `manifest.json`, `README.md` and `liquid-glass/` is a
plain copy of the stock bar. From the plugin folder:

    S=${OMARCHY_PATH:-/usr/share/omarchy}/shell/plugins/bar
    diff -q liquid-glass/base/Bar.qml $S/Bar.qml     # no output: nothing to do

    # 3-way merge the Liquid Glass edits onto the new stock Bar.qml
    git merge-file -L liquid -L base -L stock Bar.qml liquid-glass/base/Bar.qml $S/Bar.qml

    # copy every other stock file over (and delete any gone upstream)
    rsync -a --exclude Bar.qml --exclude manifest.json --exclude README.md $S/ ./

    cp $S/Bar.qml liquid-glass/base/Bar.qml
    pacman -Q omarchy | awk '{print $2}' > liquid-glass/base-version
    diff -u --label a/Bar.qml --label b/Bar.qml liquid-glass/base/Bar.qml Bar.qml > liquid-glass/bar.patch
    omarchy plugin validate . && omarchy restart shell

Check the merged `Bar.qml` by hand: the press layer belongs at the end of the
`barStrip` Item, with `LiquidGlassPress` right after it, outside the strip.

Back to the stock bar: `omarchy plugin enable omarchy.bar`.
