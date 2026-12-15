from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px
from "%rGui/components/wndFrame.nut" import closeButton
from "%rGui/components/blurPanel.nut" import wndBlurPanel
from "%rGui/components/modalWindowsMngr.nut" import addModalWindow, hasModalWindows, isTopModalWindow, removeModalWindow
import "%rGui/components/battleCloseHotkeys.nut" as mkBattleCloseKeys
from "%appGlobals/wndLib/daguiModalState.nut" import hasDaguiModalOverBattle
from "%rGui/help/rwrThreatTypesWnd.nut" import closeRwrThreatTypesWnd
from "%rGui/help/helpParts.nut" import mkHelpPage
import "%rGui/help/pages/controllerPages.nut" as controllerPages
import "%rGui/help/pages/missionPages.nut" as missionPages
from "%appGlobals/help/helpScreenState.nut" import battleHelpId, helpScreen, helpPreview
import "%rGui/chat/battleSquadVoiceChat.nut" as battleSquadVoiceChat
from "eventbus" import eventbus_send
from "math" import min
import "%rGui/components/headerTabs.nut" as headerTabs
import "%rGui/components/filterTabs.nut" as filterTabs
import "%rGui/components/moveCursorToKey.nut" as moveCursorToKey
from "%rGui/ctrlsState.nut" import showConsoleButtons
import "%appGlobals/style/cssColors.nut" as cssColors



let pageBuilders = {
  controlsHelicopter = require("%rGui/help/pages/helicopterPage.nut")
  controlsAircraft = require("%rGui/help/pages/aircraftPage.nut")
  controlsAircraftAam = require("%rGui/help/pages/aircraftAamPage.nut")
  controlsAircraftAtgm = require("%rGui/help/pages/aircraftAtgmPage.nut")
  controlsArachis = require("%rGui/help/pages/arachisPage.nut")
  controlsHuman = require("%rGui/help/pages/humanPage.nut")
  controlsShip = require("%rGui/help/pages/shipPage.nut")
  controlsSubmarine = require("%rGui/help/pages/submarinePage.nut")
  controlsTank = require("%rGui/help/pages/tankPage.nut")
  controlsUcav = require("%rGui/help/pages/ucavPage.nut")
  controlsWarfare2077 = require("%rGui/help/pages/warfare2077Page.nut")
  radarAircraft = require("%rGui/help/pages/radarAircraftPage.nut")
  radarTank = require("%rGui/help/pages/radarTankPage.nut")
  rwrAircraft = require("%rGui/help/pages/rwrPage.nut")
  armAircraft = require("%rGui/help/pages/armPage.nut")
  internalHelp = controllerPages.hotas
  controllerXboxOne = controllerPages.xboxOne
  controllerDualshock = controllerPages.dualshock
  controllerDualsense = controllerPages.dualsense
  controllerKeyboard = require("%rGui/help/pages/keyboardPage.nut")
  missionAirDomination = missionPages.airDomination
  missionAirfieldCapture = missionPages.airfieldCapture
  missionGroundStrikeComplete = missionPages.groundStrike
  missionGroundCapture = missionPages.groundCapture
  missionGroundExtraction = missionPages.groundExtraction
  missionNavalDomination = missionPages.navalDomination
  missionInfCounterattack = missionPages.infCounterattack
  missionInfConfrontation = missionPages.infConfrontation
}

let framePadding = cssConst("framePadding")
let frameTopPadding = cssConst("frameTopPadding")
let headerH = cssConst("frameHeaderHeight")
let subTabsH = cssConst("buttonHeight")
let subTabsPad = px("2@dp")
let frameSize = [min(px("0.99sw"), px("1.7sh")), min(px("@rh"), px("0.588sw"))]

function mkHelpContent(screen, send) {
  let tabs = Computed(@() screen.get()?.tabs ?? const [])
  let viewId = Computed(@() screen.get()?.id)
  let curTabIdx = Computed(@() screen.get()?.curTabIdx ?? 0)
  let curSubTabIdx = Computed(@() screen.get()?.curSubTabIdx ?? 0)
  let subTabs = Computed(@() tabs.get()?[curTabIdx.get()].subTabs ?? const [])
  let page = Computed(@() screen.get()?.page)
  let pageLines = Watched(null)

  function tabsRow() {
    let id = viewId.get()
    return {
      watch = [tabs, viewId]
      children = headerTabs({ tabs = tabs.get().map(@(t, i) { id = $"help_tab_{i}", tabName = t.title }) },
        curTabIdx, @(idx) send(id, "tab", { idx }))
    }
  }

  function subTabsRow() {
    let id = viewId.get()
    let select = @(idx) send(id, "subTab", { idx })
    let items = subTabs.get().map(@(text, idx) { id = $"help_sub_tab_{idx}", text })
    let selectNear = @(dir) select(clamp(curSubTabIdx.get() + dir, 0, items.len() - 1))
    return {
      watch = [subTabs, viewId]
      padding = subTabsPad
      rendObj = items.len() == 0 ? null : ROBJ_SOLID
      color = cssColors.listboxBgColor
      hotkeys = items.len() > 1 ? [["^J:LT", @() selectNear(-1)], ["^J:RT", @() selectNear(1)]] : null
      children = items.len() == 0 ? null : filterTabs({ items }, curSubTabIdx, select)
    }
  }

  let mkSheet = @(width, height) function() {
    let size = [width, height - (subTabs.get().len() > 0 ? subTabsH + 2 * subTabsPad : 0)]
    let build = pageBuilders?[page.get()?.id]
    return {
      watch = [page, subTabs]
      size
      children = build == null ? null : mkHelpPage(page.get(), size, pageLines, build)
    }
  }
  let moveCursorToTab = @() !showConsoleButtons.get() ? null
    : moveCursorToKey(subTabs.get().len() > 0 ? $"help_sub_tab_{curSubTabIdx.get()}" : $"help_tab_{curTabIdx.get()}")
  return { tabsRow, subTabsRow, mkSheet, moveCursorToTab, viewId }
}

const BATTLE_HELP_KEY = "battleHelp"
function sendAction(id, action, params = {}) {
  if (id == null || (battleHelpId.get() != null
      ? hasDaguiModalOverBattle.get() || !isTopModalWindow(BATTLE_HELP_KEY)
      : hasModalWindows.get()))
    return
  eventbus_send("helpScreen.action", { ...params, id, action })
}

let { tabsRow, subTabsRow, mkSheet, moveCursorToTab, viewId } = mkHelpContent(helpScreen, sendAction)

let sheetW = frameSize[0] - 2 * framePadding
let mkHelpScreen = @(closeFn) {
  size = FLEX
  onAttach = moveCursorToTab
  children = [wndBlurPanel, {
    size = frameSize
    hplace = ALIGN_CENTER
    vplace = ALIGN_CENTER
    rendObj = ROBJ_SOLID
    color = cssColors.frameDarkTransparentBgColor
    children = [
      {
        size = [FLEX, 2 * headerH]
        rendObj = ROBJ_SOLID
        color = cssColors.frameHeaderBackgroundColor
        children = [tabsRow, closeButton(closeFn, "")]
      }
      {
        size = FLEX
        padding = [frameTopPadding, framePadding, framePadding, framePadding]
        flow = FLOW_VERTICAL
        children = [subTabsRow, mkSheet(sheetW, frameSize[1] - frameTopPadding - framePadding)]
      }
    ]
  }]
}

function helpScreenComp() {
  let id = viewId.get()
  return mkHelpScreen(@() sendAction(id, "close")).__update({ watch = viewId, onDetach = closeRwrThreatTypesWnd })
}

let battleHelpVoiceChat = battleSquadVoiceChat.__merge({ key = "battleHelpVoiceChat" })

function showBattleHelp(id) {
  if (id == null) {
    closeRwrThreatTypesWnd()
    removeModalWindow(BATTLE_HELP_KEY)
    return
  }

  let closeBattle = @() sendAction(id, "close")
  addModalWindow({
    key = BATTLE_HELP_KEY
    onClick = @() null
    hotkeys = null
    blockControls = true
    onDetach = @() eventbus_send("helpScreen.action", { id, action = "detached" })
    children = [
      mkHelpScreen(closeBattle)
      battleHelpVoiceChat
      mkBattleCloseKeys(closeBattle)
    ]
  })
}

battleHelpId.subscribe(showBattleHelp)

let preview = mkHelpContent(helpPreview, @(id, action, params) eventbus_send("helpPreview.action", { ...params, id, action }))
let mkHelpPreview = @() {
  size = FLEX
  onDetach = closeRwrThreatTypesWnd
  flow = FLOW_VERTICAL
  children = [
    { size = [FLEX, headerH], children = preview.tabsRow }
    preview.subTabsRow
    preview.mkSheet(sheetW, frameSize[1] - frameTopPadding - framePadding - headerH)
  ]
}

return freeze({
  frameSize
  helpScreenComp
  mkHelpPreview
})
