import QtQuick
import qs.Commons

// Finds the KeyboardPanel a bar widget opens and gives its card the Liquid
// Glass pop-out (PopoutSpring.qml). The bar calls attach(owner) as a panel
// asks to be the open one; KeyboardPanel and the panels themselves ship with
// Omarchy and stay untouched.
//
// If a future Omarchy reshapes KeyboardPanel so the card can't be found, the
// panel just opens the stock way.
Item {
  id: host
  visible: false

  function attach(owner) {
    if (Style.duration(100) <= 0 || !owner) return
    var panel = findPanel(owner)
    if (!panel) return
    var card = findCard(panel)
    if (!card || hasSpring(card)) return
    springComponent.createObject(card, { panel: panel, card: card })
  }

  // The panel is a KeyboardPanel somewhere under the widget that owns it,
  // usually a direct child.
  function findPanel(owner) {
    var queue = [owner]
    var seen = 0
    while (queue.length > 0 && seen < 800) {
      var o = queue.shift()
      seen++
      if (!o) continue
      if (o.growOrigin !== undefined && o.cardTarget !== undefined && o.coordinatorKey !== undefined
          && o.coordinatorKey === owner)
        return o
      var kids = o.data
      if (kids) for (var i = 0; i < kids.length; i++) queue.push(kids[i])
    }
    return null
  }

  // The card is the panel's BorderSurface (the item with the `shown` fade).
  // KeyboardPanel's `contentItem` is the list of its content's children, not
  // the window's content item: they sit in a holder whose parent is the card.
  function findCard(panel) {
    var content = panel.contentItem
    var first = content && content.length > 0 ? content[0] : null
    var holder = first ? first.parent : null
    var card = holder ? holder.parent : null
    return card && card.shown !== undefined && card.borderSpec !== undefined ? card : null
  }

  function hasSpring(card) {
    var t = card.transform
    for (var i = 0; t && i < t.length; i++)
      if (t[i] && t[i].objectName === "liquidGlassPopoutScale") return true
    return false
  }

  Component {
    id: springComponent
    PopoutSpring { }
  }
}
