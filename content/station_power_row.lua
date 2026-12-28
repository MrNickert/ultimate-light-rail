-- Bundled constructions only. Never append this row to a creator's menu.
return function(_,group)
 return {postConstructionModifiable=true,key="ulrPowerSupply",group=group,name=_("LR_STATION_POWER_SUPPLY"),
  values={_("LR_STATION_OVERHEAD_WIRES"),_("LR_STATION_THIRD_RAIL")},defaultIndex=1,uiType="Button",displayMode="Horizontal"}
end
