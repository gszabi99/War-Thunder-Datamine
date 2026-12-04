import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/viewUtils/layeredIcon.nut" import LayersIcon
from "%scripts/unit/unitClassType.nut" import processUnitTypeArray
from "%scripts/ranks.nut" import maxCountryRank
from "dagor.math" import Point2
from "%scripts/dagui_library.nut" import *

let { BaseItem } = require("%scripts/items/itemsClasses/itemsBase.nut")


let ModificationBase = class (BaseItem) {
  modsList = null
  unitTypes = null
  countries = null
  rankRange = null

  shouldAlwaysShowRank = false

  constructor(blk, invBlk = null, slotData = null) {
    BaseItem.constructor.call(this, blk, invBlk, slotData)

    let conditionsBlk = this.getConditionsBlk(blk)
    if (u.isDataBlock(conditionsBlk))
      this.initConditions(conditionsBlk)
  }

  getConditionsBlk = @(_configBlk) null

  function initConditions(conditionsBlk) {
    if ("mod" in conditionsBlk)
      this.modsList = conditionsBlk.getAllByName("mod")
    if ("unitType" in conditionsBlk)
      this.unitTypes = conditionsBlk.getAllByName("unitType")
    if ("country" in conditionsBlk)
      this.countries = conditionsBlk.getAllByName("country")

    let minRank = conditionsBlk?.minRank
    let maxRank = conditionsBlk?.maxRank
    if (this.shouldAlwaysShowRank || minRank || maxRank)
      this.rankRange = Point2(minRank ?? 1, maxRank ?? maxCountryRank.get())
  }

  getDescriptionIntroArray = @() null
  getDescriptionOutroArray = @() null

  function getDescription() {
    let textParts = [BaseItem.getDescription.call(this)]

    let intro = this.getDescriptionIntroArray()
    if (intro)
      textParts.extend(intro)

    let expireText = this.getCurExpireTimeText()
    if (expireText != "")
      textParts.append(expireText)

    if (this.modsList) {
      let locMods = this.modsList.map(function(mod) {
          local res = loc($"modification/{mod}/short", "")
          if (!res.len())
            res = loc($"modification/{mod}")
          return res
        })
      textParts.append("".concat(loc("multiAward/type/modification"), loc("ui/colon"),
          colorize("activeTextColor", ", ".join(locMods, true))))
    }

    if (this.countries) {
      let locCountries = this.countries.map(@(country) loc($"unlockTag/{country}"))
      textParts.append("".concat(loc("trophy/unlockables_names/country"), loc("ui/colon"),
          colorize("activeTextColor", ", ".join(locCountries, true))))
    }
    if (this.unitTypes) {
      let processedUnitTypes = processUnitTypeArray(this.unitTypes)
      let locUnitTypes = processedUnitTypes.map(@(unitType) loc($"mainmenu/type_{unitType}"))
      textParts.append("".concat(loc("mainmenu/btnUnits"), loc("ui/colon"),
          colorize("activeTextColor", ", ".join(locUnitTypes, true))))
    }

    let rankText = this.getRankText()
    if (rankText.len())
      textParts.append("".concat(loc("sm_rank"), loc("ui/colon"), colorize("activeTextColor", rankText)))

    let outro = this.getDescriptionOutroArray()
    if (outro)
      textParts.extend(outro)

    return "\n".join(textParts, true)
  }

  function getRankText() {
    if (!this.rankRange)
      return ""
    let minText = get_roman_numeral(this.rankRange.x)
    return this.rankRange.x == this.rankRange.y ? minText
      : $"{minText}-{get_roman_numeral(this.rankRange.y)}"
  }

  getIcon = @(_addItemName = true) "".concat(
    LayersIcon.genDataFromLayer(this.getIconBgLayer()),
    LayersIcon.genDataFromLayer(this.getIconMainLayer()),
    LayersIcon.genDataFromLayer(this.getIconRankLayer()))

  getIconBgLayer = @() LayersIcon.findLayerCfg("mod_upgrade_bg")
  getIconMainLayer = @() null

  getIconRankLayer = function() {
    if (!this.rankRange)
      return null

    let res = LayersIcon.findLayerCfg("mod_upgrade_rank")
    if (res)
      res.img = $"#ui/gameuiskin#item_rank_{clamp(this.rankRange.y, 1, 6)}"
    return res
  }
}

return ModificationBase