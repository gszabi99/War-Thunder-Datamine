from "dagor.workcycle" import defer
import "%scripts/g_listener_priority.nut" as g_listener_priority
from "%scripts/squads/squadManager.nut" import g_squad_manager
from "%scripts/sqDagui/daguiUtil.nut" import toPixels
from "%sqStdLibs/helpers/handyman.nut" import handyman
from "%scripts/chat/chatStates.nut" import chatStatesCanUseVoice
from "%scripts/clans/clanState.nut" import myClanInfo
from "%sqStdLibs/helpers/subscriptions.nut" import subscribe_handler
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "chat" import get_option_voicechat
from "%scripts/dagui_library.nut" import *
import "%scripts/squads/voiceChatTalkers.nut" as getVoiceChatTalkers

let elemModelType = require("%scripts/sqDagui/elemUpdater/elemModelType.nut")
let elemViewType = require("%scripts/sqDagui/elemUpdater/elemViewType.nut")

const MAX_VOICE_ELEMS_IN_GC = 2
let hasTalker = @(talkers) talkers.findvalue(@(name) name != null) != null

elemModelType.addTypes({
  VOICE_CHAT = {

    init = @() subscribe_handler(this, g_listener_priority.DEFAULT_HANDLER)

    onEventVoiceChatStatusUpdated = @(_p) this.notify([])
    onEventSquadStatusChanged = @(_p) this.notify([])
    onEventVoiceChatOptionUpdated = @(_p) this.notify([])
    onEventSquadDataUpdated = @(_p) this.notify([])
    onEventClanInfoUpdate = @(_p) this.notify([])
  }
})


elemViewType.addTypes({
  VOICE_CHAT = {
    model = elemModelType.VOICE_CHAT

    updateView = function(obj, _params) {
      if (!hasFullLoginState.get())
        return

      let nestObj = obj.getParent().getParent()
      if (!checkObj(nestObj))
        return

      let myClanInfoV = myClanInfo.get()
      let isWidgetVisible = nestObj.getFinalProp("isClanOnly") != "yes" ||
        (get_option_voicechat()
         && chatStatesCanUseVoice()
         && !g_squad_manager.isInSquad()
         && !!myClanInfoV)
      nestObj.show(isWidgetVisible)

      if (!isWidgetVisible)
        return

      let childRequired = g_squad_manager.isInSquad() ? g_squad_manager.getSMMaxSquadSize()
        : myClanInfoV != null ? myClanInfoV.mlimit
        : 0

      let talkers = getVoiceChatTalkers()
      if (obj.childrenCount() < childRequired) {
        if (hasTalker(talkers))
          defer(function() {
            if (this == null || !obj.isValid())
              return

            this.fillContainer(obj, childRequired)
            this.updateMembersView(obj, nestObj, getVoiceChatTalkers())
          }.bindenv(this))
      }
      else
        this.updateMembersView(obj, nestObj, talkers)
    }

    updateMembersView = function(obj, nestObj, talkers) {
      for (local idx = 0; idx < obj.childrenCount(); idx++) {
        let memberObj = obj.getChild(idx)
        if (!checkObj(memberObj))
          continue
        let name = talkers?[idx]
        memberObj.fade = name == null ? "out" : "in"
        if (name != null)
          memberObj.findObject("users_name").setValue(name)
      }

      let emptyVoiceObj = nestObj.findObject("voice_chat_no_activity")
      if (checkObj(emptyVoiceObj))
        emptyVoiceObj.fade = hasTalker(talkers) ? "out" : "in"
    }

    fillContainer = function(obj, childRequired) {
      let data = handyman.renderCached("%gui/chat/voiceChatElement.tpl",
        { voiceChatElement = array(childRequired, const {}) })
      obj.getScene().replaceContentFromText(obj, data, data.len(), this)

      let heightEnd = obj.getParent().getFinalProp("isSmall") == "yes"
        ? toPixels(get_cur_gui_scene(), "1@gamercardHeight") /
            MAX_VOICE_ELEMS_IN_GC
        : toPixels(get_cur_gui_scene(), "1@voiceChatBaseIconHeight") +
            toPixels(get_cur_gui_scene(), "1@blockInterval")

      for (local i = 0; i < obj.childrenCount(); i++)
        obj.getChild(i)["height-end"] = heightEnd.tointeger().tostring()
    }
  }
})

return freeze({})
