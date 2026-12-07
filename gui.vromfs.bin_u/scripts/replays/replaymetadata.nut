from "%globalScripts/decimalId.nut" import replayUserId, replayProfileId, replayPlayerId, legacyReplayUserId
import "%scripts/utils/datablockConverter.nut" as datablockConverter
import "%sqStdLibs/helpers/u.nut" as u
import "DataBlock" as DataBlock
from "%scripts/squads/squadState.nut" import isEqualSquadId
from "%scripts/matchingRooms/sessionLobbyState.nut" import getSessionLobbyPlayersInfo
from "%scripts/matchingRooms/sessionLobbyManager.nut" import setCustomPlayersInfo
from "matching.errors" import INVALID_SQUAD_ID
from "string" import split_by_chars
from "replays" import get_replay_info, is_replay_playing
from "mission" import get_mplayers_list, GET_MPLAYERS_LIST
from "%scripts/dagui_natives.nut" import mpstat_get_sort_func
from "%scripts/dagui_library.nut" import *
from "%globalScripts/playerStateConsts.nut" import *
from "%scripts/teamsConsts.nut" import Team

let { g_mplayer_param_type } = require("%scripts/mplayerParamType.nut")

local curReplayPlayersMatchingInfo = null

function buildReplayMpTable(replayPath) {
  let res = []

  let replayInfo = get_replay_info(replayPath)
  let commentsBlk = replayInfo?.comments
  if (!commentsBlk)
    return res
  let playersBlkList = commentsBlk.getAllByName("player")
  if (!playersBlkList.len())
    return res

  let gameType = replayInfo?.gameType ?? 0
  let authorUserId = replayUserId(commentsBlk?.authorUserId)
  let authorBlk = u.search(playersBlkList, @(v) authorUserId != null && replayUserId(v?.userId) == authorUserId)
  let authorSquadId = authorBlk?.squadId ?? INVALID_SQUAD_ID

  foreach (slot, b in playersBlkList) {
    let { userId, isBot } = replayPlayerId(b, slot, commentsBlk)
    if (userId == null)
      continue
    if ((b?.name ?? "") == "" && (b?.nick ?? "") == "")
      continue

    let mplayer = {
      userId = legacyReplayUserId(userId)
      name = b?.name ?? ""
      clanTag = b?.clanTag ?? ""
      team = b?.team ?? Team.none
      state = PLAYER_HAS_LEAVED_GAME
      isLocal = userId == authorUserId
      isInHeroSquad = isEqualSquadId(b?.squadId, authorSquadId)
      isBot
      squadId = b?.squadId ?? INVALID_SQUAD_ID
      autoSquad = b?.autoSquad ?? true
      kills = b?.kills ?? b?.airKills ?? 0
    }

    if (mplayer.name == "") {
      let parts = split_by_chars(b?.nick ?? "", " ")
      let hasClanTag = parts.len() == 2
      mplayer.clanTag = hasClanTag ? parts[0] : ""
      mplayer.name    = hasClanTag ? parts[1] : parts[0]
    }

    if (mplayer?.isBot && mplayer?.name.indexof("/") != null)
      mplayer.name = loc(mplayer.name)

    foreach (p in g_mplayer_param_type.types)
      if (!(p.id in mplayer) && p != g_mplayer_param_type.UNKNOWN)
        mplayer[p.id] <- b?[p.id] ?? p?.defVal

    res.append(mplayer)
  }

  res.sort(mpstat_get_sort_func(gameType))
  return res
}

function saveReplayScriptCommentsBlk(blk) {
  blk.uiScriptsData = DataBlock()
  blk.uiScriptsData.playersInfo = datablockConverter.dataToBlk(getSessionLobbyPlayersInfo())
}

function updateReplayMatchingPlayersInfoFromMplayerList(force = false) {
  if (!is_replay_playing())
    return

  let curPlayersInfo = getSessionLobbyPlayersInfo()
  if (curPlayersInfo.len() != 0 && !(curPlayersInfo.findvalue(@(_) true)?.isFromMplayersList ?? false))
    return
  let mplayers = {}
  foreach (p in get_mplayers_list(GET_MPLAYERS_LIST, true)) {
    let id = legacyReplayUserId(replayProfileId(p, p?.id))
    if (id != null)
      mplayers[id] <- p
  }
  if (!force && curPlayersInfo.len() == mplayers.len() && mplayers.findindex(@(_, id) id not in curPlayersInfo) == null)
    return
  let playersInfo = {}
  foreach (userId, mplayer in mplayers) {
    playersInfo[userId] <- {
      id = userId
      team = mplayer?.team
      name = mplayer?.name
      clanTag = mplayer?.clanTag
      squad = mplayer?.squadId ?? INVALID_SQUAD_ID
      auto_squad = !!(mplayer?.autoSquad ?? true)
      crafts_info = curReplayPlayersMatchingInfo?[userId].crafts_info
      mrank = curReplayPlayersMatchingInfo?[userId]?.mrank ?? 0
      isFromMplayersList = true
    }
  }

  setCustomPlayersInfo(playersInfo)
}

function readSavedPlayer(child, id) {
  let copy = DataBlock()
  copy.setFrom(child)
  copy.removeParam("id")
  let player = datablockConverter.blkToData(copy)
  player.id <- id
  return player
}

function readReplayPlayerBlocks(blk, readRow) {
  let res = {}
  for (local i = 0; i < (blk?.blockCount() ?? 0); i++) {
    let child = blk.getBlock(i)
    let name = child.getBlockName()
    let key = datablockConverter.integerKeyText(name) ?? name
    let id = legacyReplayUserId(key)
    if (id == null || (id in res && key != replayUserId(id)))
      continue
    res[id] <- readRow(child, id)
  }
  return res
}

function restoreReplayScriptCommentsBlk(replayPath, force = false) {
  
  let commentsBlk = get_replay_info(replayPath)?.comments
  let playersInfo = readReplayPlayerBlocks(commentsBlk?.uiScriptsData.playersInfo, readSavedPlayer)
  curReplayPlayersMatchingInfo = readReplayPlayerBlocks(commentsBlk?.matchingInfo, @(child, _) datablockConverter.blkToData(child))
  if (playersInfo.len() > 0) {
    setCustomPlayersInfo(playersInfo)
    return
  }

  
  updateReplayMatchingPlayersInfoFromMplayerList(force)
}

registerForNativeCall("save_replay_script_comments_blk", @(blk) saveReplayScriptCommentsBlk(blk))

return freeze({
  buildReplayMpTable
  saveReplayScriptCommentsBlk
  restoreReplayScriptCommentsBlk
  updateReplayMatchingPlayersInfoFromMplayerList
})
