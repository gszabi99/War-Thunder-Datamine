from "frp" import Computed
from "%appGlobals/login/loginState.nut" import hasFullLoginState
from "%appGlobals/squads/squadWidgetState.nut" import squadWidgetView
import "%rGui/chat/battleVoiceChat.nut" as battleVoiceChat
import "%rGui/chat/voiceChat.nut" as voiceChat

let talkers = Computed(@() hasFullLoginState.get() ? squadWidgetView.get().voiceTalkers : const [])
return freeze(battleVoiceChat.__merge({ children = @() voiceChat(talkers) }))
