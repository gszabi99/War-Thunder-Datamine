function appendDebriefingPlayerRows(teams, revealedTeams) {
  local done = true
  foreach (teamIndex, revealed in revealedTeams) {
    let rows = teams[teamIndex]
    let rowIndex = revealed.len()
    if (rowIndex in rows)
      revealed.append(rows[rowIndex])
    done = done && revealed.len() == rows.len()
  }
  return done
}

return { appendDebriefingPlayerRows }
