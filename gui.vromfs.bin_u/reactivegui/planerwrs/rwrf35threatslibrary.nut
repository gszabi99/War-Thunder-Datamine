import "%rGui/rwrSetting.nut" as rwrSetting
from "%rGui/globals/ui_library.nut" import *

let ThreatType = {
  AI = 0,
  AAA = 1,
  SAM = 2,
  SHIP = 3,
  WEAPON = 4
}

let directionGroups = [
  { text = "F",   originalName = "hud/rwr_threat_ai",       type = ThreatType.AI },
  { text = "A",   originalName = "hud/rwr_threat_attacker",  type = ThreatType.AI },
  { text = "21",  originalName = "M21",  type = ThreatType.AI },
  { text = "23",  originalName = "M23",  type = ThreatType.AI },
  { text = "25",  originalName = "M25",  type = ThreatType.AI },
  { text = "29",  originalName = "M29",  type = ThreatType.AI },
  { text = "31",  originalName = "M31",  type = ThreatType.AI },
  { text = "34",  originalName = "S34",  type = ThreatType.AI },
  { text = "30",  originalName = "S30",  type = ThreatType.AI },
  { text = "S35", originalName = "S35",  type = ThreatType.AI },
  { text = "27",  originalName = "S27",  type = ThreatType.AI },
  { text = "24",  originalName = "S24",  type = ThreatType.AI },
  { text = "F4",  originalName = "F4",   type = ThreatType.AI },
  { text = "F5",  originalName = "F5",   type = ThreatType.AI },
  { text = "14",  originalName = "F14",  type = ThreatType.AI },
  { text = "15",  originalName = "F15",  type = ThreatType.AI },
  { text = "16",  originalName = "F16",  type = ThreatType.AI },
  { text = "18",  originalName = "F18",  type = ThreatType.AI },
  { text = "22",  originalName = "F22",  type = ThreatType.AI },
  { text = "35",  originalName = "F35",  type = ThreatType.AI },
  { text = "HR",  originalName = "HRR",  type = ThreatType.AI },
  { text = "E2K", originalName = "E2K",  type = ThreatType.AI },
  { text = "T",   originalName = "TRF",  type = ThreatType.AI },
  { text = "20",  originalName = "M2K",  type = ThreatType.AI },
  { text = "RFL", originalName = "RFL",  type = ThreatType.AI },
  { text = "39",  originalName = "J39",  type = ThreatType.AI },
  { text = "37",  originalName = "J37",  type = ThreatType.AI },
  { text = "JF",  originalName = "J17",  type = ThreatType.AI },
  { text = "JH7", originalName = "JH7",  type = ThreatType.AI },
  { text = "Z23", originalName = "Z23",  type = ThreatType.AI },
  { text = "PD",  originalName = "hud/rwr_threat_pd",  type = ThreatType.AI },
  { text = "2",   originalName = "S75",  type = ThreatType.SAM },
  { text = "3",   originalName = "S125", type = ThreatType.SAM },
  { text = "5",   originalName = "S200", type = ThreatType.SAM },
  { text = "6",   originalName = "BUK",  type = ThreatType.SAM },
  { text = "8",   originalName = "93",   type = ThreatType.SAM },
  { text = "10",  originalName = "S10",  type = ThreatType.SAM },
  { text = "11",  originalName = "S11",  type = ThreatType.SAM },
  { text = "15",  originalName = "9K3",  type = ThreatType.SAM },
  { text = "19",  originalName = "2S6",  type = ThreatType.SAM },
  { text = "22",  originalName = "S1",   type = ThreatType.SAM },
  { text = "RO",  originalName = "RLD",  type = ThreatType.SAM },
  { text = "CR",  originalName = "CRT",  type = ThreatType.SAM },
  { text = "AD",  originalName = "ADS",  type = ThreatType.SAM },
  { text = "AR",  originalName = "ASR",  type = ThreatType.SAM },
  { text = "HK",  originalName = "hud/rwr_threat_hawk",  type = ThreatType.SAM },
  { text = "PT",  originalName = "PRT",  type = ThreatType.SAM },
  { text = "SP",  originalName = "SPD",  type = ThreatType.SAM },
  { text = "S",   originalName = "hud/rwr_threat_sam",  type = ThreatType.SAM },
  { text = "A",   originalName = "hud/rwr_threat_aaa",  type = ThreatType.AAA },
  { text = "SH",  originalName = "hud/rwr_threat_naval", type = ThreatType.SHIP },
  { text = "M",   originalName = "MSL",  type = ThreatType.WEAPON },
  { text = "M",   originalName = "ARH",  type = ThreatType.WEAPON },
]

let settings = Computed(function() {
  let rwr = rwrSetting.get()
  let directions = rwr.direction
  let directionGroupOut = array(directions.len())
  for (local i = 0; i < directions.len(); ++i) {
    let direction = directions[i]
    let directionGroupIndex = directionGroups.findindex(@(directionGroup) loc(directionGroup.originalName) == direction.text)
    if (directionGroupIndex != null) {
      let directionGroup = directionGroups[directionGroupIndex]
      directionGroupOut[i] = {
        text = directionGroup?.text
        type = directionGroup?.type
      }
    }
  }
  return { directionGroups = directionGroupOut, unknownText = "U" }
})

return {
  ThreatType,
  settings
}
