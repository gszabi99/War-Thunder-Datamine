import "%rGui/components/closeBtn.nut" as closeBtn
import "%rGui/control/gui_buttons.nut" as JB
import "%appGlobals/style/cssColors.nut" as cssColors
from "%rGui/mfdWindowState.nut" import mfdView, isMfdWindowOpen, isMfdWindowActive, closeMfdWindow, validateMfdWindow
from "%rGui/planeCockpit/customPageBuilder.nut" import getMfdPageInput, getMfdInputRegions
from "%rGui/utils/cacheDasScriptForView.nut" import getCachedDasScriptByPath
from "%rGui/globals/ui_library.nut" import *

function mkPageButtons(controls, displayIndex, pageWidth, pageHeight, scale, dispatchClick) {
  if (controls == null)
    return null
  let script = getCachedDasScriptByPath(controls.scriptPath)
  if (script == null)
    return null

  let getButtonBound = DasFunction(script, controls.buttonBound)
  let buttons = []
  for (local button = 0; button < controls.buttonCount; button++) {
    let x = getButtonBound(pageWidth, pageHeight, displayIndex, button, 0)
    if (x < 0)
      continue
    let y = getButtonBound(pageWidth, pageHeight, displayIndex, button, 1)
    let width = getButtonBound(pageWidth, pageHeight, displayIndex, button, 2) * scale
    let height = getButtonBound(pageWidth, pageHeight, displayIndex, button, 3) * scale
    buttons.append({
      key = button
      pos = [x * scale, y * scale]
      size = [width, height]
      behavior = Behaviors.Button
      onClick = @(event) dispatchClick(event, x, y)
    })
  }
  return buttons
}

function mkPageInput(view, display, pageWidth, pageHeight, scale) {
  if (display?.isHidden ?? false)
    return null
  let page = getMfdPageInput(display?.customPageName)
  if (page == null)
    return null

  let script = getCachedDasScriptByPath(page.scriptPath)
  if (script == null)
    return null

  let handlePageClick = DasFunction(script, page.props.click)
  let displayIndex = display.displayIndex
  let menuEnabled = page.props?.menuEnabled
  local cursorNavAnchor = null
  let navAnchor = page.props?.navAnchor
  if (navAnchor != null) {
    let getPageNavAnchor = DasFunction(script, navAnchor)
    let fontSize = page.props?.fontSize ?? -1
    let anchorX = getPageNavAnchor(pageWidth, pageHeight, fontSize, false, displayIndex)
    if (anchorX >= 0.0)
      cursorNavAnchor = [anchorX * scale, getPageNavAnchor(pageWidth, pageHeight, fontSize, true, displayIndex) * scale]
  }

  function dispatchClick(event, offsetX = 0.0, offsetY = 0.0) {
    if (event.devId != DEVID_JOYSTICK && (event.devId != DEVID_MOUSE || event.button != 0))
      return
    validateMfdWindow()
    if (!isMfdWindowActive.get() || mfdView.get() != view)
      return

    let target = event.target
    let clickX = offsetX + (event.screenX - target.getScreenPosX()) / scale
    let clickY = offsetY + (event.screenY - target.getScreenPosY()) / scale
    if (menuEnabled != null)
      handlePageClick(clickX, clickY, pageWidth, pageHeight, displayIndex, menuEnabled)
    else
      handlePageClick(clickX, clickY, pageWidth, pageHeight, displayIndex)
  }

  return {
    size = FLEX
    behavior = Behaviors.Button
    skipDirPadNav = cursorNavAnchor == null
    cursorNavAnchor
    onClick = @(event) dispatchClick(event)
    children = mkPageButtons(page.props?.controls, displayIndex, pageWidth, pageHeight, scale, dispatchClick)
  }
}

function mkMfdWindow(view) {
  let bounds = view.bounds
  let width = (bounds[2] - bounds[0]) * view.textureWidth
  let height = (bounds[3] - bounds[1]) * view.textureHeight
  let scale = min(sw(90) / width, sh(90) / height)
  let textureWidth = view.textureWidth * scale
  let textureHeight = view.textureHeight * scale
  let image = Picture(view.textureName)
  let regions = getMfdInputRegions(view).map(function(display) {
    let rect = display.textureArea
    let pageWidth = (rect[2] - rect[0]) * view.textureWidth
    let pageHeight = (rect[3] - rect[1]) * view.textureHeight
    return {
      key = display?.key ?? display.displayIndex
      pos = [(rect[0] - bounds[0]) * textureWidth, (rect[1] - bounds[1]) * textureHeight]
      size = [pageWidth * scale, pageHeight * scale]
      clipChildren = true
      children = [
        {
          pos = [-rect[0] * textureWidth, -rect[1] * textureHeight]
          size = [textureWidth, textureHeight]
          rendObj = ROBJ_IMAGE
          image
        }
        mkPageInput(view, display, pageWidth, pageHeight, scale)
      ]
    }
  })

  return {
    key = "mfdWindow"
    size = FLEX
    zOrder = Layers.Upper
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    rendObj = ROBJ_SOLID
    color = cssColors.shadeBackgroundColor
    stopMouse = true
    stopHotkeys = true
    hotkeys = [["^Esc | J:Start | {0}".subst(JB.B), closeMfdWindow]]
    children = {
      size = [width * scale, height * scale]
      rendObj = ROBJ_SOLID
      color = 0xFF000000
      children = regions.append(closeBtn({ onClick = closeMfdWindow, hotkeys = const [] }))
    }
  }
}

function mfdWindowSession() {
  let view = mfdView.get()
  return {
    watch = [mfdView, isMfdWindowActive]
    size = FLEX
    onAttach = @() gui_scene.setInterval(0.05, validateMfdWindow)
    function onDetach() {
      gui_scene.clearTimer(validateMfdWindow)
      if (mfdView.get() == view)
        closeMfdWindow()
    }
    children = isMfdWindowActive.get() ? mkMfdWindow(view) : null
  }
}

return @() {
  watch = isMfdWindowOpen
  size = FLEX
  children = isMfdWindowOpen.get() ? mfdWindowSession : null
}
