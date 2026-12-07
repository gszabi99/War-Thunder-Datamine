import "DataBlock" as DataBlock
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/unlocks/unlocksModule.nut" import reqUnlockByClient
from "%scripts/langUtils/language.nut" import isChineseHarmonized
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler, canOpenBattleDargModal
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%sqstd/platform.nut" import platformId
from "gameplayBinding" import isInFlight
from "eventbus" import eventbus_subscribe, eventbus_send
from "%scripts/onlineShop/url.nut" import openUrl
from "%appGlobals/curCircuitOverride.nut" import getCurCircuitOverride
from "%appGlobals/encyclopedia/encyclopediaState.nut" import encyclopedia
from "%scripts/mainmenu/backToMainScene.nut" import backToMainMenuWithoutChecks
from "%scripts/dagui_library.nut" import *

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let encyclopediaData = []

let initEncyclopediaData = function() {
  if (encyclopediaData.len() || !hasFeature("Encyclopedia"))
    return

  let blk = DataBlock()
  blk.load("config/encyclopedia.blk")

  let defSize = [blk.getInt("image_width", 10), blk.getInt("image_height", 10)]
  for (local chapterNo = 0; chapterNo < blk.blockCount(); chapterNo++) {
    let blkChapter = blk.getBlock(chapterNo)
    let name = blkChapter.getBlockName()

    if (isChineseHarmonized() && name == "history")
      continue

    let chapterDesc = {}
    chapterDesc.id <- name
    chapterDesc.articles <- []
    for (local articleNo = 0; articleNo < blkChapter.blockCount(); articleNo++) {
      let blkArticle = blkChapter.getBlock(articleNo)
      let showPlatform = blkArticle.getStr("showPlatform", "")
      let hidePlatform = blkArticle.getStr("hidePlatform", "")

      if ((showPlatform.len() > 0 && showPlatform != platformId)
          || hidePlatform == platformId)
        continue

      let articleDesc = {}
      articleDesc.id <- blkArticle.getBlockName()
      articleDesc.haveHint <- blkArticle.getBool("haveHint", false)

      if (blkArticle?.images != null) {
        let imgList = blkArticle.images.getAllByName("image")
        if (imgList.len() > 0) {
          articleDesc.images <- imgList
          articleDesc.imgSize <- [blkArticle.getInt("image_width", defSize[0]),
                                  blkArticle.getInt("image_height", defSize[1])]
        }
      }
      chapterDesc.articles.append(articleDesc)
    }
    encyclopediaData.append(chapterDesc)
  }
}


let open = function() {
  initEncyclopediaData()

  if (encyclopediaData.len() == 0)
    return

  if (isInFlight())
    return canOpenBattleDargModal() ? eventbus_send("encyclopedia.battleOpen", {}) : null

  let handlerClass = get_gui_handler("Encyclopedia")
  if (handlersManager.getActiveBaseHandler()?.getclass() == handlerClass)
    return
  reqUnlockByClient("view_encyclopedia")
  handlersManager.releaseMainMenuUnlessResearchOpen()
  loadHandler(handlerClass, { backSceneParams = backToMainMenuWithoutChecks() })
}

function publishEncyclopedia() {
  initEncyclopediaData()
  encyclopedia.set({ chapters = encyclopediaData,
    canShowLinks = !isChineseHarmonized() && hasFeature("AllowExternalLink") })
}

let Encyclopedia = class (BaseGuiHandlerWT) {
  wndType = handlerType.BASE
  handlerLocId = "mainmenu/btnEncyclopedia"
  shouldBlurSceneBgFn = needUseHangarDof
  sceneBlkName = "%gui/wndLib/dargModalWithGamercard.blk"
  needVoiceChat = false
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "encyclopedia" }]
  initScreen = @() publishEncyclopedia()
}
register_gui_handler("Encyclopedia", Encyclopedia)

add_event_listener("CloseBattleDargModals", @(_) eventbus_send("encyclopedia.battleClose", {}))

const linkUrls = { faq = "faqURL", support = "supportURL", wiki = "wikiURL" }
eventbus_subscribe("encyclopedia.action", function(p) {
  if (p.action == "open") {
    publishEncyclopedia()
    reqUnlockByClient("view_encyclopedia")
  }
  else if (p.action == "close")
    handlersManager.findHandlerClassInScene(Encyclopedia)?.goBack()
  else if (p.action in linkUrls)
    openUrl(getCurCircuitOverride(linkUrls[p.action], loc($"url/{p.action}")))
})

return freeze({
  open = open
})
