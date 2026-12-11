<<#rows>>
  modBlockHor {
    <<#id>>id:t='<<id>>'<</id>>
    width:t='<<width>>@modCellWidth'
    height:t='<<#tierHeight>><<tierHeight>>*<</tierHeight>>1@modCellHeight'
    pos:t='<<offsetX>>@modCellWidth, (<<offsetY>> + <<top>>)*1@modCellHeight'
    type:t='<<rowtype>>'

    <<#needDivLine>>
    tdiv {
      size:t='<<width>>@modCellWidth-4@dp, 1@dp'
      pos:t='2@dp, 0'
      position:t='relative'
      background-color:t='@modSeparatorColor'
    }
    <</needDivLine>>

    <<#tierText>>
    modBlockTierNum {
      pos:t='-w, 0.33@modCellHeight'
      text:t='<<tierText>>'

      <<#needTierArrow>>
      modArrow {
        height:t='<<#arrowHeight>><<arrowHeight>>*<</arrowHeight>>1@modCellHeight - 1@modBlockTierNumHeight'
        pos:t='0.5pw-0.5w-1, -h'
        type:t='down'
        modArrowPlate{
          id:t='<<id>>_txt'
        }
      }
      <</needTierArrow>>
    }
    <</tierText>>
  }
<</rows>>

modBlockHeaderRow {
  pos:t='<<offsetX>>@modCellWidth, <<offsetY>>@modCellHeight-h'
  <<#headerClass>>class:t='<<headerClass>>'<</headerClass>>

  <<#columnsList>>
    <<#needDivLine>>
    tdiv {
      size:t='1@dp, <<height>>@modCellHeight-4@dp'
      pos:t='0, ph+2@dp'
      position:t='relative'
      background-color:t='@modSeparatorColor'
    }
    <</needDivLine>>
    <<#name>>
    modBlockHeader {
      id:t='header_<<id>>'
      width:t='<<width>>@modCellWidth'
      <<#needDivLine>>
      pos:t='-1@dp, 0'
      tdiv {
        size:t='1@dp, ph-1@dp'
        position:t='absolute'
        background-color:t='@modBgColor'
      }
      <</needDivLine>>
      tdiv {
        size:t='pw, ph'
        overflow:t='hidden'
        textareaNoTab {
          <<#hasAmmoStatus>>
          id:t='ammo_gun_name'
          <</hasAmmoStatus>>
          pos:t='0, 0.5ph-0.5h'
          position:t='relative'
          input-transparent:t='yes'
          <<#isSmallFont>>
          smallFont:t='yes'
          auto-scroll:t='medium'
          <</isSmallFont>>
          text:t='<<name>>'
        }
        <<#hasAmmoStatus>>
        textareaNoTab {
          id:t='ammo_shells_text'
          pos:t='1@blockInterval, 0.5ph-0.5h'
          position:t='relative'
          input-transparent:t='yes'
          tinyFont:t='yes'
          text:t=''
        }
        tdiv {
          id:t='ammo_status'
          ammoCompact:t='<<#isAmmoCompact>>yes<</isAmmoCompact>><<^isAmmoCompact>>no<</isAmmoCompact>>'
          pos:t='pw-w-1@blockInterval, 0.5ph-0.5h'
          position:t='absolute'
          display:t='hide'
          textareaNoTab {
            id:t='ammo_status_text'
            pos:t='0, 0.5ph-0.5h'
            position:t='relative'
            interactive:t='yes'
            smallFont:t='yes'
            text:t=''
          }
          ammoResetButton {
            id:t='ammo_reset_btn'
            gunIdx:t=''
            behaviour:t='button'
            not-input-transparent:t='yes'
            tooltip:t='#weaponry/ammoLoad/resetToRecommended'
            on_click:t='onAmmoResetToRecommended'
            display:t='hide'
            focusBtnName:t='A'
            btnName:t=''
            ButtonImg {}
          }
        }
        <</hasAmmoStatus>>
        <<#haveTooltip>>
        tooltip = <<tooltip>>
        img {
          size:t='@sIco, @sIco'
          margin-left:t='1@blockInterval'
          valign:t='center'
          background-image:t='#ui/gameuiskin#btn_help.svg'
          background-svg-size:t='@sIco, @sIco'
        }
        <</haveTooltip>>
      }
      <<#haveWarning>>
      warning_icon{
        id:t='<<warningId>>_warning'
        size:t='@cIco, @cIco'
        pos:t='1@modCellWidth-w, 0.5ph-0.5h'
        position:t='absolute'
        background-image:t='#ui/gameuiskin#new_icon.svg'
        background-svg-size:t='@cIco, @cIco'
        bgcolor:t='#FFFFFF'
      }
      <</haveWarning>>
    }
    <</name>>
  <</columnsList>>
}