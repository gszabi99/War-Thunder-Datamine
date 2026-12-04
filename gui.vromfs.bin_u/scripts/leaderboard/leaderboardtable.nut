import "%scripts/time.nut" as time
import "%sqstd/math.nut" as stdMath
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/options/consoleMode.nut" import showConsoleButtons
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/contacts/customNicknames.nut" import getCustomNick
from "%scripts/contacts/contactsListState.nut" import getContactByName
from "%scripts/contacts/contactsInfo.nut" import getPlayerFullName, colorizeWhitePsnIcon
from "%sqstd/string.nut" import cutPrefix
from "%scripts/dagui_library.nut" import *
from "%scripts/utils_sa.nut" import buildTableRow

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")

function getCustomSelfStatsTooltip(category, customSelfStats) {
  if (category.id == "EVENT_SCORE_RATING" || category.id == "EVENT_SCORE_RATING_X10000") {
    let bestStats = (customSelfStats?["$sessions"] ?? [])
      .filter(@(s) (s?.stats.score_rating ?? 0) > 0)
      .sortby(@(a) -a.stats.score_rating)

    if (bestStats.len() == 0)
      return ""

    let bestStatsStrArr = []
    bestStats.each(@(s) bestStatsStrArr.append(" ".concat(
      $"{stdMath.round_by_value(s.stats.score_rating, 0.1)}",
      "=",
      $"({s.stats?.ext1 ?? 0} + 0.2 x {s.stats?.ext2 ?? 0})",
      "/",
      $"{time.buidPartialTimeStr((s.stats?.missiontime ?? 0) * 0.001)}"
    )))

    return $"{loc("results_best")}{loc("ui/colon")}\n{"\n".join(bestStatsStrArr)}"
  }

  let { field } = category
  local bestStats = (customSelfStats?["$sessions"] ?? [])
    .map(@(s) s?.stats[field] ?? 0).filter(@(stat) stat > 0).sort().reverse()

  if (bestStats.len() == 0)
    return ""

  bestStats = bestStats.map(@(value) category.lbDataType.getShortTextByValue(value))
  return $"{loc("results_best")}{loc("ui/colon")}\n{"\n".join(bestStats)}"
}


let getLbHeaderView = @(p) p.lbPresets.filter(@(category) p.lbModel.checkLbRowVisibility(category, p.lbParams))
  .map(@(category) { id = category.id, image = category.headerImage, tooltip = category.headerTooltip,
    active = p.lbCategory == category })


function getLbRowView(row, selfPos, p) {
  let { lbModel, lbPresets, lbParams, lbCategory, isClanLb } = p
  let { bePromoted = null, beDemoted = null } = row
  let needAddClanTag = row?.needAddClanTag ?? false
  let clanTag = row?.clanTag ?? ""
  let name = row?.name ?? ""
  let playerName = getCustomNick(getContactByName(name)) ?? (isClanLb ? name : getPlayerName(name))
  let isMainPlayer = selfPos == row.pos && row.pos >= 0
  let customSelfStats = isMainPlayer ? lbParams?.customSelfStats : null
  let cells = lbPresets.filter(@(category) lbModel.checkLbRowVisibility(category, lbParams)).map(function(category) {
    let cell = category.getItemCell(category.field in row ? row[category.field] : 0, row)
    cell.active <- lbCategory == category
    if (customSelfStats != null) {
      let customTooltip = getCustomSelfStatsTooltip(category, customSelfStats)
      cell.tooltip <- cell?.tooltip == null ? customTooltip : $"{cell.tooltip}\n\n{customTooltip}"
      cell.text = $"{cell.text} ┋"
    }
    return cell
  })
  return {
    posText = row.pos >= 0 ? (row.pos + 1).tostring() : loc("leaderboards/notAvailable")
    trend = bePromoted ? 1 : beDemoted ? -1 : 0
    name = needAddClanTag ? getPlayerFullName(playerName, clanTag) : playerName
    clanId = needAddClanTag && clanTag == "" ? (row?.clanId ?? "") : ""
    isMainPlayer
    cells
  }
}

let LeaderboardTable = class (BaseGuiHandlerWT) {
  wndType = handlerType.CUSTOM
  sceneBlkName = null
  sceneTplName = "%gui/leaderboard/leaderboardTable.tpl"

  isLastPage = false
  lbParams   = null
  lbModel    = null
  lbPresets  = null
  lbCategory = null
  isClanLb   = false
  rowsInPage = 0

  lastHoveredDataIdx = -1

  onCategoryCb = null
  onRowSelectCb = null
  onRowHoverCb = null
  onRowDblClickCb = null
  onRowRClickCb = null

  static function create(config) {
    return handlersManager.loadHandler(get_gui_handler("LeaderboardTable"), config)
  }

  function getSceneTplView() {
    return {}
  }

  function updateParams(curModel, curPresets, curCategory, curParams, isCurClanLb = false) {
    this.lbModel = curModel
    this.lbPresets = curPresets
    this.lbCategory = curCategory
    this.lbParams = curParams
    this.isClanLb = isCurClanLb
  }

  function showLoadingAnimation() {
    showObjById("wait_animation", true, this.scene)
    showObjById("no_leaderboads_text", false, this.scene)
    showObjById("lb_table", false, this.scene)
  }

  function fillTable(lbRows, selfRow, selfPos, hasHeader, hasTable) {
    local data = ""
    if (hasHeader) {
      let headerRow = [
        { text = "#multiplayer/place", width = "0.1@sf" }
        { text = this.isClanLb ? "#clan/clan_name" : "#multiplayer/name",
          tdalign = "center", width = this.isClanLb ? 0 : "0.12@sf" }
        ...getLbHeaderView(this.getViewParams()).map(@(h) { id = h.id, image = h.image, tooltip = h.tooltip,
          needText = false, active = h.active, callback = "onCategory" })
      ]
      data = "".concat(data, buildTableRow("row_header", headerRow, null, "isShortLeaderBoardHeader:t='yes'"))
    }

    this.isLastPage = false
    if (hasTable) {
      local rowIdx = 0
      foreach (row in lbRows)
        data = "".concat(data, this.getTableRowMarkup(row, rowIdx++, selfPos))

      if (rowIdx < this.rowsInPage) {
        for (local i = rowIdx; i < this.rowsInPage; i++)
          data = "".concat(data, buildTableRow($"row_{i}", [], i % 2 == 0, "inactive:t='yes';"))
        this.isLastPage = true
      }

      data = "".concat(data, this.generateSelfRow(selfRow))
    }

    let lbTable = this.scene.findObject("lb_table")
    this.guiScene.replaceContentFromText(lbTable, data, data.len(), this)

    if (hasTable)
      this.onRowSelect(lbTable)

    showObjById("wait_animation", !hasHeader && !hasTable, this.scene)
    showObjById("no_leaderboads_text", hasHeader && !hasTable, this.scene)
    showObjById("lb_table", hasHeader && hasTable, this.scene)
  }

  getViewParams = @() { lbModel = this.lbModel, lbPresets = this.lbPresets, lbParams = this.lbParams,
    lbCategory = this.lbCategory, isClanLb = this.isClanLb }

  function getImageParams(trend) {
    if (trend == 0)
      return {}

    let rotation = trend > 0 ? 0 : 180
    let color = trend > 0 ? "@goodTextColor" : "@badTextColor"
    let tooltipText = trend > 0 ? loc("leaderboard/bePromoted/tooltip")
      : loc("leaderboard/beDemoted/tooltip")
    return {
      image = "#ui/gameuiskin#spinnerListBox_arrow_up.svg"
      imageType = "tdiv"
      imageRawParams = " ".concat(@"left:t='-w';
        size:t='1@cIco, 1@cIco';
        background-svg-size:t='1@cIco, 1@cIco';"
        $"rotation:t='{rotation}'; background-color:t='{color}'; tooltip:t='{tooltipText}';")
    }
  }

  function getTableRowMarkup(row, rowIdx, selfPos) {
    let { posText, trend, name, clanId, isMainPlayer, cells } = getLbRowView(row, selfPos, this.getViewParams())
    let rawParam = trend > 0 ? "background-color:t='#00031803'"
      : trend < 0 ? "background-color:t='#00190705'"
      : ""
    let rowData = [
      { text = posText, rawParam }.__update(this.getImageParams(trend))
      {
        id = "name"
        tdalign = "left"
        textType = "textareaNoTab"
        text = colorizeWhitePsnIcon(name)
        rawParam
      }
    ]
    foreach (itemCell in cells) {
      if (rawParam != "")
        itemCell.rawParam <- itemCell?.rawParam == null ? rawParam
          : "; ".concat(itemCell.rawParam, rawParam)
      rowData.append(itemCell)
    }
    let rowParamsText = $"clanId:t='{clanId}';{isMainPlayer ? "mainPlayer:t='yes';" : ""}"
    return buildTableRow($"row_{rowIdx}", rowData, rowIdx % 2 == 0, rowParamsText)
  }

  function generateSelfRow(selfRow) {
    if (!selfRow || selfRow.len() <= 0)
      return ""

    let emptyRow = buildTableRow($"row_{this.rowsInPage}", ["..."], null,
      "inactive:t='yes'; commonTextColor:t='yes'; style:t='height:0.7@leaderboardTrHeight;'; ")

    return "".concat(emptyRow, this.getTableRowMarkup(selfRow[0], this.rowsInPage + 1, selfRow[0].pos))
  }

  function onRowSelect(obj) {
    if (showConsoleButtons.get())
      return
    if (!checkObj(obj))
      return

    let dataIdx = obj.getValue() - 1 
    this.onRowSelectCb?(dataIdx)
  }

  function onRowHover(obj) {
    if (!showConsoleButtons.get())
      return
    if (!checkObj(obj))
      return

    let isHover = obj.isHovered()
    let dataIdx = to_integer_safe(cutPrefix(obj.id, "row_", ""), -1, false)
    if (isHover == (dataIdx == this.lastHoveredDataIdx))
     return

    this.lastHoveredDataIdx = isHover ? dataIdx : -1
    this.onRowHoverCb?(this.lastHoveredDataIdx)
  }

  function onRowDblClick() {
    if (this.onRowDblClickCb)
      this.onRowDblClickCb()
  }

  function onRowRClick() {
    if (this.onRowRClickCb)
      this.onRowRClickCb()
  }

  function onCategory(obj) {
    if (this.onCategoryCb)
      this.onCategoryCb(obj)
  }
}
register_gui_handler("LeaderboardTable", LeaderboardTable)

return freeze({ LeaderboardTable, getLbHeaderView, getLbRowView })
