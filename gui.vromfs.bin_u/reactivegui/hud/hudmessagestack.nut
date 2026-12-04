from "%rGui/globals/ui_library.nut" import *

function mkHudMessageStack(stack, mkContent, style) {
  let { entries } = stack
  let { size = FLEX_H, halign = null, vplace = null, isNewestFirst = false, entryPadding = null, transform = null,
    appearAnim = null, fadeAnim = null, faded = null } = style

  let mkEntry = @(entry) {
    key = entry.isFading ? $"fade{entry.id}" : entry.id
    size
    padding = entryPadding
    transform
    animations = entry.isFading ? fadeAnim
      : entry.isNew ? appearAnim
      : null
    children = mkContent(entry)
    ...(entry.isFading ? faded : null)
  }

  return @() {
    watch = entries
    size
    halign
    vplace
    flow = FLOW_VERTICAL
    children = isNewestFirst ? entries.get().map(mkEntry).reverse() : entries.get().map(mkEntry)
  }
}

let mkLineStyle = @[pure, nodiscard] (stack, entryPadding) {
  entryPadding
  transform = const { pivot = 0 }
  appearAnim = [{ prop = AnimProp.scale, from = [1, 0], to = [1, 1], duration = stack.appearSec, easing = InCubic, play = true }]
  fadeAnim = [{ prop = AnimProp.scale, from = [1, 1], to = [1, 0], duration = stack.fadeSec, easing = OutCubic, play = true }]
  faded = const { transform = { pivot = 0, scale = [1, 0] } }
}

return freeze({
  mkHudMessageStack
  mkLineStyle
})
