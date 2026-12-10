import "%scripts/time.nut" as time
import "%sqStdLibs/helpers/u.nut" as u
from "%scripts/sqDagui/framework/gui_handlers.nut" import register_gui_handler, get_gui_handler
from "%scripts/baseGuiHandlerWT.nut" import BaseGuiHandlerWT
from "%scripts/sqDagui/framework/handlerType.nut" import handlerType
from "%scripts/sqDagui/daguiUtil.nut" import select_editbox
from "gameplayBinding" import isInFlight
from "%scripts/options/optionsExt.nut" import set_option, get_option
from "%scripts/options/optionsExtNames.nut" import USEROPT_COMPLAINT_CATEGORY, USEROPT_BAN_PENALTY, USEROPT_BAN_TIME
from "%scripts/user/remapNick.nut" import getPlayerName
from "%scripts/dargScreenBridge.nut" import locText, mkComboItems
from "%scripts/user/complaints.nut" import cacheComplaintOnUser
from "%scripts/contacts/contactsActions.nut" import find_contact_by_name_and_do
from "%scripts/contacts/contactsInfo.nut" import getPlayerFullName, colorizeWhitePsnIcon
from "%scripts/chat/chatLatestThreads.nut" import getChatThreadsList
from "%scripts/chat/chatUtils.nut" import getPlayerTag
from "%sqStdLibs/helpers/net_errors.nut" import script_net_assert_once
from "%sqStdLibs/helpers/subscriptions.nut" import add_event_listener
from "string" import format
from "%sqStdLibs/helpers/daguiString.nut" import clearBorderSymbolsMultiline
from "guiOptions" import get_gui_option
from "mission" import get_game_mode, get_local_mplayer
from "multiplayer" import get_mp_session_id_str
from "%scripts/dagui_natives.nut" import send_complaint_by_uid, myself_can_devoice, gchat_raw_command, gchat_escape_target, myself_can_ban, set_char_cb, send_complaint
  , get_game_mode_name, send_complaint_by_nick, char_ban_user
from "%scripts/dagui_library.nut" import *
from "%scripts/utils_sa.nut" import save_to_json
from "%scripts/options/optionsCtors.nut" import create_option_list
from "types" import Table
from "%scripts/penitentiary/tribunal.nut" import getCategoryLnk, getComplaintWndCategories, getReportCategory
from "%scripts/tasker.nut" import addTask
from "eventbus" import eventbus_send, eventbus_subscribe
from "%scripts/baseGuiHandlerManagerWT.nut" import canOpenBattleDargModal

let { handlersManager } = require("%scripts/baseGuiHandlerManagerWT.nut")
let { tribunal } = require("%scripts/penitentiary/tribunal.nut")

const MIN_COMMENT_LEN = 10

let chatLogToString = function(chatLog) {
  if (!u.isTable(chatLog)) {
    script_net_assert_once("Chatlog value is not a table", "Invalid type of chatlog")
    return ""
  }

  local res = save_to_json(chatLog)
  local size = res.len()
  local idx = 0
  while (size > 29300)
    size -= save_to_json(chatLog.chatLog[idx++]).len() + 1
  if (idx > 0) {
    chatLog.chatLog = chatLog.chatLog.slice(idx)
    res = save_to_json(chatLog)
  }
  return res
}

function getComplaintChatText(pInfo, chatLog) {
  if (chatLog?.chatLog == null)
    return ""
  let uid = pInfo.userId.tointeger()
  let messages = chatLog.chatLog.map(function(l) {
    if (to_integer_safe(l.fromUid, 0, false) != uid)
      return null
    let fullName = getPlayerFullName(getPlayerName(l.from), getPlayerTag(l.from))
    let messageTime = l?.time ?? 0
    return "\n".join(l.msgs.map(@(msg) $"{messageTime > 0 ? time.secondsToString(messageTime, false) : ""} {fullName}: {msg}"))
  })
  return "\n".join(messages, true)
}


function mkComplaintData(pInfo, chatLog, reportContext) {
  let reportedContentTexts = { chat = "", clanName = "", clanDesc = "" }
  let gameMode = "".concat("GameMode = ", loc(format("multiplayer/%sMode", get_game_mode_name(get_game_mode()))))
  local location = gameMode
  if (chatLog != null) {
    if ("roomId" in pInfo && "roomName" in pInfo && pInfo.roomName != "")
      location = "".concat("Main Chat, Channel = ", pInfo.roomName, " (", pInfo.roomId, ")")
    else
      location = $"In-game Chat; {gameMode}"
  }

  let pName = getPlayerName(pInfo?.playerName ?? pInfo.name)
  local clanTag
  local clanInfo = ""
  if ("clanData" in pInfo) {
    let clanData = pInfo.clanData
    clanTag = ("tag" in clanData) ? clanData.tag : null

    clanInfo = "".concat(("id" in clanData ? $"clan id = {clanData.id}\n" : ""),
              ("tag" in clanData ? $"clan tag = {clanData.tag}\n" : ""),
              ("name" in clanData ? $"clan name = {clanData.name}\n" : ""),
              ("slogan" in clanData ? $"clan slogan = {clanData.slogan}\n" : ""),
              ("desc" in clanData ? $"clan description = {clanData.desc}" : ""))
    reportedContentTexts.clanName = " ".join([clanData?.tag, clanData?.name], true)
    reportedContentTexts.clanDesc = "\n".join([clanData?.slogan, clanData?.desc], true)
  }
  clanTag = clanTag || (("clanTag" in pInfo && pInfo.clanTag != "") ? pInfo.clanTag : null)
  let res = { pInfo, chatLog = chatLog ?? {}, location, clanInfo, reportedContentTexts,
    targetName = clanTag ? ($"{clanTag} {pName}") : pName }.__update(getComplaintWndCategories(reportContext))
  reportedContentTexts.chat = getComplaintChatText(pInfo, res.chatLog)
  return res
}

let getReportedContentText = @(data, categoryId)
  data.reportedContentTexts?[getReportCategory(categoryId).reportedContent] ?? ""

function isComplaintCommentRequired(data, categoryId) {
  let { reportedContent, isCommentRequired } = getReportCategory(categoryId)
  return isCommentRequired || (reportedContent != "" && (data.reportedContentTexts?[reportedContent] ?? "") == "")
}

function collectThreadListForTribunal() {
  let threads = []
  foreach (t in getChatThreadsList()) {
    threads.append({  tags      = t.getFullTagsString(),
                      title     = t.title,
                      numPosts  = t.numPosts,
                      owner     = t.getOwnerText()       })
  }
  return threads
}

function collectUserDetailsForTribunal(src) {
  let res = {};

  if (src != null) {
    foreach (key in ["kills", "teamKills", "name", "clanTag", "groundKills", "awardDamage", "navalKills", "exp", "deaths"]) {
      res[key] <- ((key in src) && (src[key] != null)) ? src[key] : "<N/A>";
    }
    res["uid"] <- src?.userId ?? "<N/A>" 
  }

  return res;
}


function sendComplaintRequest(data, categoryId, user_comment) {
  if (user_comment.len() < MIN_COMMENT_LEN && isComplaintCommentRequired(data, categoryId)) {
    showInfoMsgBox(loc("msg/complain/needDetailedComment"), "need_text")
    return -1
  }

  let { pInfo, chatLog } = data
  let category = getCategoryLnk(categoryId)
  let details = save_to_json({
    own      = collectUserDetailsForTribunal(get_local_mplayer()),
    offender = collectUserDetailsForTribunal(pInfo),
    chats    = collectThreadListForTribunal()
  });

  chatLog.location <- data.location
  chatLog.clanInfo <- data.clanInfo
  let strChatLog = chatLogToString(chatLog)

  log($"Send complaint {category} ({categoryId}): \ncomment = {user_comment}, \nchatLog = {strChatLog}, \ndetails = {details}")
  log("pInfo:")
  debugTableData(pInfo)

  local taskId = -1
  if (("userId" in pInfo) && pInfo.userId)
    taskId = send_complaint_by_uid(pInfo.userId, category, user_comment, strChatLog, details)
  else if ("name" in pInfo)
    taskId = send_complaint_by_nick(pInfo.name, category, user_comment, strChatLog, details)
  else
    taskId = send_complaint(pInfo.id, category, user_comment, strChatLog, details)
  if (taskId >= 0) {
    let sesId = get_mp_session_id_str()
    let sessionId = sesId != "" ? sesId  : null
    let uid = pInfo?.uid ?? pInfo?.userId ?? pInfo.playerName
    cacheComplaintOnUser(uid, sessionId)
  }
  return taskId
}

let canBan = @() myself_can_devoice() || myself_can_ban()


function sendBanRequest(uid, playerName, comment, chatLog, optionsList, values) {
  foreach (idx, opt in optionsList)
    set_option(opt.type, values[idx], opt)
  let duration = get_gui_option(USEROPT_BAN_TIME)
  let category = getCategoryLnk(get_gui_option(USEROPT_COMPLAINT_CATEGORY))
  let penalty =  get_gui_option(USEROPT_BAN_PENALTY)

  log(format("%s user: %s, for %s, for %d sec.\n comment: %s",
                     penalty, playerName, category, duration, comment))
  return char_ban_user(uid, duration, "", category, penalty,
                       comment, ""  , chatLogToString(chatLog ?? {}))
}

function reauthBannedPlayer(playerName) {
  log($"[IRC] sending /reauth {playerName}")
  gchat_raw_command($"reauth {gchat_escape_target(playerName)}")
}


local battleReportSend = null

local battleOpenCount = 0


local battleTaskOpenId = null

function onBattleReportSent(openId) {
  if (openId != battleOpenCount)
    return
  battleReportSend = null
  eventbus_send("complainWnd.sent", {})
}


add_event_listener("CloseBattleDargModals", function(_) {
  battleOpenCount++
  onBattleReportSent(battleOpenCount)
})

function addBattleTask(openId, taskId, onSuccess) {
  function onDone() {
    if (battleTaskOpenId == openId)
      battleTaskOpenId = null
  }
  let options = { showProgressBox = true, progressBoxText = loc("charServer/send") }
  if (addTask(taskId, options, function() { onDone(); onSuccess() }, @(_) onDone()))
    battleTaskOpenId = openId
}

function openBattleComplaint(pInfo, reportContext, cLog) {
  battleOpenCount++
  let openId = battleOpenCount
  let data = mkComplaintData(pInfo, cLog, reportContext)
  battleReportSend = function(values, comment) {
    let categoryId = data.values[values[0]]
    addBattleTask(openId, sendComplaintRequest(data, categoryId, comment), @() onBattleReportSent(openId))
  }
  eventbus_send("complainWnd.open", {
    openId
    title = loc("mainmenu/btnComplain")
    targetName = data.targetName
    options = [{ id = "complaint_category", name = loc("options/complaint_category"), value = 0,
      items = data.items.map(@(item, idx) {
        text = locText(item)
        reportedText = getReportedContentText(data, data.values[idx])
      }) }]
  })
}

function openBattleBan(player, cLog) {
  battleOpenCount++
  let openId = battleOpenCount
  let playerName = player?.name ?? ""
  let optionsList = [USEROPT_COMPLAINT_CATEGORY, USEROPT_BAN_PENALTY, USEROPT_BAN_TIME].map(@(o) get_option(o))
  battleReportSend = function(values, comment) {
    if (!canBan())
      return
    if (comment.len() < MIN_COMMENT_LEN) {
      showInfoMsgBox(loc("msg/complain/needDetailedComment"), "need_text")
      return
    }
    addBattleTask(openId, sendBanRequest(player.uid, playerName, comment, cLog, optionsList, values), function() {
      reauthBannedPlayer(playerName)
      onBattleReportSent(openId)
    })
  }
  let clanTag = player?.clanTag ?? ""
  eventbus_send("complainWnd.open", {
    openId
    title = loc("contacts/moderator_ban/title")
    targetName = "".concat(clanTag.len() > 0 ? $"{clanTag} " : "", getPlayerName(playerName))
    options = optionsList.map(@(o) { id = o.id, name = loc($"options/{o.id}"), value = o.value,
      items = mkComboItems(o.items) })
  })
}


eventbus_subscribe("complainWnd.send", function(p) {
  if (p?.openId == battleOpenCount && p.openId != battleTaskOpenId)
    battleReportSend?(p.values, clearBorderSymbolsMultiline(p.comment))
})

eventbus_subscribe("complainWnd.close", function(p) {
  if (p?.openId == battleOpenCount)
    battleReportSend = null
})

local banLookupCount = 0

let openDaguiBan = @(player, cLog) handlersManager.loadHandler(get_gui_handler("BanHandler"), { player, chatLog = cLog })

function gui_modal_ban(playerInfo, cLog = null) {
  
  if (isInFlight()) {
    if (playerInfo == null || !canBan() || !canOpenBattleDargModal())
      return
    if ((playerInfo?.uid ?? "") != "") {
      openBattleBan(playerInfo, cLog)
      return
    }
    let name = playerInfo?.name ?? ""
    banLookupCount++
    let lookup = banLookupCount
    let openCount = battleOpenCount
    
    let isCurrent = @() lookup == banLookupCount && openCount == battleOpenCount && isInFlight()
    let taskId = find_contact_by_name_and_do(name, @(contact) contact == null || !isCurrent() || !canOpenBattleDargModal()
      ? null : openBattleBan(contact, cLog))
    if (taskId != null && taskId < 0)
      showInfoMsgBox(loc("chat/error/item-not-found", { nick = getPlayerName(name) }), "incorrect_user")
    return
  }
  openDaguiBan(playerInfo, cLog)
}

function gui_modal_complain(playerInfo, reportContext, cLog = null) {
  if (!tribunal.canComplaint())
    return

  if (isInFlight()) {
    if (canOpenBattleDargModal() && playerInfo instanceof Table)
      openBattleComplaint(playerInfo, reportContext, cLog)
    return
  }
  handlersManager.loadHandler(get_gui_handler("ComplainHandler"),
    { pInfo = playerInfo, chatLog = cLog, reportContext })
}

let BanHandler = class (BaseGuiHandlerWT) {
  sceneBlkName = "%gui/complain.blk"
  wndType = handlerType.MODAL

  player = null
  playerName = null
  optionsList = null
  chatLog = null

  function initScreen() {
    if (!this.scene || !this.player || !canBan())
      return this.goBack()

    this.playerName = (this.player?.name ?? "")
    if (!this.player?.uid) {
      this.taskId = find_contact_by_name_and_do(this.playerName, Callback(this.onPlayerFound, this))
      if (this.taskId != null && this.taskId < 0) {
        this.notFoundPlayerMsg()
        return
      }
    }

    let titleObj = this.scene.findObject("complaint_title")
    if (checkObj(titleObj))
      titleObj.setValue(loc("contacts/moderator_ban/title"))

    let nameObj = this.scene.findObject("complain_text")
    if (checkObj(nameObj))
      nameObj.setValue($"{loc("clan/nick")}{loc("ui/colon")}")

    let clanTag = (this.player?.clanTag ?? "")
    let targetObj = this.scene.findObject("complain_target")
    if (checkObj(targetObj))
      targetObj.setValue(colorizeWhitePsnIcon("".concat((clanTag.len() > 0 ? ($"{clanTag} ") : ""), getPlayerName(this.playerName))))

    let options = [
      USEROPT_COMPLAINT_CATEGORY,
      USEROPT_BAN_PENALTY,
      USEROPT_BAN_TIME
    ]
    this.optionsList = []
    foreach (o in options)
      this.optionsList.append(get_option(o))

    let optionsBox = this.scene.findObject("options_rows_div")
    let objForClones = optionsBox.getChild(0)
    for (local i = 1; i <= this.optionsList.len(); i++) {
      let idx = (i < this.optionsList.len()) ? i : 0
      let opt = this.optionsList[idx]
      local optRow = null
      if (idx == 0)
        optRow = objForClones
      else
        optRow = objForClones.getClone(optionsBox, this)

      optRow.findObject("option_name").setValue(loc($"options/{opt.id}"))
      let typeObj = optRow.findObject("option_list")
      let data = create_option_list(opt.id, opt.items, opt.value, null, false)
      this.guiScene.replaceContentFromText(typeObj, data, data.len(), this)
      typeObj.id = opt.id
    }

    this.onTypeChange()
    this.updateButtons()
  }

  function notFoundPlayerMsg() {
    this.msgBox("incorrect_user", loc("chat/error/item-not-found", { nick = getPlayerName(this.playerName) }),
        [
          ["ok", function() { this.goBack() } ]
        ], "ok")
  }

  function updateButtons() {
    let haveUid = this.player?.uid != null
    showObjById("info_loading", !haveUid, this.scene)
    showObjById("btn_send", haveUid, this.scene)
  }

  function onPlayerFound(contact) {
    if (!contact)
      return this.notFoundPlayerMsg()

    this.player = contact
    if (checkObj(this.scene))
      this.updateButtons()
  }

  onTypeChange = @() select_editbox(this.scene.findObject("complaint_text"))

  function onApply() {
    if (!canBan())
      return this.goBack()

    let comment = clearBorderSymbolsMultiline(this.scene.findObject("complaint_text").getValue())
    if (comment.len() < MIN_COMMENT_LEN) {
      this.msgBox("need_text", loc("msg/complain/needDetailedComment"),
        [["ok", function() {} ]], "ok")
      return
    }

    let uid = this.player?.uid
    if (!uid)
      return

    let scene = this.scene
    let values = this.optionsList.map(@(opt) scene.findObject(opt.id).getValue())
    this.taskId = sendBanRequest(uid, this.playerName, comment, this.chatLog, this.optionsList, values)
    if (this.taskId >= 0) {
      set_char_cb(this, this.slotOpCb)
      this.showTaskProgressBox(loc("charServer/send"))
      this.afterSlotOp = function() {
          reauthBannedPlayer(this.playerName)
          this.goBack()
        }
    }
  }
}
register_gui_handler("BanHandler", BanHandler)

let ComplainHandler = class (BaseGuiHandlerWT) {
  optionsList = null
  data = null
  pInfo = null
  chatLog = null
  reportContext = ""
  scene = null
  task = ""
  wndType = handlerType.MODAL
  sceneBlkName = "%gui/complain.blk"
  compliantCategory = ""

  function initScreen() {
    if (!this.scene || !this.pInfo || !(this.pInfo instanceof Table))
      return this.goBack()

    this.data = mkComplaintData(this.pInfo, this.chatLog, this.reportContext)

    let titleObj = this.scene.findObject("complaint_title")
    if (checkObj(titleObj))
      titleObj.setValue(loc("mainmenu/btnComplain"))

    let nameObj = this.scene.findObject("complain_text")
    if (checkObj(nameObj))
      nameObj.setValue($"{loc("clan/nick")}{loc("ui/colon")}")
    let targetObj = this.scene.findObject("complain_target")
    if (checkObj(targetObj))
      targetObj.setValue(colorizeWhitePsnIcon(this.data.targetName))

    let typeObj = this.scene.findObject("option_list")
    let { items, values } = this.data
    let option = { id = "complaint_category", items, values, value = 0 }
    this.optionsList = [option]
    let data = create_option_list(option.id, option.items, option.value, null, false)
    this.guiScene.replaceContentFromText(typeObj, data, data.len(), this)
    typeObj.id = option.id

    this.onTypeChange()
  }

  function onTypeChange() {
    select_editbox(this.scene.findObject("complaint_text"))

    let option = this.optionsList[0]
    let cValue = this.scene.findObject(option.id).getValue()
    this.compliantCategory = (cValue in option.values) ? option.values[cValue] : option.values[0]
    let text = getReportedContentText(this.data, this.compliantCategory)
    let complaint_messages = this.scene.findObject("complaint_messages")
    complaint_messages.setValue(text)
    complaint_messages.show(text != "")
  }

  function onApply() {
    if (!this.isValid())
      return

    let user_comment = clearBorderSymbolsMultiline(this.scene.findObject("complaint_text").getValue())
    this.taskId = sendComplaintRequest(this.data, this.compliantCategory, user_comment)
    if (this.taskId >= 0) {
      set_char_cb(this, this.slotOpCb)
      this.showTaskProgressBox(loc("charServer/send"))
      this.afterSlotOp = this.goBack
    }
  }
}
register_gui_handler("ComplainHandler", ComplainHandler)

return freeze({
  gui_modal_ban
  gui_modal_complain
})
