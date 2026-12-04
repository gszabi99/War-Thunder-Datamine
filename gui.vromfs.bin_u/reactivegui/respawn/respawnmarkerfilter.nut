from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/checkbox.nut" import mkFormCheckbox
from "%rGui/components/text.nut" import mkText
from "%appGlobals/respawn/respawnScreenState.nut" import respawnScreen, RESET_ID, SELECT_ALL_ID
from "eventbus" import eventbus_send
import "%rGui/components/button.nut" as button
import "%rGui/components/modalPopupWnd.nut" as modalPopupWnd
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const BTN_ID = "respawn_marker_filter"
const POPUP_UID = "respawnMarkerFilterPopup"

let btnSize = cssConst("buttonHeight")
let gap = cssConst("blockInterval")
let columnW = px("0.3@scrn_tgt")
let filterW = Computed(@() respawnScreen.get().markerFilter)

let send = @(typeName, id, value = null) eventbus_send("respawn.action", { action = "markerFilter", typeName, id, value })
let sendOpen = @(isOpen) eventbus_send("respawn.action", { action = "modalOpen", isOpen })

function mkColumn(colIdx) {
  let colW = Computed(@() filterW.get()?[colIdx])
  let typeName = colW.get()?.typeName
  let rows = (colW.get()?.checkbox ?? []).map(function(c, rowIdx) {
    let state = Computed(@() colW.get()?.checkbox[rowIdx].value ?? false)
    return mkFormCheckbox({ id = c.id, text = c.text }, state, @(id, value) send(typeName, id, value))
  })
  let resetBtn = button({ id = $"{typeName}_reset", text = loc("mainmenu/btnReset") }, @() send(typeName, RESET_ID))
  let allBtn = button({ id = $"{typeName}_all", text = loc("ui/select_all") }, @() send(typeName, SELECT_ALL_ID))
  return function() {
    let { title = "", checkbox = [] } = colW.get()
    return {
      watch = colW
      size = [columnW, SIZE_TO_CONTENT]
      flow = FLOW_VERTICAL
      halign = ALIGN_RIGHT
      children = [mkText(title, fontsState.get("small"), cssColors.commonTextColor)]
        .extend(rows)
        .append(checkbox.findindex(@(c) c.value) != null ? resetBtn : null,
          checkbox.findindex(@(c) !c.value) != null ? allBtn : null)
    }
  }
}

function openFilter() {
  let columns = (filterW.get() ?? []).map(@(_col, idx) mkColumn(idx))
  modalPopupWnd.add(gui_scene.getCompAABBbyKey(BTN_ID), {
    uid = POPUP_UID
    popupHalign = ALIGN_RIGHT
    padding = gap
    flow = FLOW_HORIZONTAL
    gap = { size = [1, FLEX], rendObj = ROBJ_SOLID, color = cssColors.separatorBlockColor }
    
    onAttach = @() sendOpen(true)
    onDetach = @() sendOpen(false)
    children = columns
  })
}

let mkIcon = @(_sf, _isEnabled, textColor) {
  size = btnSize
  rendObj = ROBJ_IMAGE
  color = textColor
  image = Picture($"ui/gameuiskin#filter_icon.svg:{btnSize}:{btnSize}:K")
}

let filterBtn = button({ id = BTN_ID, size = btnSize, margin = [0, 0, gap, 0], minWidth = btnSize, content = mkIcon },
  openFilter)

return @() {
  watch = filterW
  onDetach = @() modalPopupWnd.remove(POPUP_UID)
  children = filterW.get() == null ? null : filterBtn
}
