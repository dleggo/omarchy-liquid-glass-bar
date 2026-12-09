import QtQuick
import Quickshell
import qs.Commons

// iOS 26-style Liquid Glass press for bar buttons.
//
// Press a button and a capsule of glass swells out of it: the button's own
// icon is lifted onto the glass while text stays on the bar, and light blooms
// from where you pressed. Let go and the glass springs back with a jelly
// wobble (the two axes spring at slightly different rates) and melts away,
// handing the button back exactly where it was.
//
// One instance lives in each bar window, laid over the strip. It never takes
// input: the bar feeds it presses through press()/track()/release().
// Everything is skipped when animations are off (omarchy toggle animations).
Item {
  id: fx

  // The bar root: clickTargets, moduleTargetClickable, targetBelongsToWindow,
  // barDragSource, background.
  property var bar: null
  // The PanelWindow this overlay is drawn in.
  property var window: null

  // ---- Tuning -------------------------------------------------------------
  // How far the glass swells past the button on each side, as a fraction of
  // the button's shorter side, and never less than growthMin px.
  property real growth: 0.18
  property real growthMin: 4.5
  // Extra magnification of the lifted content at full swell.
  property real lensMag: 0.14
  // Extra bend toward the rim (0 = flat magnifier).
  property real refraction: 0.15
  // A tap shorter than this still gets a full pop before it springs back.
  property int minHoldMs: 110
  // Springs, as SwiftUI-style response (s) and damping fraction.
  property real pressResponse: 0.30
  property real pressDamping: 0.60
  property real releaseResponse: 0.46
  property real releaseDamping: 0.42
  // The second axis springs a little slower, so the bubble jiggles.
  property real wobbleSkew: 1.14
  // How far the glass leans toward the pointer while held (gel pull), px.
  property real pullMax: 3.5
  // Slow motion for tuning (0.1 = ten times slower).
  property real timeScale: 1

  // ---- State --------------------------------------------------------------
  readonly property bool motionOn: Style.duration(100) > 0
  readonly property bool darkTheme: {
    var c = bar && bar.background !== undefined ? bar.background : Qt.rgba(0, 0, 0, 1)
    return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b < 0.5
  }
  readonly property real dpr: window && window.devicePixelRatio ? window.devicePixelRatio : 1

  property Item target: null
  readonly property bool nativeLabel: !!target && (
    target.bar?.pluginId === "omarchy.clock"
    || (target.labelVisible === true && !!target.text && !target.iconLabel)
    || !!target.labelText)
  property bool held: false
  property real pressedAt: 0
  // Seconds of animation since the glass was let go.
  property real sinceRelease: 0

  // Swell per axis: 0 = button size, 1 = full swell. Velocities alongside.
  property real ex: 0
  property real vex: 0
  property real ey: 0
  property real vey: 0
  // Gel pull toward the pointer, px.
  property real pullX: 0
  property real pullY: 0
  property real vpx: 0
  property real vpy: 0
  property real light: 0
  property real glass: 0
  property real pointerX: 0
  property real pointerY: 0

  // Target rect in this item's coordinates.
  property real tx: 0
  property real ty: 0
  property real tw: 0
  property real th: 0
  // Room around the target the shader draws into.
  readonly property real margin: 24
  readonly property real pad: 4

  // ---- Input from the bar --------------------------------------------------
  function press(scenePos) {
    if (!motionOn || !bar) return
    var p = fx.mapFromItem(null, scenePos.x, scenePos.y)
    var t = targetAt(p.x, p.y)
    if (!t) return
    if (target && target !== t) finish()
    if (target !== t) {
      target = t
      ex = ey = -0.3
      vex = vey = 0
      pullX = pullY = vpx = vpy = 0
      light = 0
      glass = 0
    }
    holdTimer.stop()
    held = true
    pressedAt = Date.now()
    pointerX = p.x
    pointerY = p.y
    measure()
    frames.running = true
  }

  function track(scenePos) {
    if (!target || !held) return
    // A press that turns into a widget drag lets the glass go.
    if (bar && bar.barDragSource) {
      letGo()
      return
    }
    var p = fx.mapFromItem(null, scenePos.x, scenePos.y)
    pointerX = p.x
    pointerY = p.y
  }

  function release() {
    if (!target || !held) return
    var elapsed = Date.now() - pressedAt
    if (elapsed < minHoldMs) {
      holdTimer.interval = minHoldMs - elapsed
      holdTimer.restart()
      return
    }
    letGo()
  }

  function letGo() {
    holdTimer.stop()
    held = false
    sinceRelease = 0
  }

  // Hand the button back and stop drawing.
  function finish() {
    holdTimer.stop()
    frames.running = false
    target = null
    held = false
    glass = 0
    light = 0
  }

  Timer {
    id: holdTimer
    repeat: false
    onTriggered: fx.letGo()
  }

  // ---- Helpers --------------------------------------------------------------
  function targetAt(x, y) {
    var targets = bar.clickTargets || []
    var best = null
    var bestArea = Infinity
    for (var i = targets.length - 1; i >= 0; i--) {
      var t = targets[i]
      if (!t || !bar.moduleTargetClickable(t)) continue
      if (!sameWindow(t)) continue
      var local = t.mapFromItem(fx, x, y)
      if (local.x < 0 || local.y < 0 || local.x > t.width || local.y > t.height) continue
      // The smallest target under the pointer is the most specific one.
      var area = t.width * t.height
      if (area < bestArea) {
        best = t
        bestArea = area
      }
    }
    return best
  }

  // Targets register with the bar from every monitor; only this window's
  // count. Compared through QsWindow, as the bar itself does: the attached
  // window is a wrapper, not the PanelWindow object.
  function sameWindow(t) {
    var mine = fx.QsWindow ? fx.QsWindow.window : null
    var theirs = t.QsWindow ? t.QsWindow.window : null
    return !mine || !theirs || mine === theirs
  }

  function measure() {
    if (!target) return
    var p = target.mapToItem(fx, 0, 0)
    tx = p.x
    ty = p.y
    tw = target.width
    th = target.height
  }

  // One step of a damped spring, SwiftUI's response/dampingFraction model.
  function spring(x, v, goal, response, damping, dt) {
    var k = Math.pow(2 * Math.PI / response, 2)
    var c = 4 * Math.PI * damping / response
    v += (-k * (x - goal) - c * v) * dt
    x += v * dt
    return [x, v]
  }

  function approach(x, goal, tau, dt) {
    return x + (goal - x) * (1 - Math.exp(-dt / tau))
  }

  function step(frameTime) {
    if (!target || !target.visible) {
      finish()
      return
    }
    measure()

    var dt = Math.min(Math.max(frameTime, 0), 1 / 30) * timeScale
    var sub = 4
    var h = dt / sub
    var goal = held ? 1 : 0
    var rx = held ? pressResponse : releaseResponse
    var dz = held ? pressDamping : releaseDamping

    var cx = tx + tw / 2
    var cy = ty + th / 2
    var gpx = held ? Math.max(-pullMax, Math.min(pullMax, (pointerX - cx) * 0.22)) : 0
    var gpy = held ? Math.max(-pullMax, Math.min(pullMax, (pointerY - cy) * 0.22)) : 0

    for (var i = 0; i < sub; i++) {
      var sx = spring(ex, vex, goal, rx, dz, h)
      ex = sx[0]; vex = sx[1]
      var sy = spring(ey, vey, goal, rx * wobbleSkew, dz, h)
      ey = sy[0]; vey = sy[1]
      var px = spring(pullX, vpx, gpx, 0.24, 0.7, h)
      pullX = px[0]; vpx = px[1]
      var py = spring(pullY, vpy, gpy, 0.24, 0.7, h)
      pullY = py[0]; vpy = py[1]
    }

    if (!held) sinceRelease += dt
    light = approach(light, held ? 1 : 0, held ? 0.07 : 0.2, dt)
    // The glass lingers a beat after release, then melts away as it settles.
    glass = approach(glass, held || sinceRelease < 0.06 ? 1 : 0, held ? 0.045 : 0.075, dt)

    var settled = !held && glass < 0.02 && Math.abs(ex) < 0.01 && Math.abs(ey) < 0.01
      && Math.abs(vex) < 0.05 && Math.abs(vey) < 0.05
      && Math.abs(pullX) < 0.05 && Math.abs(pullY) < 0.05
    if (settled) {
      finish()
      return
    }
    paint()
  }

  function paint() {
    var g = Math.max(growthMin, growth * Math.min(tw, th))
    // Inset at rest so the glass grows out of the button, not its slot edge.
    var hx = tw / 2 - 1 + g * ex + Math.abs(pullX) * 0.6 - Math.abs(pullY) * 0.2
    var hy = th / 2 - 1 + g * ey + Math.abs(pullY) * 0.6 - Math.abs(pullX) * 0.2
    hx = Math.max(hx, 2)
    hy = Math.max(hy, 2)
    // Across a thin bar the swell would outgrow the bar's surface, and the
    // clamp below would then push it against one edge and cut it off at the
    // other. Capped to the surface, it stays centered on the button and
    // swells along the bar instead.
    hx = Math.min(hx, fx.width / 2 - 1)
    hy = Math.min(hy, fx.height / 2 - 1)

    var cx = tx + tw / 2 + pullX
    var cy = ty + th / 2 + pullY
    // Against a screen edge the glass bulges inward instead of being cut off.
    cx = Math.max(hx + 1, Math.min(fx.width - hx - 1, cx))
    cy = Math.max(hy + 1, Math.min(fx.height - hy - 1, cy))

    var ox = tx - margin
    var oy = ty - margin
    shader.x = ox
    shader.y = oy
    shader.width = tw + 2 * margin
    shader.height = th + 2 * margin

    var pressScale = target && typeof target.pressScale === "number" && target.pressScale > 0 ? target.pressScale : 1
    var e = (ex + ey) / 2

    shader.itemSize = Qt.size(shader.width, shader.height)
    shader.center = Qt.point(cx - ox, cy - oy)
    shader.halfSize = Qt.size(hx, hy)
    shader.radius = Math.min(hx, hy)
    shader.contentCenter = Qt.point(tx + tw / 2 + pullX * 0.5 - ox, ty + th / 2 + pullY * 0.5 - oy)
    shader.contentRect = Qt.rect(tx - pad - ox, ty - pad - oy, tw + 2 * pad, th + 2 * pad)
    // Counter the normal press shrink for lifted icons. Wider targets get less zoom.
    var magScale = Math.max(0.25, Math.min(1, 36 / Math.max(tw, th, 1)))
    shader.mag = nativeLabel ? 0 : (1 + lensMag * magScale * e) / pressScale
    shader.refraction = refraction * glass
    shader.touch = Qt.point(pointerX - ox, pointerY - oy)
    shader.light = light
    shader.glass = glass
  }

  // ---- Drawing ---------------------------------------------------------------
  FrameAnimation {
    id: frames
    running: false
    onTriggered: fx.step(frameTime)
  }

  ShaderEffectSource {
    id: lifted
    visible: false
    sourceItem: fx.nativeLabel ? null : fx.target
    hideSource: sourceItem !== null
    live: true
    smooth: true
    sourceRect: Qt.rect(-fx.pad, -fx.pad, fx.tw + 2 * fx.pad, fx.th + 2 * fx.pad)
    textureSize: Qt.size(Math.ceil((fx.tw + 2 * fx.pad) * fx.dpr * 1.3),
                         Math.ceil((fx.th + 2 * fx.pad) * fx.dpr * 1.3))
  }

  ShaderEffect {
    id: shader
    visible: fx.target !== null
    fragmentShader: Qt.resolvedUrl("press.frag.qsb")

    property size itemSize: Qt.size(1, 1)
    property point center: Qt.point(0, 0)
    property size halfSize: Qt.size(1, 1)
    property real radius: 1
    property point contentCenter: Qt.point(0, 0)
    property rect contentRect: Qt.rect(0, 0, 1, 1)
    property real mag: 1
    property real refraction: 0
    property point touch: Qt.point(0, 0)
    property real light: 0
    property real glass: 0
    property real dark: fx.darkTheme ? 1 : 0
    property vector4d tint: fx.darkTheme ? Qt.vector4d(1, 1, 1, 0.14) : Qt.vector4d(1, 1, 1, 0.24)
    property var content: lifted
  }
}
