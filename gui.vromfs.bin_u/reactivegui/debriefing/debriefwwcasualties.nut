from "%rGui/globals/ui_library.nut" import *
from "%rGui/components/text.nut" import mkIconPicture, fitTextArea, textArea, LINE_SPACING
from "%rGui/components/tooltip.nut" import hoverHint
from "%rGui/components/tooltipCard.nut" import showTooltipCard, hideTooltipCard
from "%rGui/dagui/units.nut" import px, roundPx
import "%appGlobals/style/cssColors.nut" as cssColors
import "%rGui/style/cssColor.nut" as cssColor
import "%rGui/style/fontsState.nut" as fontsState

let normalFont = fontsState.get("normal")
let mediumFont = fontsState.get("medium")
let tinyFont = fontsState.get("tiny")
let gap = px("1@debrPad")
let unitIconSize = px("1@tableIcoSize")
let unitLineHeight = calc_str_box("0", { font = normalFont })[1] + LINE_SPACING
let unitTextOffset = max(0, unitIconSize - unitLineHeight) % 2
let unitIconOffset = max(0, unitLineHeight - unitIconSize) % 2
let armySize = px("1@wwArmyIco")
let flagSize = [px("1@smallCountyIconWidth"), px("0.66@smallCountyIconWidth")]
let titleHeight = px("1@wwSmallCountryFlagHeight")
let armyLineHeight = px("1@mIco")
let armyIconSize = px("0.7@wwArmyIco")
let armyIconPos = roundPx(0.5 * (armySize - armyIconSize))
let armyTop = px("0.005@scrn_tgt")
let itemGap = px("1@blockInterval")
let nameIndent = px("3@dp")
let separator = px("1@debrSepWidth")
let columnTitles = const ["debriefing/ww_engaged", "debriefing/ww_casualties", "debriefing/ww_left"]
let scrollBehaviors = const [Behaviors.WheelScroll, Behaviors.JoystickScroll, Behaviors.Pannable]
let weaponIcons = const [
  ["hasBomb", "#ui/gameuiskin#weap_bomb.svg"],
  ["hasRocket", "#ui/gameuiskin#weap_missile.svg"],
  ["hasTorpedo", "#ui/gameuiskin#weap_torpedo.svg"],
  ["hasAdditionalGuns", "#ui/gameuiskin#weap_pod.svg"]
]

let textColor = cssColors.commonTextColor
let caption = @(text, font) fitTextArea(text, font, textColor)
let optionalCaption = @(text, font) (text ?? "") == "" ? null : caption(text, font)
let picture = @(image, w, h, color = 0xFFFFFFFF) (image ?? "") == "" ? null : {
  size = [w, h]
  rendObj = ROBJ_IMAGE
  image = mkIconPicture(image, w, h)
  color
  keepAspect = KEEP_ASPECT_FIT
}

function armyRow(army, flow, font, small) {
  let badge = {
    size = armySize
    halign = ALIGN_CENTER
    valign = ALIGN_CENTER
    children = [
      picture("#ui/gameuiskin#ww_army", armySize, armySize, army.color)
      picture(army.unitIcon, armyIconSize, armyIconSize, 0xFF000000)
        ?.__update({ hplace = ALIGN_LEFT, vplace = ALIGN_TOP, pos = [armyIconPos, armyIconPos] })
    ]
  }
  let tag = optionalCaption(army.clanTag, font)?.__update({ vplace = ALIGN_CENTER })
  return {
    flow = FLOW_VERTICAL
    halign = flow
    children = [
      {
        size = [SIZE_TO_CONTENT, armyLineHeight]
        margin = [armyTop, 0, 0, 0]
        flow = FLOW_HORIZONTAL
        children = flow == ALIGN_RIGHT ? [tag, badge] : [badge, tag]
      }
      optionalCaption(army.armyStateText, small)
    ]
  }
}

function unitLabel(unit, font, key) {
  if (!unit.isShow)
    return null
  let { tooltipId = "", weapon = "", icon = null } = unit
  let colorName = $"{unit?.shopItemType}Color"
  let unitName = (unit?.showType ?? false) ? unit.unitType : unit.name
  let count = (unit?.isShowTotalCount ?? false) ? unit?.count : unit?.activeCount
  let weaponW = px("0.375@tableIcoSize")
  let weapons = (unit?.hasPresetWeapon ?? false) ? {
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [unit?.presetCount == null ? null : caption("(", font)]
      .extend(weaponIcons.map(@([field, image]) unit?[field] ? picture(image, weaponW, unitIconSize) : null))
      .append(unit?.presetCount == null ? null : caption($"{unit.presetCount})", font))
  }.__update(hoverHint($"{key}_weapons", weapon)) : null
  let hasUnitCard = tooltipId != ""
  let card = hasUnitCard ? {
    key
    behavior = Behaviors.Button
    skipDirPadNav = true
    function onHover(on) {
      if (!on)
        return hideTooltipCard(key)
      let rect = gui_scene.getCompAABBbyKey(key)
      if (rect != null)
        showTooltipCard(key, tooltipId, rect)
    }
    onDetach = @() hideTooltipCard(key)
  } : {}
  return {
    size = FLEX_H
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    padding = [0, 0, 0, nameIndent]
    clipChildren = true
    children = [
      { size = [unit?.columnCountWidth ?? 0, SIZE_TO_CONTENT], pos = [0, unitTextOffset], children = count == null ? null : caption(count.tostring(), font) }
      picture(icon, unitIconSize, unitIconSize, colorName in cssColors ? cssColor(colorName) : 0xFFFFFFFF)
        ?.__update({ pos = [0, unitIconOffset], margin = [0, 0, 0, 2 * itemGap] })
      fitTextArea($"{unitName} ", font, (unit?.isControlledByAI ?? false) ? cssColors.disabledTextColor : textColor,
        const { preformatted = FMT_NO_WRAP, textOverflow = TOVERFLOW_ELLIPSIS }).__update({ pos = [0, unitTextOffset], margin = [0, 0, 0, itemGap] })
      weapons
    ]
  }.__update(card)
}

function cell(text, tooltip, font, key, offsetY) {
  let label = textArea(text, font, textColor, const { halign = ALIGN_CENTER })
  label.padding = [1, label.padding[3].tointeger()]
  return {
    size = [flex(1), SIZE_TO_CONTENT]
    pos = [0, offsetY]
    children = label
  }.__update(hoverHint(key, tooltip))
}

let tableRow = @(label, values, font, key, offsetY = 0) {
  size = FLEX_H
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [{ size = [flex(2), SIZE_TO_CONTENT], children = label }]
    .extend(values.map(@(value, column) cell(value.col, value?.tooltip, font, $"{key}_{column}", offsetY)))
}

function teamsPanel(team, index, font) {
  let key = $"debriefWwTeam{index}"
  let { unitTypes, units } = team.statistics
  return {
    key
    size = FLEX_H
    padding = gap
    flow = FLOW_VERTICAL
    gap = unitIconSize
    children = [
      tableRow(null, columnTitles.map(@(title) { col = loc(title) }), font, $"{key}_head")
      { size = FLEX_H, flow = FLOW_VERTICAL,
        children = unitTypes.map(@(item, i) tableRow(
          textArea(item.name.startswith("#") ? loc(item.name.slice(1)) : item.name, font, textColor),
          item.row, font, $"{key}_totals{i}")) }
      { size = FLEX_H, flow = FLOW_VERTICAL,
        children = units.map(@(item, i) tableRow(
          unitLabel(item.unitString, font, $"{key}_unit{i}"),
          item.row, font, $"{key}_count{i}", unitTextOffset)) }
    ]
  }
}

let armyColumn = @(team, font, small) {
  size = FLEX_H
  flow = FLOW_VERTICAL
  halign = team.invert ? ALIGN_RIGHT : ALIGN_LEFT
  children = [picture(team.countryIcon, flagSize[0], flagSize[1])?.__update({ keepAspect = KEEP_ASPECT_NONE })]
    .extend(team.armies.map(@(army) armyRow(army, team.invert ? ALIGN_RIGHT : ALIGN_LEFT, font, small)))
}

function mkDebriefWwCasualties(viewW) {
  let headerSeparator = { size = [flex(), separator], vplace = ALIGN_BOTTOM, pos = [0, separator - separator / 2], margin = [0, gap],
    rendObj = ROBJ_SOLID, color = cssColors.debrSepColor }
  let teamSeparator = { size = [separator, flex()], hplace = ALIGN_CENTER, pos = [separator % 2, 0], margin = [gap, 0],
    rendObj = ROBJ_SOLID, color = cssColors.debrSepColor }
  let ignored = fitTextArea(loc("worldwar/operation_complete_battle_results_ignored"), normalFont,
    cssColors.userlogColoredText, { maxWidth = px("1@rw-120@sf/@pf_outdated"), halign = ALIGN_CENTER })
      .__update({ pos = [0, titleHeight] })
  return function() {
    let view = viewW.get()
    return {
      watch = viewW
      size = FLEX
      flow = FLOW_VERTICAL
      children = view == null ? null : [
        {
          size = FLEX_H
          children = [
            { size = FLEX_H, padding = gap, flow = FLOW_HORIZONTAL,
              children = view.teamBlock.map(@(team) armyColumn(team, mediumFont, tinyFont)) }
            { size = [flex(), titleHeight], pos = [0, gap], halign = ALIGN_CENTER,
              children = [
                fitTextArea(view.resultText, mediumFont, textColor).__update({ vplace = ALIGN_CENTER })
                view.isBattleResultsIgnored ? ignored : null
              ] }
            headerSeparator
          ]
        }
        {
          size = FLEX
          behavior = scrollBehaviors
          clipChildren = true
          children = {
            size = FLEX_H
            minHeight = ph(100)
            children = [
              { size = FLEX_H, flow = FLOW_HORIZONTAL,
                children = view.teamBlock.map(@(team, i) teamsPanel(team, i, normalFont)) }
              teamSeparator
            ]
          }
        }
      ]
    }
  }
}

return { mkDebriefWwCasualties }
