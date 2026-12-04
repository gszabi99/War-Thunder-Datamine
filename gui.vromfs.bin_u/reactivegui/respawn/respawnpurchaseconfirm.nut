





from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkText, mkIconPicture
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/components/blurPanel.nut" import wndBlurPanel
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/tooltip.nut" import hoverHint
from "%appGlobals/respawn/respawnScreenState.nut" import respawnScreen
from "eventbus" import eventbus_send
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%appGlobals/style/cssColors.nut" as cssColors

const WND_KEY = "respawnPurchaseConfirm"
const YES_KEY = "respawnPurchaseYes"

let fontMedium = fontsState.get("medium")
let fontNormal = fontsState.get("normal")
let bandH = px("0.52@scrn_tgt")

let bandShift = roundPx((bandH - px("0.5@scrn_tgt")) / 2.0)
let buttonsGap = px("0.03@scrn_tgt")
let textW = px("1.1@sf")
let textPadLeft = px("0.5*@scrn_tgt/100.0")
let iconSize = cssConst("cIco")
let itemGap = cssConst("gcButtonsInterval")
let itemH = cssConst("bigButtonHeight")
let itemPadX = cssConst("bigButtonTextPadding")
let itemPadY = cssConst("buttonImgPadding")
let valueMinW = px("0.05@sf")

let iconShift = roundPx((itemH - 2 * itemPadY - iconSize) / 2.0) - itemPadX
let sepSize = [cssConst("gcSeparatorSize"), roundPx(itemH / 2.0)]
let balancePos = [px("0.5sw + 0.5@gcToBattleButtonPlaceWidth"), cssConst("topGamercardButtonsPos")]
let balanceH = cssConst("gamercardHeight")

let confirmW = Computed(@() respawnScreen.get().weaponPresets?.purchaseConfirm)
let answer = @(isYes) eventbus_send("respawn.action", { action = "presetPurchaseAnswer", isYes })

const BAND_IMAGE = "#ui/gameuiskin#option_select_odd"


function mkBalanceItem(image, value, hasSeparator, key, hint) {
  let icon = { size = iconSize, transform = { translate = [iconShift, 0] }, rendObj = ROBJ_IMAGE,
    image = mkIconPicture(image, iconSize) }
  return hoverHint(key, hint).__update({
    size = [SIZE_TO_CONTENT, itemH]
    margin = [0, 0, 0, itemGap]
    children = [
      {
        size = FLEX_V
        padding = [itemPadY, itemPadX]
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          icon
          { minWidth = valueMinW, children = mkText(value, fontNormal, cssColors.commonTextColor) }
        ]
      }
      
      !hasSeparator ? null : { size = sepSize, pos = [roundPx((itemGap + sepSize[0]) / 2.0), 0], hplace = ALIGN_RIGHT,
        vplace = ALIGN_CENTER, rendObj = ROBJ_SOLID, color = 0xFF383838 }
    ]
  })
}

function mkConfirm(view, buttons) {
  let { text, wp, gold = null } = view
  return {
    size = FLEX
    children = [
      wndBlurPanel
      
      {
        size = [FLEX, bandH]
        pos = [0, bandShift]
        vplace = ALIGN_CENTER
        children = commonBg({ image = BAND_IMAGE, repeat = "expand", position = "1, 5",
            bgcolor = cssColors.shadeBackgroundColor4 })
          .extend(commonBg({ image = BAND_IMAGE, repeat = "expand", position = "1, 5" }))
      }
      {
        size = FLEX_H
        vplace = ALIGN_CENTER
        flow = FLOW_VERTICAL
        halign = ALIGN_CENTER
        gap = buttonsGap
        children = [
          {
            size = [textW, SIZE_TO_CONTENT]
            padding = [0, 0, 0, textPadLeft]
            rendObj = ROBJ_TEXTAREA
            behavior = Behaviors.TextArea
            halign = ALIGN_CENTER
            font = fontMedium
            color = cssColors.commonTextColor
            colorTable = cssColorTable
            text
          }
          buttons
        ]
      }
      {
        size = [SIZE_TO_CONTENT, balanceH]
        pos = balancePos
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          mkBalanceItem("#ui/gameuiskin#shop_warpoints.svg", wp, true, "respawnPurchaseWp", loc("mainmenu/warpoints"))
          gold == null ? null
            : mkBalanceItem("#ui/gameuiskin#shop_warpoints_premium.svg", gold, false, "respawnPurchaseGold",
                loc("mainmenu/gold"))
        ]
      }
    ]
  }
}

function mkWnd() {
  let noSf = Watched(0)
  let buttons = {
    flow = FLOW_HORIZONTAL
    children = [
      
      button({ id = YES_KEY, text = loc("msgbox/btn_yes"), hotkey = "J:X", isSelected = true }, @() answer(true))
      button({ id = "respawnPurchaseNo", text = loc("msgbox/btn_no"), hotkey = JB.B, stateFlags = noSf },
        @() answer(false))
    ]
  }
  return {
    key = WND_KEY
    
    hotkeys = [["^Esc", @() answer(false)], [$"^{JB.A}", @() answer((noSf.get() & S_HOVER) == 0)]]
    
    onClick = @() null
    children = @() {
      watch = confirmW
      size = FLEX
      children = confirmW.get() == null ? null : mkConfirm(confirmW.get(), buttons)
    }
  }
}

return freeze({
  hasPurchaseConfirm = Computed(@() confirmW.get() != null)
  openPurchaseConfirm = @() addModalWindow(mkWnd())
  removePurchaseConfirm = @() removeModalWindow(WND_KEY)
})
