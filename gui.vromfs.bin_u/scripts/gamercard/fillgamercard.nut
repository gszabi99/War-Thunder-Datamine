import "%scripts/viewUtils/showTitleLogo.nut" as showTitleLogo
import "%scripts/discounts/updateDiscountNotifications.nut" as updateDiscountNotifications
from "%scripts/gamercard/gamercardHelpers.nut" import getLastGamercardScene, addGamercardScene, updateGcInvites, updateGamercardsChatInfo, updateGcButton
from "%scripts/gamercard/gamercardView.nut" import getGcName, getGcRankProgress, getGcGold, getGcBalance, getGcFreeExp,
  getGcPremium, getGcUserlog, getGcButtons
from "%scripts/user/userInfoStats.nut" import getProfileInfo, getCurExpTable
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/langUtils/textFormat.nut" import decimalFormat
from "%scripts/clans/clanTextInfo.nut" import checkClanTagForDirtyWords
from "%scripts/contacts/contactsInfo.nut" import getFriendsOnlineNum, colorizeWhitePsnIcon
from "%scripts/queue/queueInfo/qiViewUtils.nut" import updateShortQueueInfo
from "%scripts/sqDagui/guiBhv/guiBhvValueConfig.nut" import stashBhvValueConfig
from "%scripts/viewUtils/objectTextUpdate.nut" import setVersionText
from "%scripts/battlePass/unlocksRewardsState.nut" import hasBattlePass
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "%globalScripts/loc_helpers.nut" import locByVendor
from "string" import format
from "%scripts/dagui_library.nut" import *

let defaultFillGamercardObj = @(obj, val, _params) obj.setValue((val ?? "").tostring())

let fillGamercardObjByKey = {
  function frame(obj, val, _params) {
    let { frameImagePath, framesCount } = val
    let hasAvatarFrame = frameImagePath != null
    obj.show(hasAvatarFrame)
    if (!hasAvatarFrame)
      return

    obj["background-frames"] = framesCount
    obj["background-image"] = frameImagePath
  }

  country = @(obj, val, _params) obj["background-image"] = getCountryIcon(val)

  function rankProgress(obj, val, params) {
    let { isShown, value, tooltip } = getGcRankProgress(val, params.cfg, params.isGamercard)
    obj.show(isShown)
    if (!isShown)
      return

    obj.setValue(value)
    obj.tooltip = tooltip
  }

  function prestige(obj, val, params) {
    let { prefix, getObj } = params
    if (val == null)
      return

    obj["background-image"] = $"#ui/gameuiskin#prestige{val}"
    let titleObj = getObj($"{prefix}prestige_title")
    if (!(titleObj?.isValid() ?? false))
      return
    let prestigeTitle = val > 0 ? loc($"rank/prestige{val}") : ""
    titleObj.setValue(prestigeTitle)
  }

  function exp(obj, val, params) {
    let { cfg } = params
    let expTable = getCurExpTable(cfg)
    obj.setValue(expTable
      ? nbsp.concat(decimalFormat(expTable.exp), "/", decimalFormat(expTable.rankExp))
      : "")
    obj.tooltip = "".concat(loc("ugm/total"), loc("ui/colon"), decimalFormat(val))
  }

  function clanTag(obj, val, params) {
    let { prefix } = params
    let clanTagName = checkClanTagForDirtyWords(val?.tostring() ?? "")
    let btnText = obj.findObject($"{prefix}clanTag_name")
    if (btnText?.isValid() ?? false)
      btnText.setValue(clanTagName)
    else
      obj.setValue(clanTagName)
  }

  function gold(obj, val, _params) {
    let { text, tooltip } = getGcGold(val)
    obj.getParent().tooltip = tooltip
    obj.setValue(text)
  }

  function balance(obj, val, _params) {
    let { text, tooltip, hasBonusCommon, hasBonusPersonal } = getGcBalance(val)
    let buttonObj = obj.getParent()
    buttonObj.tooltip = tooltip
    buttonObj.showBonusCommon = hasBonusCommon ? "yes" : "no"
    buttonObj.showBonusPersonal = hasBonusPersonal ? "yes" : "no"
    obj.setValue(text)
  }

  function free_exp(obj, val, _params) {
    let { tooltip, hasBonusCommon, hasBonusPersonal } = getGcFreeExp(val)
    obj.tooltip = tooltip
    obj.showBonusCommon = hasBonusCommon ? "yes" : "no"
    obj.showBonusPersonal = hasBonusPersonal ? "yes" : "no"
  }

  function name(obj, val, params) {
    let text = getGcName(val, params.cfg)
    obj.setValue(params.needColorizePsnIcon ? colorizeWhitePsnIcon(text) : text)
  }
}

function fillGamercard(cfg = null, prefix = "gc_", scene = null, save_scene = true, userlog = null) {
  if (!checkObj(scene)) {
    scene = getLastGamercardScene()
    if (!scene)
      return
  }
  let isGamercard = prefix == "gc_"
  let isShowGamercard = hasFullLoginState.get()
  let div = showObjById("gamercard_div", isShowGamercard, scene)
  let isValidGamercard = checkObj(div)
  if (isGamercard && !isValidGamercard)
    return

  if (isValidGamercard)
    showTitleLogo(div)

  if (scene && save_scene && isGamercard && isValidGamercard)
    addGamercardScene(scene)

  if (!isShowGamercard)
    return

  if (!cfg)
    cfg = getProfileInfo()

  let getObj = @(id) scene.findObject(id)
  let profileBtn = getObj($"{prefix}profile")
  if (profileBtn?.isValid())
    profileBtn.tooltip = locByVendor("mainmenu/btnProfile")
  let params = { cfg, isGamercard, prefix, getObj, needColorizePsnIcon = prefix == "profile-" }
  foreach (name, val in cfg) {
    let obj = getObj($"{prefix}{name}")
    if (!(obj?.isValid() ?? false))
      continue

    let fillFunction = fillGamercardObjByKey?[name] ?? defaultFillGamercardObj
    fillFunction(obj, val, params)
  }

  if (!isGamercard)
    return

  let objBtn = getObj($"{prefix}userlog_btn")
  if (checkObj(objBtn)) {
    let { isNew, tooltip } = userlog ?? getGcUserlog()
    updateGcButton(objBtn, isNew, tooltip)
  }

  updateGamercardsChatInfo(prefix)

  let friendsOnline = getFriendsOnlineNum()
  let cObj = getObj($"{prefix}contacts")
  if (checkObj(cObj))
    cObj.tooltip = format(locByVendor("contacts/friends_online"), friendsOnline)

  let fObj = getObj($"{prefix}friends_online")
  if (checkObj(fObj))
    fObj.setValue(friendsOnline > 0 ? friendsOnline.tostring() : "")

  let premObj = getObj($"{prefix}PremiumAccount")
  if (premObj?.isValid()) {
    let { image, tooltip } = getGcPremium()
    let icoObj = premObj.findObject("gc_prempic")
    if (checkObj(icoObj))
      icoObj["background-image"] = image
    premObj.tooltip = tooltip
  }

  let queueTextObj = getObj("gc_queue_wait_text")
  updateShortQueueInfo(queueTextObj, queueTextObj, getObj("gc_queue_wait_icon"))

  let battlePassImgObj = getObj("gc_BattlePassProgressImg")
  if (battlePassImgObj?.isValid() ?? false)
    battlePassImgObj.setValue(stashBhvValueConfig([{
      watch = hasBattlePass
      updateFunc = @(obj, value) obj["background-saturate"] = value ? 1 : 0
  }]))

  let skipNavigation = getObj("gamercard_div")?["gamercardSkipNavigation"] ?? "no"
  foreach (id, button in getGcButtons(cfg)) {
    let bObj = getObj(id)
    if (!checkObj(bObj))
      continue
    bObj.show(button.isShown)
    bObj.enable(button.isActive)
    bObj.inactive = button.isActive ? "no" : "yes"
    if (button.isShown)
      bObj["skip-navigation"] = skipNavigation
  }
  let squadWidgetObj = getObj("gamercard_squad_widget")
  if (squadWidgetObj?.isValid())
    squadWidgetObj["gamercardSkipNavigation"] = skipNavigation

  updateDiscountNotifications(scene)
  setVersionText(scene)
  updateGcInvites(scene)
}

return freeze({
 fillGamercard
})
