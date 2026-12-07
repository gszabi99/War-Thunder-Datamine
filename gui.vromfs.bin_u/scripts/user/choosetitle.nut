import "%sqstd/math.nut" as stdMath
from "%scripts/viewUtils/daguiFonts.nut" import getStringWidthPx
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/dargScreenBridge.nut" import subscribeScreenActions, whenNoModals
from "%appGlobals/user/titlePickerState.nut" import titlePickerView, selectedTitleInfo
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/unlocks/favoriteUnlocks.nut" import isUnlockFav, toggleUnlockFav
from "%scripts/unlocks/unlocksModule.nut" import isUnlockVisible
from "%scripts/unlocks/unlocksCache.nut" import getAllUnlocksWithBlkOrder
from "%scripts/tasker.nut" import addTask
from "%scripts/myStats.nut" import getTitles, getStats, clearStats
from "math" import ceil
from "%sqstd/string.nut" import utf8ToLower
from "%scripts/dagui_natives.nut" import select_current_title
from "%scripts/dagui_library.nut" import *
from "%scripts/seen/seenIds.nut" import SEEN

let seenTitles = require("%scripts/seen/seenList.nut").get(SEEN.TITLES)
let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

let ChooseTitle = class (BaseGuiHandlerWT) {
  wndType      = handlerType.MODAL
  sceneBlkName = "%gui/wndLib/emptySceneWithDarg.blk"
  needVoiceChat = false
  getWidgetsList = @() [{ widgetId = DargWidgets.SCREEN, screen = "chooseTitle" }]

  curTitle = ""
  titles = null
  onCompleteFunc = null

  static function open(params) {
    if (!isInMenu.get() || !getStats())
      return

    handlersManager.loadHandler(get_gui_handler("ChooseTitle"), params)
  }

  function initScreen() {
    let ownTitles = getTitles()
    if (this.curTitle == "")
      this.curTitle = getStats().title
    let hasUnseen = seenTitles.getNewCount() > 0
    let titlesData = getAllUnlocksWithBlkOrder()
      .filter(@(u) u?.type == "title" && isUnlockVisible(u))
      .map(function(u) {
        let name = u.id
        let text = loc($"title/{name}")
        let isOwn = ownTitles.contains(name)
        return { name, text, isOwn,
          isUnseen = isOwn && hasUnseen && seenTitles.isNew(name),
          tooltipId = getTooltipType("UNLOCK_SHORT").getTooltipId(name) }
      })

    local titleWidth = getStringWidthPx(titlesData.map(@(t) t.text), "fontNormal", this.guiScene)
    if (hasUnseen)
      titleWidth += to_pixels("1@newWidgetIconHeight + 1@blockInterval")
    titleWidth = max(titleWidth + 2 * to_pixels("@buttonTextPadding"), to_pixels("1@buttonWidth"))
    let titleHeight = to_pixels("1@buttonHeight")
    let gRatioColumns = stdMath.calc_golden_ratio_columns(titlesData.len(),
      titleWidth / max(titleHeight, 1))
    let maxColumns = max((to_pixels("1@rw - 1@scrollBarSize") / titleWidth).tointeger(), 1)
    let columns = clamp(gRatioColumns, min(3, maxColumns), maxColumns)

    titlesData.sortby(@(t) utf8ToLower(t.text))
    this.titles = []
    let rows = ceil(titlesData.len().tofloat() / columns).tointeger()
    for (local i = 0; i < rows; i++)
      for (local j = i; j < titlesData.len(); j += rows)
        this.titles.append(titlesData[j])
    let current = this.curTitle
    let currentIdx = this.titles.findindex(@(t) t.name == current) ?? -1
    this.selectTitle(max(0, currentIdx), false)
    titlePickerView.set({ items = this.titles, titleWidth, columns, currentIdx })
  }

  function selectTitle(idx, markSeen = true) {
    let item = this.titles?[idx]
    if (markSeen && item != null && idx != selectedTitleInfo.get()?.idx)
      this.guiScene.playSound("choose")
    if (markSeen && (item?.isOwn ?? false))
      seenTitles.markSeen(item.name)
    selectedTitleInfo.set(item == null ? null : { idx, isOwn = item.isOwn, isFavorite = !item.isOwn && isUnlockFav(item.name) })
  }

  function activateTitle(idx) {
    let item = this.titles?[idx]
    if (item == null)
      return
    if (item.isOwn)
      return this.setTitleAndGoBack(item.name)
    toggleUnlockFav(item.name)
    this.selectTitle(idx)
  }

  function setTitleAndGoBack(titleName) {
    if (!titleName || titleName == this.curTitle)
      return this.goBack()

    if (this.onCompleteFunc) {
      this.onCompleteFunc(titleName)
      this.goBack()
      return
    }

    addTask(
      select_current_title(titleName),
      {
        showProgressBox = true
        progressBoxText = loc("charServer/checking")
      },
      function() {
        clearStats()
        getStats()
      })

    this.goBack()
  }

  function onDestroy() {
    titlePickerView.set(null)
    selectedTitleInfo.set(null)
  }

  afterModalDestroy = @() seenTitles.markSeen()
}
register_gui_handler("ChooseTitle", ChooseTitle)

subscribeScreenActions("chooseTitle.action", ChooseTitle, {
  close = @(h, _) h.goBack()
  select = @(h, p) h.selectTitle(p.idx)
  activate = @(h, p) h.activateTitle(p.idx)
  clear = @(h, _) h.setTitleAndGoBack("")
}.map(whenNoModals))

return freeze({ ChooseTitle })
