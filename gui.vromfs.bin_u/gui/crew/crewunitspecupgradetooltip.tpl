crewUnitSpecUpgradeTooltip {
  width:t='680@sf/@pf'
  bgcolor:t='@weaponCardBackgroundColor'
  padding:t='@frameMediumPadding'
  flow:t='vertical'

  loadingHint {
    width:t='pw'
    behaviour:t='bhvHint'
    isWrapInRowAllowed:t='yes'
    smallFont:t='yes'
    flow-align:t='left'
    value:t='<<tooltipText>>'
    isCommonHint:t='yes'
  }

  <<#bonusText>>
  loadingHint {
    width:t='pw'
    smallFont:t='yes'
    behaviour:t='bhvHint'
    isWrapInRowAllowed:t='yes'
    flow-align:t='left'
    value:t='<<bonusText>>'
    isCommonHint:t='yes'
  }
  <</bonusText>>

  <<#notesText>>
  loadingHint {
    width:t='pw'
    margin-top:t='1@blockInterval'
    smallFont:t='yes'
    behaviour:t='bhvHint'
    isWrapInRowAllowed:t='yes'
    flow-align:t='left'
    value:t='<<notesText>>'
    isCommonHint:t='yes'
  }
  <</notesText>>
}
