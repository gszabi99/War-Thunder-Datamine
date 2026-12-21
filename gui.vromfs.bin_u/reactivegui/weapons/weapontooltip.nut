import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColorTable.nut" as cssColorTable
import "%rGui/components/spinner.nut" as mkSpinner
from "%appGlobals/style/cssColors.nut" import activeTextColor, commonTextColor, minorTextColor,
  weaponCardBackgroundColor, frameHeaderBackgroundColor, frameDarkMenuBorderColor, oldPrice, modBorderColor,
  modalInfoLinkColor, weaponPresetColor, warningTextColor
from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import px, cssConst
from "%rGui/components/text.nut" import pictureName, LINE_SPACING, textArea, mkText as mkLabel
from "%rGui/components/layeredIcon.nut" import mkLayeredIcon



let pad = fpx(8)
let presetIconSize = px("0.8@modItemHeight")
let presetIconGap = px("2@weaponIconPadding")
let halfPad = fpx(4)
let sIco = cssConst("sIco")
let cIco = cssConst("cIco")

let markSize = px("19@sf/@pf")
let markGap = px("4@sf/@pf")
let blockInterval = cssConst("blockInterval")
let animWidth = fpx(608)
let animHeight = fpx(152)
let modificationAnimSize = [cssConst("tooltipAnimationWidth"), cssConst("tooltipAnimationHeight")]
let bulletActionSize = cssConst("modIcoSize")
let cardWidth = px("1@bulletTooltipCardWidth")
let narrowCardWidth = px("1@bulletTooltipCardWidthNarrow")
let firstColWidth = fpx(50)
let weaponTooltipFrame = freeze({ bgOvr = { padding = 0, fillColor = 0, borderWidth = 0 }, contentBorderWidth = hdpxi(1) })

let mkText = @(text, ovr = null) {
  rendObj = ROBJ_TEXTAREA
  behavior = Behaviors.TextArea
  lineSpacing = LINE_SPACING
  parSpacing = LINE_SPACING
  text
  font = fontsState.get("small")
  color = commonTextColor
  colorTable = cssColorTable
  ...ovr
}

let activeValue = @(value, label) $"<color={activeTextColor}>{value}</color> - {label}"


let mkRowText = @(text, margin) {
  size = FLEX_H
  margin
  padding = [1, 0]
  children = mkText(text, { size = FLEX_H, color = minorTextColor })
}

let separator = freeze({ size = [FLEX, hdpxi(1)], rendObj = ROBJ_SOLID, color = frameDarkMenuBorderColor })

let mkHeader = @(text, ovr = null) {
  size = FLEX_H
  rendObj = ROBJ_SOLID
  color = frameHeaderBackgroundColor
  
  padding = [halfPad + 1, pad]
  children = mkText(text, { size = FLEX_H, ...ovr })
}

let mkIcon = @(image, margin = [0, 0, 0, blockInterval], size = sIco, color = 0xFFFFFFFF) {
  size
  margin
  vplace = ALIGN_CENTER
  rendObj = ROBJ_IMAGE
  color
  image = Picture($"{image}:{size}:{size}:P")
}

let mkParamRow = @(param, gap = halfPad) param?.divider ? separator
  : param.value == "" ? null
  : mkRowText(activeValue(param.value, param.text), [0, 0, gap, 0])

function mkWeaponIcon(img) {
  let name = pictureName(img)
  return {
    size = presetIconSize + 2 * hdpxi(1)
    margin = [0, presetIconGap, 0, 0]
    rendObj = ROBJ_BOX
    borderColor = modBorderColor
    borderWidth = hdpxi(1)
    padding = hdpxi(1)
    children = { size = FLEX, rendObj = ROBJ_IMAGE,
      image = Picture(name.endswith(".svg") ? $"{name}:{presetIconSize}:{presetIconSize}:P" : name) }
  }
}


let mkPresetImages = @(entries, perRow) {
  size = FLEX_H
  margin = [0, 0, halfPad, 0]
  flow = FLOW_HORIZONTAL
  children = entries.map(@(entry) {
    size = [pw(100.0 / perRow), SIZE_TO_CONTENT]
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    children = [mkWeaponIcon(entry.itemImg), mkText(entry.weaponNameStr, { size = FLEX_H, color = minorTextColor })]
  })
}


let blockEnd = freeze({ size = [0, halfPad] })
let mkPreset = @(preset, perRow) {
  size = FLEX_H
  flow = FLOW_VERTICAL
  children = [
    
    preset?.presetName == null ? null : mkHeader(preset.presetName, { font = fontsState.get("normal") }),
    (preset?.presetParams.len() ?? 0) == 0 && preset?.presetParamsWithImg == null ? null : {
      size = FLEX_H
      flow = FLOW_VERTICAL
      padding = [pad, pad, 0, pad]
      children = (preset?.presetParams ?? []).map(@(p) mkParamRow(p))
        .append(preset?.presetParamsWithImg == null ? null : mkPresetImages(preset.presetParamsWithImg, perRow),
          blockEnd)
    }
  ]
}

function mkHighEnergy(highEnergy) {
  let { primary, secondary = null } = highEnergy
  let text = secondary == null ? activeValue(primary.value, primary.label)
    : $"{activeValue(primary.value, primary.label)} ( {activeValue(secondary.value, secondary.label)} )"
  return {
    flow = FLOW_HORIZONTAL
    valign = ALIGN_CENTER
    padding = [pad, 0]
    children = [
      mkText(text, { color = minorTextColor })
      mkIcon("ui/gameuiskin#penetration_high_explosive_fragmentation_icon.svg")
    ]
  }
}


function mkTableCell(text, color, width, isNarrow, wrapText = false) {
  let font = fontsState.get(isNarrow ? "tiny" : "small")
  return {
    size = [width, SIZE_TO_CONTENT]
    padding = [wrapText ? halfPad : halfPad + 1, isNarrow ? 0 : pad]
    children = wrapText ? textArea(text, font, color, { halign = ALIGN_CENTER })
      : mkText(text, { size = FLEX_H, halign = ALIGN_CENTER, color, font })
  }
}

let tableColLine = freeze({ size = [hdpxi(1), FLEX], pos = [firstColWidth, 0], rendObj = ROBJ_SOLID,
  color = frameDarkMenuBorderColor })


function mkKineticTable(kinetic, isNarrow, mkGraphLink) {
  let { props, tooltipId = null } = kinetic
  let titleColor = tooltipId == null ? commonTextColor : modalInfoLinkColor
  let mkCell = @(text, color, width, wrapText = false) mkTableCell(text, color, width, isNarrow, wrapText)
  return {
    size = FLEX_H
    flow = FLOW_VERTICAL
    margin = [0, 0, pad, 0]
    children = [
      {
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          {
            padding = [pad + 1, 0]
            children = mkText(
              $"{loc("bullet_properties/armorPiercing/kinetic")} ({loc("bullet_properties/hitAngle")} / {loc("distance")})",
              { color = titleColor })
          }
          mkIcon("ui/gameuiskin#penetration_kinetic_icon.svg")
        ]
      }.__update((tooltipId == null ? null : mkGraphLink?(tooltipId)) ?? {})
      separator
    ].extend(props.map(@(row) {
      size = FLEX_H
      flow = FLOW_VERTICAL
      children = [
        {
          size = FLEX_H
          children = [
            {
              size = FLEX_H
              flow = FLOW_HORIZONTAL
              children = [mkCell(row.text, commonTextColor, firstColWidth)]
                .extend(row.values.map(@(v)
                  mkCell(v.value, row?.firstRow ? commonTextColor : activeTextColor, FLEX, row?.firstRow ?? false)))
            }
            tableColLine
          ]
        }
        row?.firstRow ? separator : null
      ]
    }))
  }
}

let mkThirdsRow = @(texts) {
  size = FLEX_H
  flow = FLOW_HORIZONTAL
  padding = [halfPad + px("2@sf/@pf"), 0, halfPad, 0]
  children = texts.map(@(text) mkText(text, { size = FLEX_H, halign = ALIGN_CENTER }))
}

let mkCumulative = @(cumulative) {
  size = FLEX_H
  flow = FLOW_VERTICAL
  children = [
    {
      flow = FLOW_HORIZONTAL
      valign = ALIGN_CENTER
      padding = [pad + 1, 0]
      children = [
        mkText($"{cumulative.cumulativeTitle} ({loc("bullet_properties/hitAngle")})",
          { color = minorTextColor })
        mkIcon(cumulative.icon.slice(2))
      ]
    }
    separator
    mkThirdsRow(cumulative.props.map(@(p) $"<color={activeTextColor}>{p.value} - </color>{p.angle}"))
  ]
}

let mkPenetration = @(data, mkGraphLink = null) {
  size = FLEX_H
  flow = FLOW_VERTICAL
  children = [
    data?.title == null ? null : mkHeader(data.title, { color = minorTextColor })
    {
      size = FLEX_H
      flow = FLOW_VERTICAL
      padding = [0, pad]
      children = [
        data?.highEnergyPenetration == null ? null : mkHighEnergy(data.highEnergyPenetration)
        data?.highEnergyPenetration == null || (data?.cumulativePenetration == null && data?.kineticPenetration == null)
          ? null : separator
        data?.cumulativePenetration == null ? null : mkCumulative(data.cumulativePenetration)
        data?.cumulativePenetration == null || data?.kineticPenetration == null ? null : separator
        data?.kineticPenetration == null ? null
          : mkKineticTable(data.kineticPenetration, data?.narrowPenetrationTable ?? false, mkGraphLink)
      ]
    }
  ]
}

let ricochetCellW = px("1/3@bulletAnimationWidth")
let ricochetFont = fontsState.get("small")

let ricochetLine = freeze({ size = [hdpxi(1), px("19@sf/@pf")], hplace = ALIGN_LEFT, pos = [ricochetCellW, 0],
  rendObj = ROBJ_SOLID, color = frameDarkMenuBorderColor })

let mkRicochet = @(ricochet) {
  size = FLEX_H
  flow = FLOW_VERTICAL
  children = [
    mkHeader(ricochet.text, { color = minorTextColor })
    {
      flow = FLOW_HORIZONTAL
      padding = [halfPad, pad]
      children = ricochet.data.map(@(d) {
        size = [ricochetCellW, SIZE_TO_CONTENT]
        halign = ALIGN_CENTER
        children = [
          {
            padding = const [1, 0]
            flow = FLOW_HORIZONTAL
            children = [
              mkLabel($"{d.angle} - ", ricochetFont, activeTextColor)
              mkLabel(d.value, ricochetFont, commonTextColor)
            ]
          }
          d?.rightBorder ? ricochetLine : null
        ]
      })
    }
  ]
}

function mkMainParamDesc(param) {
  let { text = null, customDescData = null } = param
  
  let mkDesc = @(s, font = "tiny") { padding = [1, 0],
    children = mkText(s, { font = fontsState.get(font), color = minorTextColor, halign = ALIGN_CENTER }) }
  if (customDescData == null)
    return text == null ? null : mkDesc(text, "small")
  let { baseText, armorPiercingIconId, distanceText } = customDescData
  return {
    flow = FLOW_HORIZONTAL
    hplace = ALIGN_CENTER
    valign = ALIGN_CENTER
    
    children = [
      mkDesc(baseText)
      mkIcon($"ui/gameuiskin#{armorPiercingIconId}.svg", [0, blockInterval])
      distanceText == "" ? null : mkDesc(distanceText)
    ]
  }
}

function mkMainParams(params, hasAnimation) {
  let cellWidth = (animWidth - (params.len() - 1) * halfPad) / params.len()
  let border = hdpxi(1)
  return {
    flow = FLOW_HORIZONTAL
    gap = halfPad
    margin = [hasAnimation ? 0 : pad, pad - border, pad, pad + border]
    children = params.map(@(param) {
      size = [cellWidth, SIZE_TO_CONTENT]
      rendObj = ROBJ_SOLID
      color = frameHeaderBackgroundColor
      padding = [pad, 0]
      flow = FLOW_VERTICAL
      halign = ALIGN_CENTER
      children = [
        
        { padding = [1, 0], children = mkText(param.value, { font = fontsState.get("normal"), color = activeTextColor }) }
        mkMainParamDesc(param)
      ]
    })
  }
}

let mkAnimation = @(anim, size = [animWidth, animHeight]) {
  padding = pad
  children = {
    size
    rendObj = ROBJ_MOVIE
    behavior = Behaviors.Movie
    loop = true
    movie = anim.fileName
  }
}


let mkRestrictions = @(r, hasNames = false) {
  size = FLEX_H
  flow = FLOW_VERTICAL
  padding = [0, 0, halfPad, 0]
  children = [
    hasNames
      ? mkText($"{r.gameModeRestrictionsTitle}{loc("ui/colon")}", { size = FLEX_H,
          font = fontsState.get("tiny"), color = minorTextColor })
      : mkHeader(r.gameModeRestrictionsTitle, { font = fontsState.get("tiny"), color = minorTextColor })
    r?.gameModeRestrictionsAllowedModesText == null ? null
      : mkText(r.gameModeRestrictionsAllowedModesText, { size = FLEX_H })
  ].extend((r?.gameModeRestrictionsParams ?? []).map(@(p) mkText(activeValue(p.modeName, p.brText),
    { size = FLEX_H, color = minorTextColor, margin = [0, 0, hasNames ? halfPad : 0, 0] })))
}

let mkReqText = @(text) text == null ? null : {
  size = FLEX_H
  padding = [halfPad, pad]
  children = mkText(text, { size = FLEX_H, color = minorTextColor })
}

let mkWarning = @(text) text == null ? null : {
  size = FLEX_H
  padding = [halfPad, pad]
  flow = FLOW_HORIZONTAL
  children = [
    mkIcon("ui/gameuiskin#new_icon.svg", 0, cIco)
    { vplace = ALIGN_CENTER, padding = [1, 0], children = mkText(text, { color = warningTextColor }) }
  ]
}


let ammoRoleColors = freeze({
  plain = [0xFF424C56, 0xFFE6EBF0]
  special = [0xFF3D5567, 0xFFDCEAF5]
  recommended = [0xFFC89441, 0xFF1B2126]
})


function mkAmmoRole(descTbl) {
  let { ammoRoleBadge = null, ammoRoleType = "plain", ammoRoleIsRecommended = false, ammoRoleDetail = "",
    ammoRoleDetailBelow = "", ammoUnseenText = null } = descTbl
  if (ammoRoleBadge == null)
    return []
  let [badgeColor, badgeTextColor] = ammoRoleColors[ammoRoleType]
  return [
    {
      size = FLEX_H
      margin = [halfPad, 0, 0, 0]
      flow = FLOW_HORIZONTAL
      children = [
        {
          vplace = ALIGN_CENTER
          padding = [0, blockInterval, 0, 0]
          flow = FLOW_HORIZONTAL
          children = [
            ammoRoleIsRecommended ? mkIcon("ui/gameuiskin#icon_star.svg", [0, markGap], markSize, weaponPresetColor)
              : null
            { rendObj = ROBJ_SOLID, color = badgeColor, padding = [1, px("5@sf/@pf")],
              children = mkText(ammoRoleBadge, { preformatted = FMT_NO_WRAP, color = badgeTextColor }) }
          ]
        }
        ammoRoleDetail == "" ? null : mkRowText(ammoRoleDetail, 0)
      ]
    }
    ammoRoleDetailBelow == "" ? null : mkRowText(ammoRoleDetailBelow, 0)
    ammoUnseenText == null ? null : {
      size = FLEX_H
      margin = [px("0.25@bulletTooltipPadding"), 0, 0, 0]
      flow = FLOW_HORIZONTAL
      children = [mkIcon("ui/gameuiskin#new_icon.svg", [0, markGap, 0, 0], markSize), mkRowText(ammoUnseenText, 0)]
    }
  ]
}


let mkBlockBox = @(children) {
  size = FLEX_H
  rendObj = ROBJ_BOX
  fillColor = weaponCardBackgroundColor
  borderColor = frameDarkMenuBorderColor
  borderWidth = hdpxi(1)
  padding = hdpxi(1)
  flow = FLOW_VERTICAL
  children
}


let mkTitledRows = @(title, texts, notice = null) {
  size = FLEX_H
  flow = FLOW_VERTICAL
  padding = [0, 0, halfPad, 0]
  children = [
    {
      size = FLEX_H
      margin = [0, 0, pad, 0]
      rendObj = ROBJ_SOLID
      color = frameHeaderBackgroundColor
      padding = [pad + 1, pad]
      children = mkText(title, { size = FLEX_H, color = minorTextColor })
    }
  ].extend(texts.map(@(text) mkRowText(text, [0, pad, halfPad, pad])))
    .append(notice == null ? null : {
      size = FLEX_H
      padding = [halfPad + 1, pad]
      children = mkText(notice, { size = FLEX_H, font = fontsState.get("tiny"), color = minorTextColor })
    })
}

let mkDelayed = @() { size = FLEX_H, halign = ALIGN_CENTER, children = mkSpinner({ height = cssConst("waitIconWidth") }) }


function mkFooter(desc) {
  let { amountText = null, showPrice = false, currentPrice = "", noDiscountPrice = null, expText = null } = desc
  let price = !showPrice ? null : {
    
    hplace = ALIGN_RIGHT
    flow = FLOW_HORIZONTAL
    children = [
      mkText("".concat(loc("ugm/price"), noDiscountPrice == null ? "" : loc("ugm/withDiscount"), loc("ui/colon")),
        { preformatted = FMT_KEEP_SPACES })
      noDiscountPrice == null ? null : mkText(noDiscountPrice, {
        children = { size = [FLEX, hdpxi(1)], vplace = ALIGN_CENTER, rendObj = ROBJ_SOLID, color = oldPrice } })
      mkText(currentPrice, { margin = [0, 0, 0, fpx(3)] })
    ]
  }
  return {
    size = FLEX_H
    
    padding = [pad + 1, pad]
    rendObj = ROBJ_SOLID
    color = frameHeaderBackgroundColor
    children = [
      { flow = FLOW_HORIZONTAL, children = [amountText, expText].map(@(t) t == null ? null : mkText(t)) }
      price
    ]
  }
}

function mkWeaponTooltip(desc, mkGraphLink = null) {
  let { topReqBlock = null, reqText = null, presetsWeapons = [], gameModeRestrictions = null,
    bulletPenetrationData = null, estimatedDamageToBases = null, delayed = false, changeToSpecs = null,
    showFooter = false, maxPresetsInRow = null } = desc
  
  let isFullWidth = bulletPenetrationData != null || maxPresetsInRow != null
  return {
    size = [(isFullWidth ? cardWidth : narrowCardWidth) + 2 * hdpxi(1), SIZE_TO_CONTENT]
    pos = [-hdpxi(1), -hdpxi(1)]
    flow = FLOW_VERTICAL
    gap = halfPad - 2 * hdpxi(1)
    children = [topReqBlock, reqText].map(@(text) text == null ? null : mkBlockBox(mkReqText(text)))
      .append(mkBlockBox(presetsWeapons.map(@(p) mkPreset(p, maxPresetsInRow ?? 2)).append(
        gameModeRestrictions == null ? null : mkRestrictions(gameModeRestrictions),
        estimatedDamageToBases == null ? null : mkTitledRows(estimatedDamageToBases.estimatedDamageTitle,
          estimatedDamageToBases.params.map(@(p) activeValue(p.damageValue, p.text))),
        bulletPenetrationData == null ? null : mkPenetration(bulletPenetrationData, mkGraphLink),
        delayed ? mkDelayed() : null,
        changeToSpecs == null ? null : mkTitledRows(changeToSpecs.changeSpecTitle,
          changeToSpecs.changeToSpecsParams.map(@(p) $"{p.effectValue} - {p.text}"), changeToSpecs.changeSpecNotice),
        showFooter ? mkFooter(desc) : null)))
  }
}

let descText = @(text, margin, font = fontsState.get("small")) textArea(text, font, minorTextColor).__update({ margin })

function mkEffectRows(title, rows, mkRow, notice = null) {
  let children = [descText($"{title}{loc("ui/colon")}", pad)]
    .extend(rows.map(@(r) descText(mkRow(r), [0, pad, halfPad, pad])))
  if (notice != null)
    children.append(descText(notice, [pad, pad, halfPad, pad], fontsState.get("tiny")))
  return { size = FLEX_H, flow = FLOW_VERTICAL, children = children.append(blockEnd) }
}


function mkPresetDesc(desc) {
  let { topReqBlock = null, reqText = null, presetsNames = null, gameModeRestrictions = null, delayed = false,
    changeToSpecs = null, estimatedDamageToBases = null, showFooter = false } = desc
  return {
    size = FLEX_H
    rendObj = ROBJ_BOX
    fillColor = weaponCardBackgroundColor
    borderColor = frameDarkMenuBorderColor
    
    borderWidth = [hdpxi(1), 0]
    padding = [hdpxi(1), 0]
    flow = FLOW_VERTICAL
    children = [topReqBlock, reqText].map(mkReqText).append(
      presetsNames == null ? null : {
        size = FLEX_H
        flow = FLOW_VERTICAL
        rendObj = ROBJ_SOLID
        color = frameHeaderBackgroundColor
        padding = [halfPad, pad]
        children = presetsNames.names.map(@(n) textArea(n.presetName, fontsState.get("normal"), commonTextColor))
      }
      gameModeRestrictions == null ? null : mkRestrictions(gameModeRestrictions, presetsNames != null)
      estimatedDamageToBases == null ? null : mkEffectRows(estimatedDamageToBases.estimatedDamageTitle,
        estimatedDamageToBases.params, @(p) activeValue(p.damageValue, p.text))
      !delayed ? null : mkSpinner({ height = px("@waitIconWidth") }).__update({ hplace = ALIGN_CENTER })
      changeToSpecs == null ? null : mkEffectRows(changeToSpecs.changeSpecTitle, changeToSpecs.changeToSpecsParams,
        @(p) $"{p.effectValue} - {p.text}", changeToSpecs.changeSpecNotice)
      showFooter ? mkFooter(desc) : null)
  }
}

function mkInfantryArmorRow(row) {
  let color = row?.isHeaderRow ? commonTextColor : activeTextColor
  return {
    size = FLEX_H
    children = [
      {
        size = FLEX_H
        flow = FLOW_HORIZONTAL
        valign = ALIGN_CENTER
        children = [
          {
            size = [flex(2), SIZE_TO_CONTENT]
            padding = [halfPad + 1, pad, halfPad + 1, row?.isMainPart ? pad : 2 * pad]
            children = mkText(row?.armorPartName ?? "", { size = FLEX_H })
          }
          mkTableCell(row?.partThickness ?? "", color, FLEX, false)
          mkTableCell(row?.partMaterial ?? "", color, FLEX, false)
        ]
      }
      { size = [hdpxi(1), FLEX], pos = [pw(50), 0], rendObj = ROBJ_SOLID, color = frameDarkMenuBorderColor }
      row?.isHeaderRow ? separator.__merge({ vplace = ALIGN_BOTTOM }) : null
    ]
  }
}

function mkInfantryArmorTooltip(view) {
  let { name = "", armorWeight = null, armorWeightText = "", armorDescArray = [] } = view
  return {
    size = [cardWidth + 2 * hdpxi(1), SIZE_TO_CONTENT]
    pos = [-hdpxi(1), -hdpxi(1)]
    children = mkBlockBox([
      {
        size = FLEX_H
        padding = [halfPad + 1, pad]
        children = mkText(name, { size = FLEX_H, font = fontsState.get("normal") })
      }
      armorWeight == null ? null : {
        size = FLEX_H
        padding = [halfPad, pad, pad, pad]
        children = mkText(activeValue(armorWeight, armorWeightText), { color = minorTextColor })
      }
      armorDescArray.len() == 0 ? null
        : mkHeader(loc("armor_parameters/composition"), { font = fontsState.get("tiny") })
      ...armorDescArray.map(mkInfantryArmorRow)
    ])
  }
}

let mkBulletAction = @(action) {
  padding = [0, blockInterval, 0, 0]
  flow = FLOW_HORIZONTAL
  valign = ALIGN_CENTER
  children = [
    mkLayeredIcon(action.bulletLayers, [bulletActionSize, bulletActionSize])
    action?.text == null ? null : mkText(action.text)
  ]
}

function mkModificationDetails(descTbl) {
  let { bulletActions = [], modificationAnimation = null, delayed = false, addDesc = null } = descTbl
  return [
    bulletActions.len() == 0 ? null
      : { flow = FLOW_HORIZONTAL, padding = [0, pad], children = bulletActions.map(mkBulletAction) }
    modificationAnimation == null || modificationAnimation == "" ? null
      : mkAnimation({ fileName = modificationAnimation }, modificationAnimSize)
    delayed ? mkDelayed() : null
    mkReqText(addDesc)
    mkReqText(descTbl?.bulletsDesc)
  ]
}

function mkModificationTooltip(descTbl, mkGraphLink = null) {
  let { topReqBlock = null, warningText = null, reqText = null, name = "", desc = "", bulletAnimations = [],
    bulletMainParams = [], bulletParams = [], bulletRicochetData = null, bulletPenetrationData = null, showFooter = false,
    showModificationDetails = false
  } = descTbl
  let hasAnimation = bulletAnimations.len() > 0
  let paramRowBottomPad = 1 + px("0.25@bulletTooltipPadding")
  let isFullWidth = topReqBlock != null || bulletPenetrationData != null || hasAnimation
    || (descTbl?.modificationAnimation ?? "") != "" || bulletMainParams.len() > 0 || bulletRicochetData != null
  let header = {
    size = FLEX_H
    rendObj = ROBJ_SOLID
    color = frameHeaderBackgroundColor
    padding = pad
    flow = FLOW_VERTICAL
    children = [
      { size = FLEX_H, padding = [1, 0], children = mkText(name, { size = FLEX_H, font = fontsState.get("normal") }) }
      
      desc == "" ? null
        : { size = FLEX_H, padding = [1, 0], children = mkText(desc.strip(), { size = FLEX_H, color = minorTextColor }) }
    ].extend(mkAmmoRole(descTbl))
  }
  return {
    size = [(isFullWidth ? cardWidth : narrowCardWidth) + 2 * hdpxi(1), SIZE_TO_CONTENT]
    pos = [-hdpxi(1), -hdpxi(1)]
    flow = FLOW_VERTICAL
    
    gap = halfPad - 2 * hdpxi(1)
    children = [mkReqText(topReqBlock), mkWarning(warningText), mkReqText(reqText)]
      .map(@(block) block == null ? null : mkBlockBox(block))
      .append(mkBlockBox([
        header
        ...(showModificationDetails ? bulletAnimations.map(@(anim) mkAnimation(anim))
          : hasAnimation ? [mkAnimation(bulletAnimations[0])] : [])
        ...(showModificationDetails ? mkModificationDetails(descTbl) : [])
        bulletMainParams.len() == 0 ? null : mkMainParams(bulletMainParams, hasAnimation)
      ].extend(bulletParams.map(@(block) {
          size = FLEX_H
          flow = FLOW_VERTICAL
          
          padding = [bulletMainParams.len() == 0 ? pad : 0, pad, px("0.75@bulletTooltipPadding"), pad]
          children = block.props.map(function(p) {
            let row = mkParamRow(p, 0)
            return row == null || p?.divider ? row : row.__update({ padding = [1, 0, paramRowBottomPad, 0] })
          })
        }))
        .append(bulletRicochetData == null ? null : mkRicochet(bulletRicochetData),
          bulletPenetrationData == null ? null : mkPenetration(bulletPenetrationData, mkGraphLink),
          showFooter ? mkFooter(descTbl) : null)))
  }
}

return freeze({
  weaponTooltipFrame
  mkWeaponTooltip
  mkModificationTooltip
  mkInfantryArmorTooltip
  mkPresetDesc
})
