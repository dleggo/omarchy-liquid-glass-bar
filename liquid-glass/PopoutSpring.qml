import QtQuick
import qs.Commons
import qs.Commons as Commons

// Liquid Glass pop-out for one Omarchy KeyboardPanel (the flyouts the bar's
// buttons open). Created by LiquidPopouts.qml as a child of the panel's card,
// so it lives and dies with it.
//
// It swaps the card's stock grow-in (0.97 -> 1) for springs: the card swells
// out of the button it hangs from, overshoots a touch and settles, the two
// axes springing at slightly different rates so it oozes out like liquid. On
// close it shrinks back toward the button. A glass sheen rides on top: a
// specular rim, plus light that blooms from the button as the card opens.
Item {
  id: ctl

  property var panel: null
  property Item card: null

  // ---- Tuning -------------------------------------------------------------
  // How big the card starts, as a fraction of its size.
  property real openFrom: 0.45
  // Opening spring (SwiftUI-style response in s, damping fraction).
  property real openResponse: 0.42
  property real openDamping: 0.62
  // The axis along the bar springs this much slower, so the card oozes out.
  property real alongSkew: 1.18
  // Switching between panels in the same bar section morphs the card over;
  // it only gives a small bounce from here.
  property real switchFrom: 0.96
  // Closing shrinks toward the button, quickly, without a bounce.
  property real closeTo: 0.6
  property real closeResponse: 0.24
  // Resting strength of the specular rim (0 = only while opening).
  property real rimStrength: 1.0
  // Slow motion for tuning (0.1 = ten times slower).
  property real timeScale: 1

  // ---- State --------------------------------------------------------------
  readonly property bool alongX: !!panel && (panel.barPos === "top" || panel.barPos === "bottom")
  readonly property bool darkTheme: {
    var c = Commons.Color.popups ? Commons.Color.popups.background : Commons.Color.background
    return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b < 0.5
  }

  property real sx: 1
  property real vx: 0
  property real sy: 1
  property real vy: 0
  property real goal: 1
  property real response: openResponse
  property real damping: openDamping
  property real light: 0

  anchors.fill: parent
  z: 1000

  function opened() {
    var switching = !!(panel.popoutSwitching || panel.takingOver)
    var from = switching ? switchFrom : openFrom
    sx = from
    sy = from
    vx = vy = 0
    goal = 1
    response = openResponse
    damping = openDamping
    light = switching ? 0.4 : 1
    frames.running = true
  }

  function closed() {
    goal = closeTo
    response = closeResponse
    damping = 1
    frames.running = true
  }

  function spring(x, v, target, resp, damp, dt) {
    var k = Math.pow(2 * Math.PI / resp, 2)
    var c = 4 * Math.PI * damp / resp
    v += (-k * (x - target) - c * v) * dt
    x += v * dt
    return [x, v]
  }

  function step(frameTime) {
    var dt = Math.min(Math.max(frameTime, 0), 1 / 30) * timeScale
    var sub = 4
    var h = dt / sub
    // Across the bar is the axis the card grows away from it on.
    var rAcross = response
    var rAlong = goal >= 1 ? response * alongSkew : response
    for (var i = 0; i < sub; i++) {
      var a = spring(sx, vx, goal, alongX ? rAlong : rAcross, damping, h)
      sx = a[0]; vx = a[1]
      var b = spring(sy, vy, goal, alongX ? rAcross : rAlong, damping, h)
      sy = b[0]; vy = b[1]
    }
    light = light * Math.exp(-dt / 0.28)
    if (Math.abs(sx - goal) < 0.0015 && Math.abs(sy - goal) < 0.0015
        && Math.abs(vx) < 0.01 && Math.abs(vy) < 0.01 && light < 0.01) {
      sx = sy = goal
      light = 0
      frames.running = false
    }
  }

  FrameAnimation {
    id: frames
    running: false
    onTriggered: ctl.step(frameTime)
  }

  Connections {
    target: ctl.panel
    function onOpenChanged() {
      if (ctl.panel.open) ctl.opened()
      else ctl.closed()
    }
  }

  Scale {
    id: springScale
    objectName: "liquidGlassPopoutScale"
    origin.x: ctl.panel ? ctl.panel.growOrigin.x : 0
    origin.y: ctl.panel ? ctl.panel.growOrigin.y : 0
    xScale: ctl.sx
    yScale: ctl.sy
  }

  ShaderEffect {
    anchors.fill: parent
    fragmentShader: Qt.resolvedUrl("sheen.frag.qsb")
    property size itemSize: Qt.size(width, height)
    property real radius: ctl.card && ctl.card.radius !== undefined ? ctl.card.radius : 12
    property point origin: ctl.panel ? ctl.panel.growOrigin : Qt.point(0, 0)
    property real light: ctl.light
    property real rim: ctl.rimStrength
    property real dark: ctl.darkTheme ? 1 : 0
  }

  Component.onCompleted: {
    card.transform = [springScale]
    if (panel.open) opened()
  }
}
