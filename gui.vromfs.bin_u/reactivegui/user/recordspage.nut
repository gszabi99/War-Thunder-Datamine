


from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import mkText, mkIconPicture
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let soundWt = require_optional("sound_wt")

const WHITE = 0xFFFFFFFF
const MODES_BG_COLOR = 0x11111111
const FADE_COLOR = 0xFF111922

let fontNormal = fontsState.get("normal")
let fontNormalBold = fontsState.get("normalBold")
let headerW = cssConst("accountHeaderWidth")
let pagePadTop = px("24@sf/@pf")
let modesH = px("48@sf/@pf")
let modesPad = px("13@sf/@pf + 12@sf/@pf")
let modesGap = px("12@sf/@pf")
let tabLineH = px("3@sf/@pf")

let tablePad = px("27@sf/@pf")
let rowH = px("32@sf/@pf")
let headerRowH = px("67@sf/@pf")
let cellPad = px("5@sf/@pf")
let namePadLeft = px("3@sf/@pf")
let scrollW = headerW + px("20@sf/@pf")
let topFadeH = px("54@sf/@pf")
let bottomFadeH = px("52@sf/@pf")


let modeStates = {}

function mkModeTab(m, mode, onMode) {
  let { sf } = modeStates[m.diffCode]
  return @() {
    watch = [sf, mode]
    size = FLEX
    behavior = Behaviors.Button
    onElemState = @(s) sf.set(s)
    onDetach = @() sf.set(0)
    function onClick() {
      if (mode.get() == m.diffCode)
        return
      soundWt?.playSound("click")
      onMode(m.diffCode)
    }
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    children = [
      mkText(m.tabName, fontNormal, mode.get() == m.diffCode ? WHITE
        : (sf.get() & S_HOVER) != 0 ? cssColors.headerOptionSelectedTextColor : cssColors.headerOptionTextColor)
      mode.get() != m.diffCode && (sf.get() & S_HOVER) == 0 ? null : {
        size = [FLEX, tabLineH]
        vplace = ALIGN_BOTTOM
        rendObj = ROBJ_SOLID
        color = mode.get() == m.diffCode ? cssColors.headerOptionSelectedColor : cssColors.headerOptionHoverColor
      }
    ]
  }
}


let headerTextH = (1.5 * calc_str_box("A", { font = fontNormalBold })[1] + 0.5).tointeger()

let headerBoxH = headerTextH + px("13@sf/@pf")
let separatorLift = headerRowH - headerBoxH - (headerRowH - 1.1 * headerBoxH).tointeger()

let mkHeaderRow = @(row) {
  size = [FLEX, headerRowH]
  children = [
    {
      size = [FLEX, headerTextH]
      vplace = ALIGN_BOTTOM
      pos = [0, -(0.1 * headerTextH + 0.5).tointeger()]
      halign = ALIGN_CENTER
      children = mkText(row.text, fontNormalBold, WHITE)
    }
    { size = [FLEX, 2 * cssConst("dp")], vplace = ALIGN_BOTTOM, pos = [0, -separatorLift], rendObj = ROBJ_SOLID,
      color = cssColors.separatorColor }
  ]
}


let mkStatRow = @(row) {
  size = [FLEX, rowH]
  flow = FLOW_HORIZONTAL
  padding = [0, cellPad]
  children = [
    mkText(row.text, fontNormal, cssColors.commonTextColor, { size = FLEX_H,
      padding = [0, 0, 0, namePadLeft] })
    mkText(row.value, fontNormal, WHITE)
  ]
}

let tableHeight = @(rows) 2 * tablePad + rows.reduce(@(h, r) h + (r?.isHeader ? headerRowH : rowH), 0)

let mkTable = @(rows) {
  size = [headerW, tableHeight(rows)]
  padding = tablePad
  flow = FLOW_VERTICAL
  children = rows.map(@(r) r?.isHeader ? mkHeaderRow(r) : mkStatRow(r))
}


function setRecordsView(records, isNewOpen) {
  foreach (m in records.modes) {
    let st = modeStates?[m.diffCode] ?? { sf = Watched(0), offset = Watched(0), contentH = Watched(0) }
    modeStates[m.diffCode] <- st
    st.contentH.set(tableHeight(m.rows))
    if (isNewOpen)
      st.offset.set(0)
  }
}

let mkFade = @(h, ovr = {}) {
  size = [FLEX, h]
  rendObj = ROBJ_IMAGE
  color = FADE_COLOR
  image = mkIconPicture("#ui/gameuiskin#wnd_gradient@@ss.svg", 4, 32)
}.__update(ovr)

function mkRecordsPage(records, mode, onMode, pageH) {
  let tabs = records.modes.map(@(m) mkModeTab(m, mode, onMode))
  let viewH = pageH - pagePadTop - modesH
  let topFade = mkFade(topFadeH, { transform = { rotate = 180 } })
  let bottomFade = mkFade(bottomFadeH, { vplace = ALIGN_BOTTOM })
  return {
    size = [headerW, pageH]
    hplace = ALIGN_CENTER
    padding = [pagePadTop, 0, 0, 0]
    flow = FLOW_VERTICAL
    children = [
      {
        size = [FLEX, modesH]
        rendObj = ROBJ_SOLID
        color = MODES_BG_COLOR
        padding = [0, modesPad]
        flow = FLOW_HORIZONTAL
        gap = modesGap
        children = tabs
      }
      function() {
        let { offset, contentH } = modeStates[mode.get()]
        let table = mkTable(records.modes.findvalue(@(m) m.diffCode == mode.get())?.rows ?? [])
        return {
          watch = [mode, contentH]
          size = [FLEX, viewH]
          children = [
            scrollBox({ size = [scrollW, viewH], contentHeight = contentH, scrollOffsY = offset },
              @(_innerW, _offset, _viewH) table)
            topFade
            contentH.get() < viewH * 0.9 ? null : bottomFade
          ]
        }
      }
    ]
  }
}

return freeze({ mkRecordsPage, setRecordsView })
