div {
  size:t='pw, ph'
  margin:t='@weaponIconPadding'

  presetIcons {
    size:t='pw,ph'

    <<#icons>>
    div {
      size:t='(pw-4@weaponIconPadding)/3,w'
      position:t='relative'
      pos:t='0,50%ph-50%h'
      border-color:t='@modBorderColor'
      border:t='yes'
      margin-left:t='1@weaponIconPadding'

      img{
        size:t='pw,pw'
        background-image:t='<<itemImg>>'
        background-svg-size:t='pw,pw'
      }
    }
    <</icons>>
  }
}
