











from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, objPx, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/components/gamepadImgByKey.nut" import mkImageCompByDargKey
from "%rGui/components/gamepadFocusFrame.nut" import mkFocusFrame
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/components/overflowText.nut" as mkOverflowText
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor

let soundWt = require_optional("sound_wt")

let [fontNormal, fontMedium] = ["normal", "medium"].map(@(f) fontsState.get(f))
let [activeColor, commonColor, rowSelColor, rowHoverColor, dimColor] = ["activeTextColor", "commonTextColor",
  "listboxSelOptionColor", "listboxHoverOptionColor", "fadedTextColor"].map(cssColor)
let [blockInterval, iconSize, rowH, campaignMarginTop, chapterTextPad, hintSize] = ["blockInterval", "cIco",
  "baseTrHeight", "campaignMarginTop", "missionItemTextPaddingLeft", "buttonIconHeight"].map(cssConst)

let centerPx = @(outer, inner) roundPx((outer - inner) / 2.0)
let rowTextLayout = [fontNormal, fontMedium].map(function(font) {
  let height = calc_str_box("A", { font })[1] + 2
  return { font, height, pos = [rowH, centerPx(rowH, height)] }
})


const LIST_SHIFT = 4
let listW = px("0.5@sf")
let missionMargin = px("3*@sf/@pf_outdated")
let rowIconX = objPx("@missionBoxImageOffsetX - 50%w", { w = iconSize, h = iconSize })

let [wndW, wndH, navBarH, dpPx] = ["srw", "maxWindowHeight", "frameFooterHeightLarge", "dp"].map(cssConst)
let wndUnits = { pw = sw(100), ph = sh(100), w = wndW, h = wndH }
let contentH = wndH - cssConst("frameTopPadding") - navBarH
let descX = listW - LIST_SHIFT + 2 * blockInterval + dpPx
let chapterWnd = freeze({ wndW, wndH, navBarH, contentH, descX, contentW = wndW - 2 * cssConst("framePadding"),
  pos = [objPx("50%pw-50%w", wndUnits), objPx("1@centeredWndTopPosUnderLogo", wndUnits)] })
let chapterSeparator = freeze({ size = [dpPx, contentH], pos = [descX - blockInterval - dpPx, 0], rendObj = ROBJ_SOLID,
  color = cssColor("separatorBlockColor") })

let rowKey = @(id) $"mission_row_{id}"
let emptyW = roundPx(0.8 * listW)

let emptyTopGap = freeze({ size = flex(4) })
let emptyBottomGap = freeze({ size = flex(6) })

let colorIds = { campaign = ["campaignColor"], chapterUnlocked = ["chapterUnlockedColor", "chapterUnlockedSelectColor"],
  locked = ["missionLockedColor", "missionLockedSelectColor", "missionLockedHoverColor"],
  [""] = ["missionUnlockedColor", "missionUnlockedSelectColor", "missionUnlockedHoverColor"] }
function textColor(itemType, isSelected, isHover) {
  let ids = colorIds?[itemType] ?? colorIds[""]
  return cssColor(ids?[isSelected ? 1 : isHover ? 2 : 0] ?? ids[0])
}


let rowText = @(row, isSelected, isHover, width, layout) mkOverflowText({ width, height = layout.height, font = layout.font,
  text = row?.dimText == null ? row.text : $"{row.text}<color={dimColor}>{row.dimText}</color>",
  measureText = row?.dimText == null ? null : $"{row.text}{row.dimText}",
  color = textColor(row.itemType, isSelected, isHover),
  padLeft = row.itemType == "chapterUnlocked" ? chapterTextPad : row.itemType == "campaign" ? 0 : blockInterval,
  isActive = isSelected || isHover })

function mkChapterList(p) {
  let { rowsW, selectedW, openIdW, scrollToW, cursorToW, emptyTextW, heightW, onAction } = p
  let rowEnds = Computed(function() {
    local y = 0
    return rowsW.get().map(@(r) y += (r.itemType == "campaign" ? campaignMarginTop : 0) + rowH)
  })
  let listContentH = Computed(@() rowEnds.get()?[rowEnds.get().len() - 1] ?? 0)

  
  function keepInView(offset, viewH, idx) {
    let top = idx == 0 ? 0 : rowEnds.get()?[idx - 1]
    if (top != null)
      offset.set(top < offset.get() || top >= offset.get() + viewH ? top : max(offset.get(), top + rowH - viewH))
  }

  function chapterRow(row, idx, rowW, offset, viewH) {
    let textLayout = rowTextLayout[row.itemType == "campaign" ? 1 : 0]
    let sf = Watched(0)
    let aHint = mkImageCompByDargKey(JB.A, null,{ height = hintSize, hplace = ALIGN_RIGHT,
      pos = [0, centerPx(rowH, hintSize)], margin = [0, cssConst("buttonImgMargin"), 0, 0] })
    let { itemType, icon, isCollapsable, isCollapsed } = row
    let leftMargin = itemType == "" || itemType == "locked" || itemType == "campaign" ? missionMargin : 0
    let w = rowW - leftMargin
    let focusFrame = mkFocusFrame()
    let xmbNode = XmbNode({ onFocus = @() keepInView(offset, viewH, idx) })
    let iconComp = icon == "" ? null : { size = iconSize, pos = [rowIconX, centerPx(rowH, iconSize)],
      rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT, image = mkIconPicture(icon, iconSize) }
    let collapseBtn = !isCollapsable ? null : { size = rowH, behavior = Behaviors.Button, skipDirPadNav = true,
      onClick = @() onAction("collapse", { id = row.id }), children = mkText(isCollapsed ? "+" : "-", fontNormal,
        activeColor, { pos = [itemType == "campaign" ? chapterTextPad : 0, 0], vplace = ALIGN_CENTER,
          size = [px("2%@sf"), SIZE_TO_CONTENT], halign = ALIGN_CENTER }) }
    function onElemState(s) {
      if (((sf.get() ^ s) & S_HOVER) != 0)
        onAction("hover", { idx, isHover = (s & S_HOVER) != 0 })
      sf.set(s)
    }
    function onClick() {
      if (selectedW.get() != idx) {
        soundWt?.playSound("choose")
        onAction("select", { idx })
      }
    }
    return function() {
      let [isSelected, isHover] = [selectedW.get() == idx, (sf.get() & S_HOVER) != 0]
      let isPadHover = showConsoleButtons.get() && isHover
      return { watch = [sf, selectedW, showConsoleButtons], key = rowKey(row.id), size = [w, rowH], rendObj = ROBJ_SOLID,
        margin = [itemType == "campaign" ? campaignMarginTop : 0, 0, 0, leftMargin], behavior = Behaviors.Button,
        color = isSelected ? rowSelColor : isHover ? rowHoverColor : 0, xmbNode, onElemState, onClick,
        onDetach = @() sf.set(0), onDoubleClick = @() onAction("dblClick", { idx }), children = [iconComp,
          { pos = textLayout.pos, children = rowText(row, isSelected, isHover, w - rowH, textLayout) }, collapseBtn,
          isPadHover && !isSelected ? aHint : null, isPadHover ? focusFrame : null] }
    }
  }

  function chapterRows(innerW, offset, viewH) {
    let xmbNode = XmbContainer({ wrap = false, isViewport = true })
    return @() { watch = [rowsW, listContentH], size = [innerW, listContentH.get()], flow = FLOW_VERTICAL, xmbNode,
      children = rowsW.get().map(@(row, idx) chapterRow(row, idx, innerW, offset, viewH)) } 
  }

  let listOffset = Watched(0)
  let applyScrollTo = @(v) v == null ? null : keepInView(listOffset, heightW.get(), v.idx)
  let applyCursorTo = @(v) v?.idx not in rowsW.get() ? null : moveCursorToKey(rowKey(rowsW.get()[v.idx].id))

  let emptyText = @() { watch = [emptyTextW, heightW], size = [emptyW, heightW.get()], hplace = ALIGN_CENTER,
    flow = FLOW_VERTICAL, children = emptyTextW.get() == "" ? null : [emptyTopGap, { size = FLEX_H,
      rendObj = ROBJ_TEXTAREA, behavior = Behaviors.TextArea, halign = ALIGN_CENTER, font = fontNormal, color = commonColor,
      text = emptyTextW.get() }, emptyBottomGap] }

  
  let listSubs = [[scrollToW, applyScrollTo], [cursorToW, applyCursorTo]]
  return @() { watch = [heightW, openIdW], size = [listW, SIZE_TO_CONTENT], children = {
    key = openIdW.get(), size = [listW, SIZE_TO_CONTENT], children = [
      scrollBox({ size = [listW, heightW.get()], contentHeight = listContentH, scrollOffsY = listOffset }, chapterRows),
      emptyText]
    function onAttach() {
      listOffset.set(0)
      foreach (s in listSubs) {
        s[1](s[0].get())
        s[0].subscribe(s[1])
      }
    }
    onDetach = @() listSubs.each(@(s) s[0].unsubscribe(s[1]))
  } }
}

return freeze({ mkChapterList, LIST_SHIFT, listW, chapterWnd, chapterSeparator })
