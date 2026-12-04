from "frp" import Watched



let squadWidgetView = Watched({
  isShown = false
  isInTransition = false
  showVoice = false
  showCrossplay = false
  members = []
  voiceTalkers = []
  clanTalkers = null
})



let squadMemberCard = Watched(null)




let squadInvitesView = Watched({
  invites = []
  applications = []
  sizes = null
  receiveApplications = { value = false, isEnabled = false }
})

return freeze({ squadWidgetView, squadMemberCard, squadInvitesView })
