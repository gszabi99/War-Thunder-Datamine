from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/text.nut" import pictureName
from "%rGui/components/commonBg.nut" import commonBg
from "%rGui/style/screenState.nut" import isInVr
from "%appGlobals/flightMenu/flightMenuScreenState.nut" import flightMenuScreen
from "%rGui/gamercard/gamercard.nut" import mkGamercardTop, mkGamercardBottom
from "eventbus" import eventbus_send
import "%rGui/control/gui_buttons.nut" as JB
import "%rGui/components/menuButton.nut" as menuButton
from "%rGui/ctrlsState.nut" import showConsoleButtons
from "%appGlobals/controls/mousePointerInitialPos.nut" import canSetMousePointerInitialPos



let sendAction = @(action, params = {}) eventbus_send("flightMenuScreen.action", { ...params, action })
let sendBack = @() sendAction("back")
let backHotkeys = freeze([[JB.B, sendBack], ["^Esc | @ID_FLIGHTMENU_SETUP", sendBack]])

let brHeight = cssConst("flightMenuBrHeight")
let bottomBgH = px("sh/3+1")

let buttonsW = Computed(@() flightMenuScreen.get().buttons)
let titleW = Computed(@() flightMenuScreen.get()?.title ?? "")
let focusSeqW = keepref(Computed(@() flightMenuScreen.get().focusSeq))
let buttonXmbNodes = {}

function getButtonXmbNode(id) {
  if (id not in buttonXmbNodes)
    buttonXmbNodes[id] <- XmbNode({})
  return buttonXmbNodes[id]
}

let onHover = @(id) sendAction("hover", { id })

function getFocusButtonId() {
  let { buttons, lastSelectedBtnId = null, defaultBtnId = null } = flightMenuScreen.get()
  let id = lastSelectedBtnId ?? defaultBtnId
  return (buttons.findvalue(@(b) b.id == id) ?? buttons?[0])?.id
}

function restoreFocus(elem = null) {
  let console = showConsoleButtons.get()
  if (!console && (elem == null || !canSetMousePointerInitialPos()))
    return
  let id = getFocusButtonId()
  if (id == null)
    return
  if (console) {
    let xmbNode = buttonXmbNodes?[id]
    if (xmbNode != null)
      gui_scene.setXmbFocus(xmbNode)
  }
  else if (elem != null)
    move_mouse_cursor(elem, false)
}

focusSeqW.subscribe(@(_) restoreFocus())

function mkMenuButton(b) {
  let xmbNode = getButtonXmbNode(b.id)
  function onAttach(elem) {
    if (b.id == getFocusButtonId())
      restoreFocus(elem)
  }
  return menuButton({
    id = b.id
    text = b.text
    margin = [b.brBefore ? brHeight : 0, 0, b.brAfter ? brHeight : 0, 0]
    onHover
    xmbNode
    onAttach
  }, @() sendAction("click", { id = b.id }))
}

let menuButtons = @() {
  watch = buttonsW
  size = const [pw(50), SIZE_TO_CONTENT]
  hplace = ALIGN_CENTER
  vplace = ALIGN_CENTER
  flow = FLOW_VERTICAL
  xmbNode = XmbContainer({ wrap = false })
  children = buttonsW.get().map(mkMenuButton)
}


return @() {
  size = FLEX
  hotkeys = backHotkeys
  children = [
    { size = isInVr ? [px("1@rw"), px("1@rh")] : FLEX, hplace = ALIGN_CENTER, vplace = ALIGN_CENTER,
      rendObj = ROBJ_SOLID, color = 0x90000000 }
    isInVr ? null : {
      size = [px("3sw"), bottomBgH]
      pos = [-px("sw"), px("sh-1@bh") - bottomBgH]
      rendObj = ROBJ_IMAGE
      image = Picture(pictureName("#ui/gameuiskin#optionlist_background_down"))
    }
    {
      key = "flightMenuPanel"
      size = [px("1@rw"), SIZE_TO_CONTENT]
      minHeight = px("50*@scrn_tgt/100.0")
      hplace = ALIGN_CENTER
      vplace = ALIGN_CENTER
      children = commonBg({ image = "#ui/gameuiskin#option_select_odd", repeat = "expand", position = "1, 5" })
        .append({ size = FLEX_H, vplace = ALIGN_CENTER, padding = [px("0.01*@scrn_tgt"), 0], children = menuButtons })
    }
    
    @() mkGamercardTop({ title = titleW, skipDirPadNav = true })
    @() mkGamercardBottom({ skipDirPadNav = true })
  ]
}
