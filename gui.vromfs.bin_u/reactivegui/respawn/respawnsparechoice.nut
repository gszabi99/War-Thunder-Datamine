from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst
from "%rGui/components/itemsListPopup.nut" import openItemsListPopup, removeItemsListPopup
from "%rGui/components/checkbox.nut" import mkSideCheckbox
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard
from "%appGlobals/respawn/respawnSlotbarState.nut" import respawnSlotbar
from "eventbus" import eventbus_send, eventbus_subscribe
import "%rGui/components/button.nut" as button
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%appGlobals/style/cssColors.nut" as cssColors

const POPUP_UID = "respawnSpareChoice"

let blockInterval = cssConst("blockInterval")
let navBarH = cssConst("checkboxSize") + 5 * blockInterval + cssConst("buttonHeight")
let dpPx = cssConst("dp")

let sendAction = @(action, params = {}) eventbus_send("respawnSlotbar.action", { ...params, action })

let choiceW = Computed(@() respawnSlotbar.get().spareChoice)
let itemsW = Computed(@() choiceW.get()?.items ?? [])
let noConfirmW = Computed(@() choiceW.get()?.noConfirm ?? false)
let selectedIdx = Watched(0)
let canUseW = Computed(@() !(itemsW.get()?[selectedIdx.get()].isExpired ?? true))

let mkFooter = @() {
  size = [FLEX, navBarH]
  children = [
    { size = [FLEX, dpPx], pos = [0, blockInterval], rendObj = ROBJ_SOLID, color = cssColors.frameSeparatorColor }
    {
      hplace = ALIGN_RIGHT
      vplace = ALIGN_CENTER
      flow = FLOW_VERTICAL
      halign = ALIGN_RIGHT
      gap = blockInterval
      children = [
        mkSideCheckbox({ id = "spareNoConfirm", text = loc("skipInBattleSpareActivateConfirm") }, noConfirmW,
          @(_, value) sendAction("spareNoConfirm", { value }))
        button({ id = "spareUse", text = loc("msgbox/btn_use"), hotkey = "J:X", isEnabled = canUseW, margin = 0 },
          @() sendAction("spareUse", { idx = selectedIdx.get() }))
      ]
    }
  ]
}


local cursorBackKey = null
local tooltipKey = null

function hideSpareTooltip(key = null) {
  if (tooltipKey == null || (key != null && key != tooltipKey))
    return
  hideTooltipCard(tooltipKey)
  tooltipKey = null
}
eventbus_subscribe("respawn.hideTooltipCard", @(_) hideSpareTooltip())

function onSpareTooltip(p, key) {
  if (p?.rect == null)
    return hideSpareTooltip(key)
  hideSpareTooltip()
  tooltipKey = key
  requestTooltipCard(key, p.tooltipId, p.rect, @() null)
}

function openSpareChoice(rect, slotKey) {
  let movesCursor = choiceW.get()?.movesCursor ?? false
  cursorBackKey = movesCursor ? slotKey : null
  selectedIdx.set(choiceW.get()?.selectedIdx ?? 0)
  openItemsListPopup(rect, {
    uid = POPUP_UID
    items = itemsW
    selectedIdx
    onClose = @() sendAction("spareClose")
    onTooltip = onSpareTooltip
    footer = mkFooter()
    movesCursor
  })
}

function removeSpareChoice() {
  hideSpareTooltip()
  removeItemsListPopup(POPUP_UID)
  if (cursorBackKey != null)
    moveCursorToKey(cursorBackKey)
  cursorBackKey = null
}

return freeze({
  hasSpareChoice = Computed(@() choiceW.get() != null)
  openSpareChoice
  removeSpareChoice
})
