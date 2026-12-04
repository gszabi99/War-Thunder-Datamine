
from "%rGui/globals/ui_library.nut" import *
from "eventbus" import eventbus_send, eventbus_subscribe
from "%appGlobals/wishlist/wishlistScreenState.nut" import addWishView
from "%rGui/dagui/units.nut" import cssConst, objPx, px, roundPx
from "%rGui/components/text.nut" import mkText, textArea, pictureName
from "%rGui/components/tooltip.nut" import showTooltip, hideTooltip
from "%rGui/components/modalWindowsMngr.nut" import hasModalWindows, addModalWindow, removeModalWindow
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%rGui/globalState.nut" import isInFlight
import "%rGui/components/wndNavFrame.nut" as wndNavFrame
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
import "%rGui/components/button.nut" as button
import "%rGui/components/editBox.nut" as editBox
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/style/fontsState.nut" as fontsState
import "%appGlobals/style/cssColors.nut" as cssColors

let font = fontsState.get("normal")
let small = fontsState.get("small")
let medium = fontsState.get("medium")
let frameW = min(sw(100), px("0.7@scrn_tgt"))
let padding = cssConst("framePadding")
let bodyW = frameW - 2 * padding
let gap = cssConst("blockInterval")
let fieldW = bodyW - 2 * gap
let rowGap = px("0.02@sf")
let imageH = min(sh(40), px("294@sf/@pf"))
let imageW = min(roundPx(540.0 / 294 * imageH), px("540@sf/@pf"))
let hintW = min(fieldW, px("0.25@scrn_tgt"))
let hintPad = px("15@sf/@pf")
let border = cssConst("dp")
const BATTLE_WND_KEY = "addWishBattleWnd"
let sendHangarAction = @(p) eventbus_send("addWish.action", p)
let comment = Watched("")
let showRequirement = Watched(false)
local fieldFocused = false

function clearOrClose(close) {
  if (fieldFocused && comment.get() != "")
    comment.set("")
  else
    close()
}

eventbus_subscribe("addWish.back", function(_) {
  if (addWishView.get() != null && !hasModalWindows.get())
    clearOrClose(@() sendHangarAction({ action = "cancel" }))
})
addWishView.subscribe(function(view) {
  fieldFocused = false
  comment.set("")
  showRequirement.set(false)
  if (view == null)
    removeModalWindow(BATTLE_WND_KEY)
})

function mkStat(id, value) {
  let key = $"addWish_{id}"
  let label = $"{loc($"shop/{id}")}{loc("ui/colon")}"
  return {
    key
    margin = [0, 0, 0, rowGap]
    flow = FLOW_HORIZONTAL
    behavior = Behaviors.Button
    skipDirPadNav = true
    onHover = @(on, evt) on ? showTooltip({ key, rect = evt.targetRect, content = loc($"shop/{id}/tooltip") })
      : hideTooltip(key)
    onDetach = @() hideTooltip(key)
    children = [mkText(label, font, cssColors.commonTextColor), mkText(value, font, cssColors.activeTextColor)]
  }
}

function mkCommentField(view) {
  let req = {
    size = [hintW, SIZE_TO_CONTENT]
    rendObj = ROBJ_BOX
    fillColor = cssColors.frameHeaderBackgroundColor
    borderWidth = border
    borderColor = cssColors.frameDarkMenuBorderColor
    padding = hintPad
    children = textArea(loc("wishlist/comment_req", { count = view.maxCommentSize }), small, cssColors.commonTextColor)
  }
  let box = editBox({
    id = "comment"
    maxLen = view.maxCommentSize
    function onFocus() {
      fieldFocused = true
      if (!showConsoleButtons.get())
        showRequirement.set(true)
    }
    onBlur = @() fieldFocused = false
    onHover = @(on) showConsoleButtons.get() ? showRequirement.set(on) : null
  }, comment, @(_, text) comment.set(text))
  let fields = { size = [fieldW, SIZE_TO_CONTENT], flow = FLOW_VERTICAL, gap = 1, padding = [0, 0, px("8@sf/@pf"), 0],
    children = [mkText(loc("wishlist/comment"), font, cssColors.activeTextColor), box] }
  let height = calc_comp_size(fields)[1]
  let hintH = calc_comp_size(req)[1]
  let hintPos = (sw(100) - fieldW) / 2 + bodyW + hintW <= sw(100)
    ? [bodyW, roundPx(height / 1.55 - hintH / 2)]
    : [fieldW - hintW, -hintH]
  let hint = req.__update({ key = "req_comment", pos = hintPos })
  return { size = [fieldW, height], children = [fields, @() { watch = showRequirement,
    children = showRequirement.get() ? hint : null }] }
}

function mkForm(view, sendAction) {
  let close = @() sendAction({ action = "cancel" })
  let content = {
    size = [bodyW, SIZE_TO_CONTENT]
    padding = [1, gap, 0, gap]
    gap = 1
    flow = FLOW_VERTICAL
    halign = ALIGN_CENTER
    children = [
      mkText(view.unitName, medium, cssColors.activeTextColor)
      textArea(view.unitType, font, cssColors.commonTextColor, { halign = ALIGN_CENTER })
      { flow = FLOW_HORIZONTAL, children = [mkStat("age", view.unitAge), mkStat("battle_rating", view.unitRating)] }
      { size = [imageW, imageH], children = [
        { size = [pw(40), ph(40)], rendObj = ROBJ_IMAGE, image = Picture(pictureName(view.countryImage)) }
        { size = [imageW, imageW / 2], vplace = ALIGN_BOTTOM, rendObj = ROBJ_IMAGE,
          image = Picture(pictureName(view.unitImage)) }
      ] }
      mkCommentField(view)
    ]
  }
  let height = cssConst("frameTopPadding") + calc_comp_size(content)[1] + cssConst("frameFooterHeight")
  let submit = @() sendAction({ action = "submit", comment = comment.get() })
  return wndNavFrame({
    title = view.title
    width = frameW
    pos = [(sw(100) - frameW) / 2, objPx("1@centeredWndTopPosUnderLogo", { h = height })]
    onClose = close
    closeHotkey = ""
    navLeft = [button({ id = "btn_cancel", text = loc("msgbox/btn_cancel"), hintKey = JB.B,
      tooltip = @() loc("msgbox/btn_cancel") }, close)]
    navRight = [button({ id = "btn_submit", text = loc("msgbox/btn_add"), hotkey = "J:X", visualStyle = "purchase",
      hasGlance = true }, submit)]
    content
  })
}

function mkWishForm(sendAction) {
  let view = addWishView.get()
  return { watch = addWishView, size = FLEX, children = view == null ? null : mkForm(view, sendAction) }
}

function openBattleWishWnd(openId) {
  
  let sendAction = @(p) hasDaguiModalOverBattle.get() ? null
    : eventbus_send("addWish.battleAction", p.__merge({ openId }))
  addModalWindow({
    key = BATTLE_WND_KEY
    onClick = @() null
    hotkeys = null
    blockControls = true
    onDetach = @() eventbus_send("addWish.battleClosed", { openId })
    children = [
      @() mkWishForm(sendAction)
      mkBattleCloseKeys(@() clearOrClose(@() sendAction({ action = "cancel" })))
    ]
  })
}


eventbus_subscribe("addWish.battleOpen", @(p) isInFlight.get() && addWishView.get() != null
  ? openBattleWishWnd(p.openId) : eventbus_send("addWish.battleClosed", { openId = p?.openId }))

return @() mkWishForm(sendHangarAction)
