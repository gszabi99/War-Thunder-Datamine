from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, objPx
from "%rGui/components/text.nut" import mkText, fitTextArea
from "%rGui/components/blurPanel.nut" import wndBlurPanel
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, removeModalWindow
from "%rGui/components/weaponryCell.nut" import mkWeaponryCell
from "%appGlobals/weaponry/purchaseAmount.nut" import purchaseAmount
from "%rGui/ctrlsState.nut" import showConsoleButtons
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
from "eventbus" import eventbus_send
import "%rGui/components/modalWindow.nut" as modalWindow
import "%rGui/components/button.nut" as button
import "%rGui/components/slider.nut" as slider
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys

const WND_KEY = "weaponPurchaseAmount"
const SLIDER_KEY = "weaponPurchaseAmountSlider"

let font = fontsState.get("normal")
let gap = cssConst("blockInterval")
let stockSize = [cssConst("modItemWidth"), cssConst("modItemHeight")]
let stepSize = cssConst("sliderButtonSquareHeight")
let trackHeight = cssConst("progressHeight") + 2 * cssConst("sliderIncHeight")
let frameHeaderPadding = cssConst("frameHeaderPadding")
let frameHeight = cssConst("frameHeaderHeight") + cssConst("modCellHeight") + cssConst("frameFooterHeight")
let framePosY = objPx("1@centeredWndTopPosUnderLogo", { h = frameHeight })
let wndW = px("0.7@sf")

function mkWindow(initial) {
  let { id, covered, title, stock, owned, maxBuyAmount, discount } = initial
  let send = @(action, value = null) covered.get() ? null : eventbus_send("weaponPurchaseAmount.action", { id, action, value })
  let setAmount = @(value) send("set", value)
  let close = @() send("cancel")
  let amount = Computed(@() purchaseAmount.get()?.amount ?? 1)
  let capacity = owned + maxBuyAmount
  let stocked = Computed(@() owned + amount.get())
  let canChange = Computed(@() purchaseAmount.get() != null && !purchaseAmount.get().pending)
  let canDec = Computed(@() canChange.get() && amount.get() > 1)
  let canInc = Computed(@() canChange.get() && amount.get() < maxBuyAmount)
  let buyText = Computed(function() {
    let price = purchaseAmount.get()?.priceText ?? ""
    let label = loc("mainmenu/btnBuy")
    return price == "" ? label : $"{label} ({price})"
  })
  let content = {
    size = FLEX_H
    flow = FLOW_VERTICAL
    padding = gap
    gap
    children = [
      {
        size = [FLEX, stockSize[1]]
        flow = FLOW_HORIZONTAL
        valign = ALIGN_BOTTOM
        gap
        children = [
          mkWeaponryCell(stock, { key = "weaponPurchaseStock", size = stockSize })
          button({ id = "weaponPurchaseAmountDec", text = "-", size = [stepSize, stepSize], minWidth = stepSize,
            tooltip = @() loc("weaponry/descreaseValue"),
            margin = 0, centerText = true, isEnabled = canDec },
            @() setAmount(amount.get() - 1))
          {
            size = FLEX_H
            flow = FLOW_VERTICAL
            margin = [0, gap]
            children = [
              function() {
                let text = $"+{amount.get()}"
                let [w, h] = calc_str_box(text, { font })
                return { watch = [amount, stocked], size = [FLEX, h], children = {
                  pos = [pw(100.0 * stocked.get() / capacity), 0]
                  children = mkText(text, font, cssColors.userlogColoredText, { pos = [-w / 2, 0] })
                } }
              }
              slider({ id = SLIDER_KEY, minVal = 0, maxVal = capacity, step = 1, hasThumb = true,
                isEnabled = canChange }, stocked, @(_id, value) setAmount(value - owned), [FLEX, trackHeight])
            ]
          }
          button({ id = "weaponPurchaseAmountInc", text = "+", size = [stepSize, stepSize], minWidth = stepSize,
            tooltip = @() loc("weaponry/increaseValue"),
            margin = 0, centerText = true, isEnabled = canInc },
            @() setAmount(amount.get() + 1))
        ]
      }
      {
        size = FLEX_H
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          button({ id = "weaponPurchaseAmountMax", text = loc("profile/maximumExp"), hotkey = "J:Y", isEnabled = canInc,
            tooltip = @() loc("shop/setMaxValue") },
            @() setAmount(maxBuyAmount))
          { size = FLEX_H }
          discount > 1 ? mkText($"-{discount}%", font, cssColors.goodTextColor) : null
          button({ id = "weaponPurchaseAmountBuy", visualStyle = "purchase", hotkey = "J:X", isEnabled = canChange,
            content = @(_sf, _enabled, color) @() { watch = buyText, children = fitTextArea(buyText.get(), font, color) } },
            @() send("buy"))
        ]
      }
    ]
  }
  return {
    key = WND_KEY
    onAttach = @() showConsoleButtons.get() ? moveCursorToKey(SLIDER_KEY) : null
    blockControls = true
    onClick = @() null
    hotkeys = null
    children = [
      wndBlurPanel
      modalWindow({
        content
        frameParams = { key = "weaponPurchaseAmountFrame", size = [wndW, SIZE_TO_CONTENT],
          vplace = ALIGN_TOP, pos = [0, framePosY] }
        headerParams = {
          content = fitTextArea(title, fontsState.get("medium"), cssColors.commonTextColor,
            { margin = [0, frameHeaderPadding] })
          closeBtn = { key = "weaponPurchaseAmountClose", hotkeys = null, onClick = close }
        }
      })
      mkBattleCloseKeys(close, covered)
    ]
  }
}

let openId = keepref(Computed(@() purchaseAmount.get()?.id))
let show = @(id) id == null ? removeModalWindow(WND_KEY) : addModalWindow(mkWindow(purchaseAmount.get()))
openId.subscribe(show)
show(openId.get())
