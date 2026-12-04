import "%scripts/utils/getNavigationImagesText.nut" as getNavigationImagesText
import "DataBlock" as DataBlock
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/unlocks/unlocksModule.nut" import reqUnlockByClient
from "%scripts/langUtils/language.nut" import isChineseHarmonized
from "%scripts/sqDagui/daguiUtil.nut" import move_mouse_on_child_by_value, move_mouse_on_child
from "%scripts/baseGuiHandlerManagerWT.nut" import loadHandler, canOpenBattleDargModal
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "%scripts/showImage.nut" import viewFullscreenImage
from "%scripts/viewUtils/hangarDof.nut" import needUseHangarDof
from "%sqstd/platform.nut" import platformId
from "string" import format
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
  handlersManager.releaseMainMenuUnlessResearchOpen()
  loadHandler(handlerClass, { backSceneParams = backToMainMenuWithoutChecks() })
}


let Encyclopedia = class (BaseGuiHandlerWT) {
  wndType = handlerType.BASE
  handlerLocId = "mainmenu/btnEncyclopedia"
  shouldBlurSceneBgFn = needUseHangarDof
  sceneBlkName = "%gui/chapterModal.blk"
  menuConfig = null
  curChapter = null

  function initScreen() {
    initEncyclopediaData()
    reqUnlockByClient("view_encyclopedia")

    let blockObj = this.scene.findObject("chapter_include_block")
    if (checkObj(blockObj))
      blockObj.show(true)

    let view = { tabs = [] }
    foreach (idx, chapter in encyclopediaData)
      view.tabs.append({
        id = chapter.id
        tabName =$"#encyclopedia/{chapter.id}"
        navImagesText = getNavigationImagesText(idx, encyclopediaData.len())
      })

    let data = handyman.renderCached("%gui/frameHeaderTabs.tpl", view)
    let chaptersObj = this.scene.findObject("chapter_top_list")
    this.guiScene.replaceContentFromText(chaptersObj, data, data.len(), this)
    chaptersObj.on_select = "onChapterSelect"
    chaptersObj.show(true)
    chaptersObj.setValue(0)
    this.onChapterSelect(chaptersObj)

    let canShowLinkButtons = !isChineseHarmonized() && hasFeature("AllowExternalLink")
    foreach (btn in ["faq", "support", "wiki"])
      showObjById($"button_{btn}", canShowLinkButtons, this.scene)
    move_mouse_on_child_by_value(this.scene.findObject("items_list"))
  }

  function onChapterSelect(obj) {
    if (!checkObj(obj))
      return

    let value = obj.getValue()
    if (!(value in encyclopediaData))
      return

    let objArticles = this.scene.findObject("items_list")
    if (!checkObj(objArticles))
      return

    this.curChapter = encyclopediaData[value]

    let view = { items = [] }
    foreach (idx, article in this.curChapter.articles)
      view.items.append({
        id = article.id
        isSelected = idx == 0
        itemText = (this.curChapter.id == "aircrafts") ? $"#{article.id}_0" : $"#encyclopedia/{article.id}"
      })

    let data = handyman.renderCached("%gui/missions/missionBoxItemsList.tpl", view)

    this.guiScene.replaceContentFromText(objArticles, data, data.len(), this)
    move_mouse_on_child(objArticles, 0)
    objArticles.setValue(0)
    this.onItemSelect(objArticles)
  }

  function onItemSelect(_obj) {
    let list = this.scene.findObject("items_list")
    let index = list.getValue()
    if (!(index in this.curChapter.articles))
      return

    let article = this.curChapter.articles[index]
    let txtDescr = loc($"encyclopedia/{article.id}/desc")
    let objDesc = this.scene.findObject("item_desc")
    objDesc.findObject("item_desc_text").setValue(txtDescr)
    objDesc.findObject("item_name").setValue(loc($"encyclopedia/{article.id}"))

    let objImgDiv = this.scene.findObject("div_before_text")
    local data = ""
    if ("images" in article) {
      let w = article.imgSize[0]
      let h = article.imgSize[1]
      let maxWidth = this.guiScene.calcString("1@rw", null).tointeger()
      let maxHeight = (maxWidth * (h.tofloat() / w)).tointeger()
      let sizeText = (w >= h) ? ["0.333p.p.p.w - 8@imgFramePad", $"{h}/{w}w"] : [$"{w}/{h}h", "0.333p.p.p.w - 8@imgFramePad"]
      foreach (imageName in article.images) {
        let image = $"ui/slides/encyclopedia/{imageName}"
        data = "".concat(
          data,
          format(
            "".concat(
              "imgFrame { img { width:t='%s'; height:t='%s'; max-width:t='%d'; max-height:t='%d'; ",
              "background-image:t='%s'; click_to_resize:t='yes'; ButtonImg {}}} "
            ),
            sizeText[0], sizeText[1], maxWidth, maxHeight, image
          )
        )
      }
    }
    this.guiScene.replaceContentFromText(objImgDiv, data, data.len(), this)
  }

  function onItemDblClick() {}

  onViewImage = @(obj) viewFullscreenImage(obj)
}
register_gui_handler("Encyclopedia", Encyclopedia)

add_event_listener("CloseBattleDargModals", @(_) eventbus_send("encyclopedia.battleClose", {}))

const linkUrls = { faq = "faqURL", support = "supportURL", wiki = "wikiURL" }
eventbus_subscribe("encyclopedia.action", function(p) {
  if (p.action == "open") {
    initEncyclopediaData()
    encyclopedia.set({ chapters = encyclopediaData,
      canShowLinks = !isChineseHarmonized() && hasFeature("AllowExternalLink") })
    reqUnlockByClient("view_encyclopedia")
  }
  else if (p.action in linkUrls)
    openUrl(getCurCircuitOverride(linkUrls[p.action], loc($"url/{p.action}")))
})

return freeze({
  open = open
})
