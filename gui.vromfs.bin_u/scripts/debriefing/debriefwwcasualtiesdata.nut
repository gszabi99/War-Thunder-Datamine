import "%appGlobals/style/cssColors.nut" as cssColors

function mkArmyData(entry) {
  let army = entry.armyView
  let color = army.getTeamColor == "red" ? cssColors.wwTeamEnemyColor
    : army.isBelongsToMyClan ? cssColors.ownedArmyColor : cssColors.wwTeamAllyColor
  return {
    clanTag = army.getTextAfterIcon
    unitIcon = army.getUnitTypeIcon
    armyStateText = entry.armyStateText
    color
  }
}

let mkUnitData = @(entry) {
  unitString = entry.unitString.filter(@(_, key) key != "wwUnitType")
  row = entry.row
}

function mkWwCasualtiesData(view) {
  return {
    resultText = view.getBattleResultText()
    isBattleResultsIgnored = view.isBattleResultsIgnored()
    teamBlock = view.teamBlock.map(@(team) {
      invert = team.invert
      countryIcon = team.countryIcon
      armies = team.armies.map(mkArmyData)
      statistics = { unitTypes = team.statistics.unitTypes, units = team.statistics.units.map(mkUnitData) }
    })
  }
}

return { mkWwCasualtiesData }
