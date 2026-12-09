# Liquid Glass bar for Omarchy

![Pressing a workspace button: a glass capsule swells out of it and springs back](docs/press.gif)

A clone of Omarchy's stock bar (`omarchy.bar`, from Omarchy 4.6.0) with iOS 26
Liquid Glass motion, kept as close to stock as it can be. It adds:

- a press: hold a bar button and a capsule of glass swells out of it, lifts and
  magnifies the button's content like a lens, and lights up from where you
  pressed. Let go and it springs back with a jelly wobble and melts away. Across
  a bar thinner than the swell, it stays centered and swells along the bar.
  Text and font icons are redrawn at the lens's size rather than stretched, so
  the clock and workspace numbers stay sharp while they grow.
- springy pop-outs: the panels bar buttons open (audio, network, weather, power,
  ...) swell out of their button from about half size, overshoot a touch and
  settle, with a glass sheen on the card. They shrink back toward it on close.

Everything is skipped when animations are off (`omarchy toggle animations`).
The widgets and panels are untouched. The press only watches clicks, so they
still reach the widgets, and dragging widgets or the bar works as before.

The only stock file changed is `Bar.qml`, by the 4 small hunks in
`liquid-glass/bar.patch`. The effect itself lives in `liquid-glass/`, and
`liquid-glass/base/` holds the stock `Bar.qml` the patch was made against.

## Requirements

- Omarchy 4.6 or later (the Quickshell-based shell with plugins)
- optional: [hyprglass](https://github.com/hyprnux/hyprglass), to make the bar
  and its panels real Liquid Glass. The press and pop-outs work without it.

## Install

    omarchy plugin add https://github.com/dleggo/omarchy-liquid-glass-bar --enable
    omarchy restart shell

The plugin's id is `liquid.bar` and it declares itself a clone of
`omarchy.bar`, so enabling it replaces the stock bar. Your layout, position and
background still come from `~/.config/omarchy/shell.json` and the usual
`omarchy bar ...` commands. Switching bars by hot reload can leave the bar
blank, hence the restart.

The glass looks best on a see-through bar:

    omarchy bar background glassy

### hyprglass (optional)

Install it with hyprpm, which builds it against your Hyprland version:

    hyprpm add https://github.com/hyprnux/hyprglass
    hyprpm enable hyprglass

Have Hyprland load hyprpm plugins at login, in `~/.config/hypr/autostart.lua`:

```lua
o.exec_on_start("hyprpm reload -n")
```

Then give the bar and its panels glass. Put this in a file Hyprland loads, such
as `~/.config/hypr/hyprland.lua` (or a `hyprglass.lua` you `require` from it):

```lua
if hl.plugin.hyprglass then
  local hg = hl.plugin.hyprglass

  hg.config({ layers = { enabled = true } })

  -- The bar: hyprglass's Apple-like "pomme" preset, untinted (no colour wash,
  -- no dimming), so it only blurs and refracts what's behind it.
  hg.preset("bar", {
    inherits = "pomme",
    tint_color = 0x00000000,
    brightness = 1.0,
    contrast = 1.0,
  })

  -- Panels: the same glass with a crisp lens rim sized for a small card.
  hg.preset("panel", {
    inherits = "bar",
    edge_height = 20,
    edge_thickness_px = 14,
    fresnel_reflection = 0.3,
  })

  -- The bar's layer is masked to the pixels it draws (a glassy bar is ~35% alpha).
  hg.layer("omarchy-bar", { preset = "bar", mask_mode = "alpha", mask_threshold = 0.1 })

  -- Each panel is a card in a full-screen layer; contour gives it its own edge.
  hg.layer("omarchy-keyboard-panel", { preset = "panel", mask_mode = "contour", mask_threshold = 0.1 })

  -- Tray menus, the media card and tooltips are popups of the bar layer, which
  -- hyprglass doesn't glass; Hyprland's own blur covers them.
  hl.layer_rule({ match = { namespace = "^omarchy-bar$" }, blur_popups = true })
end
```

For the panels to show the glass, make their cards see-through in
`~/.config/omarchy/shell.toml`:

```toml
[popups]
background-alpha = 0.35
```

After a Hyprland upgrade, run `hyprpm update` to rebuild hyprglass. Until you
do, it pauses itself and the bar falls back to Omarchy's own glassy blur.

## Staying current

This plugin is rebased onto Omarchy's stock bar after Omarchy updates, so it
picks up upstream bar changes. Pull the latest with:

    omarchy plugin update liquid.bar
    omarchy restart shell

To rebase it yourself, see [liquid-glass/README.md](liquid-glass/README.md).

## Tuning

After editing any QML here, run `omarchy restart shell`: the shell keeps the
bar's old code until it restarts.

- the press: the knobs at the top of `liquid-glass/LiquidGlassPress.qml` (how far
  the glass swells, lens magnification, refraction, spring response and damping,
  wobble, `timeScale` for slow motion while tuning, and `sharpText` to stretch a
  snapshot of text buttons instead of redrawing them)
- the pop-outs: the knobs at the top of `liquid-glass/PopoutSpring.qml`
- the shaders: `liquid-glass/press.frag` and `sheen.frag`, then run
  `liquid-glass/build-shader.sh` (needs `qt6-shadertools`)

## Undo

    omarchy plugin enable omarchy.bar   # the stock bar comes back
    omarchy plugin remove liquid.bar    # delete the clone
    omarchy restart shell

## License

MIT. Most of the code is Omarchy's stock bar, © David Heinemeier Hansson, under
Omarchy's MIT license. See [LICENSE](LICENSE).
