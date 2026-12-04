


from "math" import max

function hFlowLayout(items, lineW) {
  let boxes = []
  local x = 0
  local lineTop = 0
  local lineH = 0
  local lineBottomMargin = 0
  local prevRightMargin = 0
  local isLineEmpty = true
  foreach (item in items) {
    let { w, h, mx, my, isCentered = false } = item
    local left = isLineEmpty ? mx : x + max(prevRightMargin, mx)
    if (!isLineEmpty && left + w + mx > lineW) {
      lineTop += lineH
      left = mx
      isLineEmpty = true
    }
    if (isLineEmpty) {
      lineTop += boxes.len() > 0 ? max(lineBottomMargin, my) : my
      lineH = 0
      lineBottomMargin = 0
    }
    boxes.append([left + (isCentered ? ((lineW - w) / 2.0 + 0.5).tointeger() : 0), lineTop, w, h])
    x = left + w
    prevRightMargin = mx
    lineH = max(lineH, h)
    lineBottomMargin = max(lineBottomMargin, my)
    isLineEmpty = false
  }
  return { boxes, height = boxes.len() > 0 ? lineTop + lineH + lineBottomMargin : 0 }
}

return hFlowLayout
