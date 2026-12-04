import "%scripts/time.nut" as time
import "%scripts/user/bhvAvatar.nut" as bhvAvatar
from "%scripts/viewUtils/getTitleLogo.nut" import getTitleLogo
from "%scripts/user/userInfoStats.nut" import getProfileInfo, getCurExpTable
from "%scripts/langUtils/textFormat.nut" import decimalFormat
from "%scripts/clans/clanTextInfo.nut" import checkClanTagForDirtyWords
from "%scripts/money.nut" import Balance, Cost
from "%scripts/items/boosterEffect.nut" import haveActiveBonusesByEffectType, getCurrentBonusesText
from "%scripts/contacts/customNicknames.nut" import getCustomNick
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/userLog/userlogUtils.nut" import check_new_user_logs
from "%scripts/contacts/contactsInfo.nut" import getFriendsOnlineNum
from "%scripts/user/premium.nut" import getRemainingPremiumTime, havePremium
from "%scripts/clientState/clientStates.nut" import isInMenu
from "%scripts/chat/chatStates.nut" import isChatEnabled, hasMenuChat
from "%scripts/items/itemsManager.nut" import isItemsManagerEnabled
from "%scripts/clans/clanCandidates.nut" import getUnseenCandidatesCount
from "%scripts/battlePass/unlocksRewardsState.nut" import hasBattlePass
from "%sqStdLibs/helpers/u.nut" import isEmpty
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "%appGlobals/gamercard/gamercardState.nut" import gamercardView, setGamercardCounters
from "%scripts/invites/invitesState.nut" import invitesAmount
from "%sqstd/platform.nut" import is_gdk
from "%globalScripts/loc_helpers.nut" import locByVendor
from "string" import format
from "%scripts/items/boosterEffectTypes.nut" import boosterEffectType
from "%scripts/discounts/discountsState.nut" import getDiscount
from "%scripts/dagui_natives.nut" import gchat_is_enabled
from "app" import get_game_version_str
from "%scripts/dagui_library.nut" import *

function getGcName(name, cfg) {
  if (isEmpty(name))
    return loc("mainmenu/pleaseSignIn")
  let customNick = getCustomNick(cfg)
  return customNick == null ? getPlayerName(name)
    : $"{getPlayerName(name)}{loc("ui/parentheses/space", { text = customNick })}"
}

function getGcRankProgress(progress, cfg, isGamercard) {
  let value = progress?.tointeger() ?? 0
  let expTable = getCurExpTable(cfg)
  return {
    isShown = !isGamercard || value >= 0
    value = value != -1 ? value : 1000
    tooltip = expTable
      ? nbsp.concat(decimalFormat(expTable.exp), "/", decimalFormat(expTable.rankExp))
      : "".concat(loc("ugm/total"), loc("ui/colon"), decimalFormat(cfg.exp))
  }
}

function getGcGold(gold) {
  let moneyInst = Cost(0, gold)
  return {
    text = moneyInst.toStringWithParams({ isGoldAlwaysShown = true, needIcon = false })
    tooltip = "\n".concat(colorize("activeTextColor", moneyInst.toStringWithParams({ isGoldAlwaysShown = true })),
      loc("mainmenu/gold"))
  }
}

function getGcBalance(balance) {
  let moneyInst = Cost(balance)
  return {
    text = moneyInst.toStringWithParams({ isWpAlwaysShown = true, needIcon = false })
    tooltip = "\n".concat(colorize("activeTextColor", moneyInst.toStringWithParams({ isWpAlwaysShown = true })),
      loc("mainmenu/warpoints"), getCurrentBonusesText(boosterEffectType.WP))
    hasBonusCommon = haveActiveBonusesByEffectType(boosterEffectType.WP, false)
    hasBonusPersonal = haveActiveBonusesByEffectType(boosterEffectType.WP, true)
  }
}

let getGcFreeExp = @(freeExp) {
  tooltip = "\n".concat(colorize("activeTextColor", Balance(0, 0, freeExp).toStringWithParams({ isFrpAlwaysShown = true })),
    loc("currency/freeResearchPoints/desc"), getCurrentBonusesText(boosterEffectType.RP))
  hasBonusCommon = haveActiveBonusesByEffectType(boosterEffectType.RP, false)
  hasBonusPersonal = haveActiveBonusesByEffectType(boosterEffectType.RP, true)
  hasDiscount = getDiscount("changeExp")
}

function getGcPremium() {
  let expire = getRemainingPremiumTime()
  return expire > 0
    ? { image = "#ui/gameuiskin#sub_premiumaccount.svg",
        tooltip = loc("ui/colon").concat(loc("charServer/entitlement/PremiumAccount"), time.getExpireText(expire)) }
    : { image = "#ui/gameuiskin#sub_premium_noactive.svg", tooltip = loc("mainmenu/noPremium") }
}


function getGcAvatar(icon) {
  if ((icon ?? "") == "")
    return null
  let { getIconPath, getConfig } = bhvAvatar.getCurParams()
  let { size = 1.0, pos = null } = getConfig()?[icon]
  return {
    image = getIconPath(icon)
    x = pos?.x ?? 0.0
    y = pos?.y ?? 0.0
    size = clamp(size == 0 ? 1.0 : size, 0.01, 1.0)
  }
}

function getGcUserlog() {
  let newLogsCount = check_new_user_logs().len()
  return {
    isNew = newLogsCount > 0
    tooltip = newLogsCount > 0 ? format(loc("userlog/new_messages"), newLogsCount) : loc("userlog/no_new_messages")
  }
}


function getGcButtons(cfg) {
  let canSpendGold = hasFeature("SpendGold")
  let canBuyPremium = hasFeature("EnablePremiumPurchase")
  let inMenu = isInMenu.get()
  let hasClanTag = (cfg?.clanTag ?? "") != ""
  let shown = {
    gc_clanTag = hasClanTag
    gc_profile = true
    gc_contacts = true
    gc_chat_btn = gchat_is_enabled() && hasMenuChat.get()
    gc_shop = inMenu && canSpendGold
    gc_eagles = canSpendGold
    gc_warpoints = true
    gc_PremiumAccount = hasFeature("showPremiumAccount") && ((canSpendGold && canBuyPremium) || havePremium.get())
    gc_BattlePassProgress = true
    gc_dropdown_premium_button = canBuyPremium
    gc_dropdown_shop_eagles_button = canSpendGold
    gc_free_exp = canSpendGold
    gc_items_shop_button = isItemsManagerEnabled() && inMenu && hasFeature("ItemsShop")
    gc_online_shop_button = hasFeature("OnlineShopPacks")
    gc_clanAlert = getUnseenCandidatesCount() > 0
    gc_invites_btn = !is_gdk || hasFeature("XboxCrossConsoleInteraction")
    gc_userlog_btn = true
    gc_manual_unlocks_unseen = inMenu
  }
  let active = {
    gc_clanTag = hasClanTag && inMenu
    gc_chat_btn = hasMenuChat.get() && isChatEnabled()
    gc_free_exp = canSpendGold && inMenu
    gc_warpoints = canSpendGold && inMenu
    gc_eagles = canSpendGold && inMenu
    gc_PremiumAccount = canSpendGold && canBuyPremium && inMenu
    gc_BattlePassProgress = canSpendGold && inMenu
  }
  return shown.map(@(isShown, id) { isShown, isActive = isShown && (active?[id] ?? true) })
}

function mkGamercardView(cfg = null) {
  cfg = cfg ?? getProfileInfo()
  let friendsOnline = getFriendsOnlineNum()
  let prestige = cfg?.prestige
  return {
    isShown = hasFullLoginState.get()
    name = getGcName(cfg?.name, cfg)
    profileTooltip = locByVendor("mainmenu/btnProfile")
    avatar = getGcAvatar(cfg?.icon)
    titleLogo = getTitleLogo(clamp(to_pixels("@titleLogoPlateHeight").tointeger(), 64, 128))
    rank = (cfg?.rank ?? "").tostring()
    prestigeImage = prestige == null ? "" : $"#ui/gameuiskin#prestige{prestige}"
    rankProgress = getGcRankProgress(cfg?.rankProgress, cfg, true)
    clanTag = checkClanTagForDirtyWords((cfg?.clanTag ?? "").tostring())
    balance = getGcBalance(cfg?.balance ?? 0)
    gold = getGcGold(cfg?.gold ?? 0)
    freeExp = getGcFreeExp(cfg?.free_exp ?? 0)
    premium = getGcPremium()
    hasBattlePass = hasBattlePass.get()
    userlog = getGcUserlog()
    friendsOnline = friendsOnline > 0 ? friendsOnline.tostring() : ""
    contactsTooltip = format(locByVendor("contacts/friends_online"), friendsOnline)
    buttons = getGcButtons(cfg)
    versionText = format(loc("mainmenu/version"), get_game_version_str())
  }
}

function updateGamercardView(cfg = null) {
  let view = mkGamercardView(cfg)
  gamercardView.set(view)
  setGamercardCounters({ hasClanAlert = view.buttons.gc_clanAlert.isShown, hasNewInvites = invitesAmount.get() > 0 })
  return view
}

isInMenu.subscribe(@(_) updateGamercardView())

return freeze({
  getGcAvatar
  getGcName
  getGcRankProgress
  getGcGold
  getGcBalance
  getGcFreeExp
  getGcPremium
  getGcUserlog
  getGcButtons
  updateGamercardView
})
