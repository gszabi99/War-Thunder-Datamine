from "%scripts/gamercard/gamercardView.nut" import getGcAvatar, getGcName, getGcRankProgress
from "%scripts/user/profileAppearance.nut" import getProfileAvatarFrameCfg
from "%scripts/user/profileShowcase.nut" import getShowcaseTitleView, getShowcaseView, trySetBestShowcaseMode
from "%scripts/user/avatars.nut" import getAvatarIconIdByUserInfo
from "%scripts/unlocks/unlocksState.nut" import getUnlockNameText
from "%scripts/clans/clanTextInfo.nut" import checkClanTagForDirtyWords, amendUGCText
from "%scripts/user/clanName.nut" import getMyClanTag, getMyClanName
from "%scripts/options/fonts.nut" import getCurrentFontType, fontTypes
from "%globalScripts/unlockConsts.nut" import UNLOCKABLE_TITLE
from "%scripts/user/userInfoStats.nut" import getPlayerSummary, getProfileSummaryRows
from "%scripts/clientState/localProfileDeprecated.nut" import loadLocalByAccount, saveLocalByAccount
from "%scripts/gameModes/gameModeManagerState.nut" import getCurrentShopDifficulty
from "%globalScripts/loc_helpers.nut" import locByVendor
import "%appGlobals/user/profileWndState.nut" as profileWnd
from "%scripts/unlocks/favoriteUnlocks.nut" import isUnlockFav, toggleUnlockFav
from "%scripts/user/medals/medalsHandler.nut" import getMedalsByCountry, getMedalDescView, loadMedalSelection,
  chooseMedal, saveMedalSelection
from "%scripts/countries/countriesCustomization.nut" import getCountryOverride
from "%scripts/user/serviceRecords/serviceRecordsHandler.nut" import convertUnitNameToSearchName, getShownUnits,
  getStatsColumns, defaultStatsSortBy, getStatColumnHeader, getStatsModes, loadSelectedRecordMode, saveSelectedRecordMode
from "%scripts/user/serviceRecords/serviceRecordsFilter.nut" import getUnitsStatsFiltersView, applyUnitsStatsFilterChange
from "%scripts/leaderboard/leaderboardHelpers.nut" import getLbItemCell
from "%scripts/options/countryFlagsPreset.nut" import getCountryIcon
from "%scripts/unit/unitInfoTexts.nut" import getUnitClassIco
from "%scripts/unit/unitInfo.nut" import getUnitName
from "%scripts/utils/genericTooltipTypes.nut" import getTooltipType
from "eventbus" import eventbus_subscribe, eventbus_send
from "%scripts/difficulty.nut" import g_difficulty
from "%scripts/dagui_library.nut" import *

let { shopCountriesList } = require("%scripts/shop/shopCountriesList.nut")


function getShowcaseScaleParams() {
  let maxHeight = to_pixels("sh - 1@maxAccountHeaderHeight - 1@frameFooterHeight - 1@bh - 10@sf/@pf").tofloat()
  let defShowcaseHeight = to_pixels("1@favoriteUnitShowcaseHeight")
  local headerAndPadHeight = to_pixels("1@profileHeaderH + 30@sf/@pf")
  local scale = 1
  local isSmallSize = false
  if (maxHeight < defShowcaseHeight + headerAndPadHeight) {
    isSmallSize = getCurrentFontType() == fontTypes.LARGE
    if (isSmallSize)
      headerAndPadHeight = to_pixels("1@smallProfileHeaderH + 15@sf/@pf")

    if (!isSmallSize || (maxHeight < defShowcaseHeight + headerAndPadHeight))
      scale = maxHeight / (defShowcaseHeight + headerAndPadHeight)
  }
  return { scale, isSmallSize }
}

function mkUserCardTerseInfo(userInfo, stats) {
  let terseInfo = {
    uid = stats?.uid
    schType = userInfo.shcType
    background = userInfo.background
    frame = userInfo.frame
    pilotIcon = getAvatarIconIdByUserInfo(userInfo)
    showcase = userInfo?.showcase ? clone userInfo.showcase : {}
  }
  trySetBestShowcaseMode(stats, terseInfo)
  return terseInfo
}


function getProfileHeaderView(player, terseInfo, p = {}) {
  let { isMyPage = false, ugcAllowed = false, externalIds = null, isMenuProfile = false } = p
  let { frameImagePath, framesCount } = getProfileAvatarFrameCfg(terseInfo?.frame ?? "")
  let background = (terseInfo?.background ?? "") == "" ? "profile_header_default" : terseInfo.background
  let pilotIcon = (terseInfo?.pilotIcon ?? "") == "" ? "cardicon_default" : terseInfo.pilotIcon
  let title = !isMenuProfile ? player.title : !(player?.titles.len() ?? 0) ? "no_titles"
    : player.title == "" ? "empty_title" : player.title
  let steamName = externalIds?.steamName ?? ""
  let { value, tooltip } = getGcRankProgress(player.rankProgress, player, false)
  let { prestige } = player
  return {
    name = getGcName(player.name, player)
    clanTag = isMyPage ? getMyClanTag() : checkClanTagForDirtyWords(player.clanTag)
    clanName = amendUGCText(isMyPage ? getMyClanName() : player.clanName, !ugcAllowed)
    title = title == "" ? "" : getUnlockNameText(UNLOCKABLE_TITLE, title)
    steamName = steamName == "" ? "" : $"{loc("profile/steamName")}{steamName}"
    avatar = isMenuProfile && terseInfo?.pilotIcon == null ? null : getGcAvatar(pilotIcon)
    frame = frameImagePath
    framesCount
    background = isMenuProfile && terseInfo?.background == null ? null : $"!ui/images/profile_headers/{background}"
    prestige
    prestigeTitle = prestige > 0 ? loc($"rank/prestige{prestige}") : ""
    rank = player.rank
    rankProgress = value / 1000.0
    rankTooltip = tooltip
  }
}

function getCurrentWndDifficulty() {
  let diffCode = loadLocalByAccount("wnd/diffMode", getCurrentShopDifficulty().diffCode)
  local diff = g_difficulty.getDifficultyByDiffCode(diffCode)
  if (!diff.isAvailable())
    diff = g_difficulty.ARCADE
  return diff.diffCode
}

let setCurrentWndDifficulty = @(mode = 0) saveLocalByAccount("wnd/diffMode", mode)

function getRecordsView(player) {
  let summary = getPlayerSummary(player)
  let modes = g_difficulty.types.filter(@(d) d.isAvailable())
    .map(@(d) { tabName = d.getLocName(), diffCode = d.diffCode,
      rows = getProfileSummaryRows(summary, d.diffCode).map(@(r) {
        isHeader = r?.isHeader ?? false
        text = r?.fmText ?? loc(r.locId)
        value = r?.value
      })
    })
  
  return { modes, curMode = getCurrentWndDifficulty() }
}


function getMedalsView(player, isOwnStats, initialCountry = null) {
  let { medals, totalText } = getMedalsByCountry(player, isOwnStats)
  let countries = shopCountriesList.filter(@(c) c in medals)
  let selected = loadMedalSelection(initialCountry)
  if ((initialCountry ?? "") != "" && countries.len() > 0) {
    selected.country = countries.contains(initialCountry) ? initialCountry : countries[0]
    saveMedalSelection(selected)
  }
  return {
    totalText
    countries = countries.map(@(country) {
      id = country
      text = loc(getCountryOverride(country))
      medals = medals[country].map(@(m) { id = m.id, image = m.image, unlocked = m.unlocked,
        search = $"{m.searchId}\n{m.searchName}" })
    })
    selected
  }
}




function getStatisticsView(unitsByMode, isOwnStats, query) {
  let { mode = null, sortBy = defaultStatsSortBy, isReverse = false, nameFilter = "", page = 0, perPage = 1,
    filterChange = null } = query
  
  if (filterChange != null)
    applyUnitsStatsFilterChange(filterChange.id, filterChange.typeName, filterChange.value)
  if (mode != null)
    saveSelectedRecordMode(mode)
  let filters = getUnitsStatsFiltersView()
  let { items, selIdx } = getStatsModes(mode ?? loadSelectedRecordMode())
  let curMode = items?[selIdx].id
  let columns = getStatsColumns(isOwnStats)
  let units = getShownUnits(unitsByMode?[curMode] ?? [], convertUnitNameToSearchName(nameFilter), sortBy, isReverse)
  let last = max(0, (units.len() - 1) / perPage)
  let cur = clamp(page, 0, last)
  return {
    modes = items
    curMode
    sortBy
    header = columns.map(getStatColumnHeader)
    rows = units.slice(cur * perPage, min(units.len(), (cur + 1) * perPage)).map(@(u, i) {
      pos = cur * perPage + i + 1
      countryIcon = getCountryIcon(u.country)
      rank = u.rank
      unitIcon = getUnitClassIco(u.name)
      name = getUnitName(u.name, true)
      tooltipId = getTooltipType("UNIT").getTooltipId(u.name)
      cells = columns.map(@(c) getLbItemCell(c.id, u[c.id], c.type))
    })
    page = { cur, last }
    filters
  }
}


function getUserCardView(player, terseInfo, p = {}) {
  let { isOwnProfile = false } = p
  let scaleParams = getShowcaseScaleParams()
  let header = getProfileHeaderView(player, terseInfo, p)
  let profileTitle = locByVendor("mainmenu/btnProfile")
  return {
    title = isOwnProfile ? profileTitle : " ".concat(profileTitle, header.name)
    header
    showcaseTitle = terseInfo == null ? null : getShowcaseTitleView(terseInfo, scaleParams)
    showcase = terseInfo == null ? null : getShowcaseView(player, terseInfo, scaleParams)
    scale = scaleParams.scale
    records = p?.records ?? getRecordsView(player)
    leaderboardUserId = to_integer_safe(player?.uid, -1, false)
  }
}

eventbus_subscribe("userCardWnd.mode", @(p) setCurrentWndDifficulty(p.diffCode))


eventbus_subscribe("userCardWnd.medal", function(p) {
  let { openId, country, id, needDesc = false, isChoice = false, favorite = false } = p
  let profile = profileWnd.get()
  let ownMedal = profile != null && profile.openId == openId && profile.sheet == "Medal"
  if (favorite && (!ownMedal || profile.inputBlocked))
    return
  if (isChoice)
    chooseMedal(country, id)
  if (!needDesc && !favorite)
    return
  let desc = getMedalDescView(id, ownMedal)
  if (desc == null)
    return
  if (ownMedal)
    desc.isFav <- favorite ? toggleUnlockFav(id) : isUnlockFav(id)
  eventbus_send("userCardWnd.medalDesc", { openId, id, desc })
})

return freeze({
  getCurrentWndDifficulty
  setCurrentWndDifficulty
  getShowcaseScaleParams
  mkUserCardTerseInfo
  getUserCardView
  getMedalsView
  getStatisticsView
})
