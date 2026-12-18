



from "%rGui/globals/ui_library.nut" import *
from "%rGui/dagui/units.nut" import cssConst, px, roundPx
from "%rGui/components/text.nut" import mkIconPicture, textArea
from "%rGui/components/commonBg.nut" import toColor
import "%rGui/components/tacticalMapPreview.nut" as tacticalMap
import "%rGui/components/scrollBox.nut" as scrollBox
import "%rGui/components/button.nut" as button
import "%rGui/style/fontsState.nut" as fontsState
import "%rGui/style/cssColor.nut" as cssColor
import "%rGui/style/textColorTable.nut" as textColorTable

let [fontNormal, fontMedium] = ["normal", "medium"].map(@(f) fontsState.get(f))
let [flagSize, countryFlagSize, countriesH] = [[cssConst("bigCountyIconWidth"), px("0.66@bigCountyIconHeight")],
  [cssConst("bigCountyIconWidth"), px("0.66@bigCountyIconWidth")], px("7.5*@scrn_tgt/100.0")]
const textColRightGap = 10
let textGap = px("0.02@scrn_tgt")
let [headerPad, nameMargin, textsPad] = [[0, 0, px("0.01@scrn_tgt"), 0], [0, 0, 0, px("1*@scrn_tgt/100.0")],
  [0, 0, 0, px("0.03@scrn_tgt*@isWide")]]
let [mapPad, mapBorderColor] = [px("0.5*@scrn_tgt/100.0"), cssColor("mapBorderColor")]
let [iconSize, btnH, blockInterval] = ["cIco", "buttonHeight", "blockInterval"].map(cssConst)
let [commonColor, titleColor, coopColor, warningColor, activeColor] = ["commonTextColor", "titleTextColor",
  "userlogColoredText", "warningTextColor", "activeTextColor"].map(cssColor)


let vCenterHalfUp = @(h, item) { size = [SIZE_TO_CONTENT, h - 1], vplace = ALIGN_CENTER, children = item }
let headerText = @(text) text == "" ? null : textArea(text, fontNormal, activeColor)
let descrText = @(text, indent) text == "" ? null : textArea(text, fontNormal, commonColor,
  { indent, hangingIndent = indent, colorTable = textColorTable.get() })
let image = @(size, img, ovr = {}) { size, rendObj = ROBJ_IMAGE, keepAspect = KEEP_ASPECT_FIT, image = img }.__update(ovr)
let countryFlag = freeze({ size = countryFlagSize, pos = [0, roundPx((countriesH - countryFlagSize[1]) / 2.0)],
  margin = [0, blockInterval, 0, 0], rendObj = ROBJ_IMAGE })

function mkMissionDesc(p) {
  let { descW, isMapShownW, mapBgColorW, width, height, onUrlRefresh } = p
  let mapSide = roundPx(0.4 * width)
  let descIndent = 3 * calc_str_box(" ", { font = fontNormal })[0]
  let refreshBox = { vplace = ALIGN_CENTER, children = button({ id = "btn_url_mission_refresh", size = [btnH, btnH],
    minWidth = btnH, tooltip = @() loc("mainmenu/btnRefreshByUrl"), content = @(_sf, _isEnabled, textColor)
      image(iconSize, mkIconPicture("#ui/gameuiskin#refresh.svg", iconSize), { vplace = ALIGN_CENTER, color = textColor })
  }, onUrlRefresh) }

  let header = function() {
    let { name = "", date = "", coop = "", flag = "", hasUrlRefresh = false } = descW.get()
    return { watch = descW, size = [width, SIZE_TO_CONTENT], padding = headerPad, flow = FLOW_HORIZONTAL, children = [
      hasUrlRefresh ? refreshBox : null
      flag == "" ? null : vCenterHalfUp(flagSize[1], image(flagSize, mkIconPicture(flag, flagSize[0], flagSize[1])))
      { size = FLEX_H, margin = nameMargin, flow = FLOW_VERTICAL, children = [[name, fontMedium, titleColor],
        [date, fontNormal, commonColor], [coop, fontNormal, coopColor]].map(@(t) t[0] == "" ? null : textArea(t[0], t[1], t[2])) }
    ] }
  }

  let mapView = @() { watch = [isMapShownW, mapBgColorW], children = !isMapShownW.get() ? null
    : { size = [mapSide, mapSide], padding = mapPad, rendObj = ROBJ_SOLID, color = mapBorderColor,
        children = { size = FLEX, rendObj = ROBJ_SOLID, color = toColor(mapBgColorW.get()), children = tacticalMap } } }

  let favoritePic = mkIconPicture("#ui/gameuiskin#favorite", iconSize)
  function rewardRow(r) {
    let { rewardText, rewardImage = null, isComplete = false, resourceImage = null, resourceImageSize = "0, 0" } = r
    let row = { size = FLEX_H, flow = FLOW_HORIZONTAL, children = [
      !isComplete ? null : vCenterHalfUp(iconSize, image(iconSize, favoritePic))
      rewardImage == null ? null : vCenterHalfUp(iconSize, image(iconSize, mkIconPicture(rewardImage, iconSize)))
      { size = FLEX_H, children = headerText(rewardText) }
    ] }
    if (resourceImage == null)
      return row
    let [w, h] = resourceImageSize.split(",").map(@(v) px(v.strip()))
    return { size = FLEX_H, flow = FLOW_VERTICAL, children = [row,
      { size = [w, h], rendObj = ROBJ_IMAGE, image = mkIconPicture(resourceImage, w, h) }] }
  }

  let gapBox = { size = [0, textGap] }
  let texts = function() {
    let desc = descW.get()
    let get = @(id) desc?[id] ?? ""
    let rewards = desc?.rewards ?? []
    let restriction = get("hotas4_tutorial_usage_restriction")
    let block = @(item, text) [get(item) == "" ? null : gapBox, headerText(get(item)), descrText(get(text), descIndent)]
    return { watch = [descW, isMapShownW, textColorTable], size = [(isMapShownW.get() ? width - mapSide : width) - textColRightGap,
      SIZE_TO_CONTENT], padding = textsPad, flow = FLOW_VERTICAL, children = [
        restriction == "" ? gapBox
          : { size = FLEX_H, padding = [0, 0, textGap, 0], children = textArea(restriction, fontNormal, warningColor) }
        headerText(get("conditionItem"))
        descrText(get("condition"), descIndent)
      ].extend(block("aircraftItem", "aircraft"), block("requirementsItem", "requirements"), [
        get("baseReward") == "" ? null : gapBox
        headerText(get("baseReward"))
        rewards.len() == 0 ? null
          : { size = FLEX_H, padding = [textGap, 0, 0, 0], flow = FLOW_VERTICAL, children = rewards.map(rewardRow) }
      ], block("objectiveItem", "objective"), [get("maintext") == "" ? null : gapBox, descrText(get("maintext"), descIndent)]) }
  }

  let chapterAndCountries = function() {
    let { countries = [], chapterImg = "" } = descW.get()
    return { watch = descW, flow = FLOW_VERTICAL, children = [
      chapterImg == "" ? null : { size = [width, roundPx(width * 128 / 512.0)], rendObj = ROBJ_IMAGE,
        image = mkIconPicture(chapterImg, width) }
      countries.len() == 0 ? null : { size = [SIZE_TO_CONTENT, countriesH], flow = FLOW_HORIZONTAL,
        children = countries.map(@(c) countryFlag.__merge({ color = c.isEnabled ? 0xFFFFFFFF : 0x80808080,
          image = mkIconPicture(c.image, countryFlagSize[0], countryFlagSize[1]) })) }
    ] }
  }

  let bodyH = Watched(0)
  let body = @(innerW, _offset, _viewH) { size = [innerW, SIZE_TO_CONTENT], flow = FLOW_VERTICAL,
    behavior = Behaviors.RecalcHandler, onRecalcLayout = @(_initial, elem) bodyH.set(elem.getHeight()),
    children = [chapterAndCountries, { size = [innerW, SIZE_TO_CONTENT], flow = FLOW_HORIZONTAL, children = [mapView, texts] }] }

  let scrollOffs = Watched(0)
  let resetScroll = @(_) scrollOffs.set(0)
  let headerH = Watched(0)
  return { size = [width, height], flow = FLOW_VERTICAL, onAttach = @() descW.subscribe(resetScroll),
    onDetach = @() descW.unsubscribe(resetScroll), children = [
      { behavior = Behaviors.RecalcHandler, onRecalcLayout = @(_initial, elem) headerH.set(elem.getHeight()), children = header }
      @() { watch = headerH, children = scrollBox({ size = [width, height - headerH.get()], contentHeight = bodyH,
        scrollOffsY = scrollOffs }, body) }
    ] }
}

return mkMissionDesc
