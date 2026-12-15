from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send, eventbus_subscribe
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/battleButtonView.nut" import mkBattleButton
from "%rGui/components/blurPanel.nut" import wndBlurPanel
from "%rGui/components/optionRows.nut" import mkRowsList
from "%rGui/components/text.nut" import mkText, pictureName
from "%rGui/components/tutorWnd.nut" import openTutorWnd, closeTutorWnd
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
from "%rGui/components/slotbar/mainSlotbar.nut" import mkMainSlotbar
from "%appGlobals/options/testFlightScreenState.nut" import testFlightModel, getTestFlightOptionsWidth,
  TEST_FLIGHT_SLOTBAR_OWNER
from "%rGui/components/tooltipCard.nut" import requestTooltipCard, hideTooltipCard

import "%rGui/components/weaponryGrid.nut" as mkWeaponryGrid
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/button.nut" as button
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

const TYPE_HINT_KEY = "testFlightUnitHint"

let { screen, items, itemW } = testFlightModel
let sendAction = @(action, params = {}) eventbus_send("testFlight.action", { ...params, action })
let available = Computed(@() screen.get().available)
let canUseBuilder = Computed(@() screen.get().canUseBuilder)
let title = Computed(@() screen.get().title)
let art = Computed(@() screen.get().art)
let reason = Computed(@() screen.get().reason)
let canWish = Computed(@() screen.get().canWish)
let wishlistFull = Computed(@() screen.get().wishlistFull)
let rowsW = Computed(@() screen.get().rows)
let shownRowsW = Computed(@() rowsW.get().filter(@(row) items.get()?[row.itemId]?.shown ?? true))
let activeRowIdW = Watched(null)
let frameWidth = px("1@rw")
let frameTop = cssConst("minYposWindow")
let hasSlotbar = Computed(@() screen.get().hasSlotbar)
let hangarBlur = wndBlurPanel.__merge({ rendObj = wndBlurPanel.rendObj == null ? null : ROBJ_WORLD_BLUR })
let framePadding = cssConst("framePadding")
let headerSize = cssConst("frameTopPadding")
let navBarH = cssConst("frameFooterHeightLarge")
let blockInterval = cssConst("blockInterval")
let rowH = cssConst("optContainerCompactHeight")
let optionsWidth = getTestFlightOptionsWidth(frameWidth, framePadding)
let sliderTextW = px("80@sf/@pf")
let bodyWidth = frameWidth - 2 * framePadding
let bodyHeight = Computed(@() sh(100) - frameTop
  - cssConst(hasSlotbar.get() ? "wndWithSlotbarBottomOffset" : "bottomBarHeight") - headerSize - navBarH)
let artSize = [roundPx(bodyWidth * 0.2), roundPx(bodyWidth * 0.12)]
let artPos = [roundPx(bodyWidth * 0.015), -3 * blockInterval]
let weaponsW = Computed(@() screen.get().weapons)
let rowsHeight = Computed(@() shownRowsW.get().len() * (rowH + blockInterval))
let weaponGrid = mkWeaponryGrid({
  keyPrefix = "testFlight"
  weaponsW
  chooserW = Computed(@() screen.get().chooser)
  stretch = false
  singleLineName = true
  sendAction
  onGridDetach = closeTutorWnd
})
let weaponsHeight = Computed(weaponGrid.getHeight)
eventbus_subscribe("testFlight.showTutor", @(p) openTutorWnd(p.steps))

let rows = mkRowsList(shownRowsW, {
  itemW
  activeRowIdW
  leftW = @(w) w / 2
  isLabelLeft = false
  rightMaxW = cssConst("optContainerRightCellWidth")
  valueTextW = sliderTextW
  rowH
  onChange = @(id, value) sendAction("changeValue", { id, value })
  onHover = @(row) activeRowIdW.set(row.id)
})
let onBack = @() sendAction("back")
let startText = Watched(loc("mainmenu/btnOk"))
let fontNormal = fontsState.get("normal")

let unitTooltipId = Computed(@() screen.get().unitTooltipId)

let artwork = @() {
  watch = [art, unitTooltipId]
  key = "testFlightArtwork"
  pos = artPos
  vplace = ALIGN_BOTTOM
  size = artSize
  rendObj = ROBJ_IMAGE
  keepAspect = KEEP_ASPECT_FIT
  image = art.get() == "" ? null : Picture(pictureName(art.get()))
  behavior = unitTooltipId.get() == "" ? null : Behaviors.Button
  skipDirPadNav = true
  onHover = unitTooltipId.get() == ""
    ? null
    : @(on, evt) on
      ? requestTooltipCard(TYPE_HINT_KEY, unitTooltipId.get(), evt.targetRect)
      : hideTooltipCard(TYPE_HINT_KEY)
  onDetach = @() hideTooltipCard(TYPE_HINT_KEY)
}

let scrollOffsY = Watched(0)
unitTooltipId.subscribe(function(_) {
  scrollOffsY.set(0)
  activeRowIdW.set(null)
})
function options() {
  let isAvailable = available.get()
  return {
    watch = [available, reason, weaponsHeight, bodyHeight]
    key = "testFlightOptions"
    size = [optionsWidth, FLEX]
    hplace = ALIGN_CENTER
    halign = ALIGN_CENTER
    flow = isAvailable ? FLOW_VERTICAL : FLOW_PARENT_RELATIVE
    padding = isAvailable ? [blockInterval, 0, 0, 0] : 0
    gap = blockInterval
    children = isAvailable ? [weaponGrid.grid, scrollBox({
      size = [optionsWidth, max(1, bodyHeight.get() - weaponsHeight.get() - 2 * blockInterval)]
      contentHeight = rowsHeight
      scrollOffsY
    }, rows)] : mkText(reason.get(), fontNormal, cssColors.commonTextColor, {
      key = "testFlightUnavailableReason"
      hplace = ALIGN_CENTER
      vplace = ALIGN_CENTER
      pos = [0, -0.1 * bodyHeight.get()]
    })
  }
}

let wishlist = @() {
  watch = [canWish, wishlistFull]
  children = !canWish.get() ? null : button({
    id = "testFlightWishlist"
    text = loc("mainmenu/add_to_wishlist")
    margin = 0
    hotkey = "J:LT"
    font = fontNormal
    content = wishlistFull.get() ? @(_sf, _enabled, _color) mkText(loc("mainmenu/add_to_wishlist"),
      fontNormal, cssColors.badTextColor, { vplace = ALIGN_CENTER }) : null
  }, @() sendAction("wishlist"))
}

let slotbar = {
  key = "testFlightSlotbar"
  hplace = ALIGN_CENTER
  vplace = ALIGN_BOTTOM
  margin = [0, 0, cssConst("slotbarOffset"), 0]
  children = @() mkMainSlotbar(TEST_FLIGHT_SLOTBAR_OWNER, { hasShoulderHotkeys = false })
}

return @() {
  watch = [hasSlotbar, bodyHeight]
  size = FLEX
  function onAttach() {
    scrollOffsY.set(0)
    activeRowIdW.set(null)
    if (screen.get().needPadCursor)
      moveCursorToKey("testFlightStart")
  }
  children = [
    hangarBlur
    wndNavFrame({
      title
      width = frameWidth
      height = bodyHeight.get() + headerSize + navBarH
      pos = [px("1@bw"), frameTop]
      navBarH
      hasBlur = false
      onClose = onBack
      closeHotkey = $"^Esc | {JB.B}"
      content = { size = [FLEX, bodyHeight.get()], children = [artwork, options] }
      navLeft = [
        button({ id = "testFlightBack", text = loc("mainmenu/btnBack"), hintKey = JB.B, margin = 0 }, onBack)
        button({ id = "testFlightBuilder", text = loc("mainmenu/btnBuilder"), margin = 0,
          isEnabled = canUseBuilder, canClickDisabled = true, hotkey = "J:Y" }, @() sendAction("builder"))
      ]
      navRight = [wishlist, mkBattleButton({
        key = "testFlightStart"
        text = startText
        isActive = available
        height = cssConst("navBarBattleButtonHeight")
        minWidth = cssConst("navBarBattleButtonMinWidth")
        onClick = @() sendAction("start")
      })]
    })
    hasSlotbar.get() ? slotbar : null
    @() mkGamercardTop({ onBack })
    @() mkGamercardBottom()
  ]
}
