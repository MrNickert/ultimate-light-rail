-- Native constructor dispatch and deferred callback fixture, not engine UI QA.
return function(harness)
 local adapter,stats,lines,native,setRecipe,shared,components,env,builtin,captures,registry=harness(false,'foreign')
 local exported=builtin.DataTable
 local foreign=registry[41]
 assert(adapter.install() and builtin.DataTable==exported and env._react.originalRecipeFn[41])
 assert(env.ug_require('::/gui/main/react.lua').GetRecipeId(exported)==41)
 local categories={{carrier='road'},{carrier='tram'},{carrier='rail'},{carrier='water'},{carrier='air'}}
 local state={category={ulrOnly=true}}
 local function get()return state end
 local function transform(fn)state=fn(state)end
 setRecipe('StatisticsContainer')
 for _,kind in ipairs({'Lines','Vehicles','Stations','Depots'})do
  local controls=stats.createCarrierCategoryFilter(categories,kind,get,transform,'native-extra')
  assert(#controls.categories==6 and controls.extra=='native-extra')
  state={category={},search='unchanged',onlyVisible=true}
  controls.buttons[3].onValueChange(1)
  assert(state.category.ulrOnly and not state.category[2] and not state.category[3],'native ULR click is not Tram')
  controls.buttons[4].onValueChange(1)
  assert(state.category.ulrOnly and state.category[3] and not state.category[2],'native Rail click adds a category to ULR union')
  controls.buttons[3].onValueChange(0)
  assert(not state.category.ulrOnly and state.category[3] and state.search=='unchanged'and state.onlyVisible)
  controls.buttons[2].onValueChange(1)
  assert(state.category[2] and state.category[3] and not state.category.ulrOnly)
  controls.buttons[4].onValueChange(0)
  assert(state.category[2] and not state.category[3],'native carrier switches remain responsive')
 end
 for _,context in ipairs({'Finance','Unrelated','VehicleManagerActionButtons'})do
  setRecipe(context)
  for _,kind in ipairs({'Lines','Vehicles','Stations','Depots'})do
   assert(stats.createCarrierCategoryFilter(categories,kind,get,transform).categories==categories)
  end
 end
 setRecipe('LineManagerActionButtons')
 assert(#stats.createCarrierCategoryFilter(categories,'Lines',get,transform).categories==6)
 assert(stats.createCarrierCategoryFilter(categories,'Vehicles',get,transform).categories==categories)
 -- All native line consumers see the same marked-list predicate.
 local selection=stats.getCarrierFilterFromCategories(categories,{ulrOnly=true})
 for _,id in ipairs({1,3,5})do
  assert(lines.filterLine(selection,id) and native.filterLineCarriers(selection,id)
   and native.isLineCompatibleWithAnyCarrier(id,selection,false))
 end
 assert(not native.filterLineCarriers(selection,2))
 selection=stats.getCarrierFilterFromCategories(categories,{ulrOnly=true,[2]=true,[3]=true})
 assert(native.filterLineCarriers(selection,1) and native.filterLineCarriers(selection,5) and native.filterLineCarriers(selection,2),'ULR and ordinary carrier categories form a union')
 selection=stats.getCarrierFilterFromCategories(categories,{ulrOnly=true,[3]=true})
 assert(native.filterLineCarriers(selection,1) and native.filterLineCarriers(selection,5) and native.filterLineCarriers(selection,7))
 for _,case in ipairs({
  {active={[2]=true,ulrOnly=false},yes={2,4,6},no={1,3,5,7,8}},
  {active={[3]=true,ulrOnly=false},yes={7},no={1,2,3,4,5,6,8}},
  {active={ulrOnly=true},yes={1,3,5},no={2,4,6,7,8}},
  {active={[2]=true,[3]=true,ulrOnly=false},yes={2,4,6,7},no={1,3,5,8}},
  {active={[2]=true,ulrOnly=true},yes={1,2,3,4,5,6},no={7,8}},
  {active={[3]=true,ulrOnly=true},yes={1,3,5,7},no={2,4,6,8}},
  {active={[1]=true,ulrOnly=true},yes={1,3,5,8},no={2,4,6,7}},
 })do
  local selected=stats.getCarrierFilterFromCategories(categories,case.active)
  for _,id in ipairs(case.yes)do
   assert(lines.filterLine(selected,id) and native.filterLineCarriers(selected,id)
    and native.isLineCompatibleWithAnyCarrier(id,selected,false),'union row+bulk must include '..id)
  end
  for _,id in ipairs(case.no)do
   assert(not lines.filterLine(selected,id) and not native.filterLineCarriers(selected,id)
    and not native.isLineCompatibleWithAnyCarrier(id,selected,false),'exclusive row+bulk must exclude '..id)
  end
 end
 assert(stats.getCarrierFilterFromCategories(categories,{})==nil,'no categories leaves all native rows available')
 assert(native.filterLineCarriers({'tram'},2),'unmarked native consumers are unchanged')
 assert(native.filterLineCarriers({'tram'},1),'unmarked native callers still include ULR tram vehicles')
 -- Actual shared station/depot policies, independent of line service.
 env.api.type.ComponentType.VEHICLE_DEPOT='VEHICLE_DEPOT'
 env.api.type.ComponentType.TRANSPORT_VEHICLE='TRANSPORT_VEHICLE'
 components.VEHICLE_DEPOT={[50]={},[51]={},[52]={}}
 components.CONSTRUCTION[150]={fileName='::/depots/road/tram_depot/tram_depot.con'}
 components.CONSTRUCTION[151]={fileName='foreign::/tram_depot.con'}
 components.TRANSPORT_VEHICLE={[40]={line=1},[41]={line=2}}
 assert(shared.isDepot(50) and not shared.isDepot(51) and not shared.isDepot(52) and not shared.isDepot(53))
 components.CONSTRUCTION[152]={fileName='mrnickert_ultimate_metro::/depot.con'}
 assert(shared.isDepot(52),'built ULR depot belongs in the Light Rail filter')
 components.CONSTRUCTION[152]={fileName='foreign::/depot.con'}
 assert(not shared.isDepot(52),'unrelated depots remain outside the Light Rail filter')
 assert(shared.isStationGroup(10) and shared.isStationGroup(12))
 assert(not shared.isLine(2),'mixed station group must not change selected-stop line policy')
 components.STATION_GROUP[13]={stations={23}}
 components.CONSTRUCTION[33]={fileName='mrnickert_ultimate_metro::/through_station.con'}
 assert(shared.isStationGroup(13),'recognized empty station qualifies without any line')
 local ref,sort,keys,param={},{},{},{}
 local cases={
  {id='vehicles',yes=40,no=41},
  {id='stations',yes=13,no=99},
  {id='depots',yes=50,no=51},
 }
 local function carrierPass(carriers,carrier)
  if carriers==nil then return true end
  for _,value in ipairs(carriers)do if value==carrier then return true end end
  return false
 end
 for _,case in ipairs(cases)do
  local active={ulrOnly=true}
  local visible,capacity,search=true,true,true
  local calls=0
  local params={meta={id='menu.statistics.'..case.id},rowKeys=keys,userParam=param,onSortColumnChange=sort,
   fnUserFilter=function(key,extra)
    calls=calls+1;assert(extra=='callback-extra')
    local carriers=stats.getCarrierFilterFromCategories(categories,active)
    return visible and capacity and search and carrierPass(carriers,'tram')
   end}
  local result=table.pack(builtin.DataTable(ref,params,'constructor-extra',nil))
  assert(result.n==3 and result[1]=='native-table'and result[2]==nil and result[3]==23)
  local call=captures[#captures]
  assert(call.n==4 and call[1]==ref and call[3]=='constructor-extra'and call[4]==nil)
  local clone=call[2]
  assert(clone~=params and clone.fnUserFilter~=params.fnUserFilter)
  for k,v in pairs(params)do if k~='fnUserFilter'then assert(clone[k]==v)end end
  -- Callback is deliberately executed after constructor has fully returned.
  local answer=table.pack(clone.fnUserFilter(case.yes,'callback-extra'))
  assert(answer.n==1 and answer[1],'DataTable callback contract is exactly one boolean')
  assert(not clone.fnUserFilter(case.no,'callback-extra'))
  visible=false;assert(not clone.fnUserFilter(case.yes,'callback-extra'));visible=true
  capacity=false;assert(not clone.fnUserFilter(case.yes,'callback-extra'));capacity=true
  search=false;assert(not clone.fnUserFilter(case.yes,'callback-extra'));search=true
  active={[3]=true,ulrOnly=true};assert(clone.fnUserFilter(case.yes,'callback-extra'),'ULR is independent of selected native carrier')
  active={[2]=true,[3]=true,ulrOnly=true};assert(clone.fnUserFilter(case.yes,'callback-extra'))
  active={};assert(clone.fnUserFilter(case.no,'callback-extra'),'ULR unselected leaves native callback authoritative')
  assert(calls==8)
 end
 -- Native row constraints and the new category union are independent axes.
 components.TRANSPORT_VEHICLE[42]={line=5};components.TRANSPORT_VEHICLE[43]={line=7}
 components.TRANSPORT_VEHICLE[44]={line=8}
 components.STATION_GROUP[14]={stations={21}};components.STATION_GROUP[15]={stations={24}}
 components.STATION_GROUP[16]={stations={23,24}};components.STATION_GROUP[17]={stations={24}}
 components.CONSTRUCTION[34]={fileName='::/ordinary_train_station.con'}
 components.VEHICLE_DEPOT[53]={};components.VEHICLE_DEPOT[54]={}
 components.CONSTRUCTION[153]={fileName='::/ordinary_train_depot.con'}
 components.CONSTRUCTION[154]={fileName='::/ordinary_road_depot.con'}
 for _,group in ipairs({
  {id='vehicles',rows={[40]={'tram'},[41]={'tram'},[42]={'rail'},[43]={'rail'},[44]={'road'}},
   tram={41},rail={43},ulr={40,42},road={44}},
  {id='stations',rows={[13]={'tram'},[14]={'tram'},[12]={'rail'},[15]={'rail'},[16]={'tram','road'},[17]={'road'}},
   tram={14},rail={15},ulr={12,13,16},road={16,17}},
  {id='depots',rows={[50]={'tram'},[51]={'tram'},[53]={'rail'},[54]={'road'}},
   tram={50,51},rail={53},ulr={50},road={54}},
 })do
  local active
  builtin.DataTable(ref,{meta={id='menu.statistics.'..group.id},fnUserFilter=function(key)
   local selected=stats.getCarrierFilterFromCategories(categories,active)
   for _,carrier in ipairs(group.rows[key])do if carrierPass(selected,carrier)then return true end end
   return false
  end})
  local fn=captures[#captures][2].fnUserFilter
  for _,choice in ipairs({
   {flags={[2]=true},members=group.tram},{flags={[3]=true},members=group.rail},
   {flags={ulrOnly=true},members=group.ulr},{flags={[1]=true},members=group.road},
  })do
   active=choice.flags
   local expected={};for _,key in ipairs(choice.members)do expected[key]=true end
   for key in pairs(group.rows)do assert(fn(key)==(expected[key]or false),'exclusive '..group.id..' row '..key)end
  end
  active={[2]=true,ulrOnly=true}
  local expected={};for _,keys in ipairs({group.tram,group.ulr})do for _,key in ipairs(keys)do expected[key]=true end end
  for key in pairs(group.rows)do assert(fn(key)==(expected[key]or false),'union '..group.id..' row '..key)end
  if group.id=='stations'then
   active={[1]=true,[3]=true}
   assert(fn(16) and fn(17) and fn(15) and not fn(12),'mixed ULR/Road group retains selected Road role')
  end
  for _,carrierIndex in ipairs({4,5})do
   active={[carrierIndex]=true}
   for key in pairs(group.rows)do assert(not fn(key),'native Water/Air selection remains authoritative')end
  end
 end
 assert(captures.foreign==6 and registry[41]~=foreign,'existing constructor leaf is chained')
 -- Unknown calls retain exact argument count, nils and object identity.
 local unknown={meta={id='foreign.table'},fnUserFilter=function()return true end}
 builtin.DataTable(ref,unknown,nil,'tail');local last=captures[#captures]
 assert(last.n==4 and last[1]==ref and last[2]==unknown and last[3]==nil and last[4]=='tail')
 builtin.DataTable(ref);last=captures[#captures];assert(last.n==1 and last[1]==ref)
 -- Nested callbacks restore the outer scope; thrown callback restores no-scope.
 local inner={meta={id='menu.statistics.vehicles'},fnUserFilter=function()
  stats.getCarrierFilterFromCategories(categories,{})
  return true
 end}
 builtin.DataTable(ref,inner);local innerFn=captures[#captures][2].fnUserFilter
 local outer={meta={id='menu.statistics.vehicles'},fnUserFilter=function()
  stats.getCarrierFilterFromCategories(categories,{ulrOnly=true})
  assert(innerFn(41))
  return true
 end}
 builtin.DataTable(ref,outer);assert(not captures[#captures][2].fnUserFilter(41),'nested unselected scope must not erase outer ULR selection')
 outer.fnUserFilter=function()stats.getCarrierFilterFromCategories(categories,{ulrOnly=true});error('native callback failure')end
 builtin.DataTable(ref,outer)
 local ok,reason=pcall(captures[#captures][2].fnUserFilter,40)
 assert(not ok and tostring(reason):find('native callback failure',1,true))
 assert(stats.getCarrierFilterFromCategories(categories,{ulrOnly=true})~=nil,'throw must restore outside-frame marked-list behavior')
 -- Last-hook failure restores every earlier export, including absent table leaf.
 local bad,s,l,n,_,_,_,e,b,_,r=harness(false,'readonly')
 local prior={s.createCarrierCategoryFilter,s.getCarrierFilterFromCategories,s.areCarriersContainedInTransportModes,l.filterLine,n.filterLineCarriers,n.isLineCompatibleWithAnyCarrier,b.DataTable}
 local installed,why=bad.install()
 assert(not installed and why:find('cannot wrap',1,true) and r[41]==nil)
 assert(s.createCarrierCategoryFilter==prior[1] and s.getCarrierFilterFromCategories==prior[2]
  and s.areCarriersContainedInTransportModes==prior[3] and l.filterLine==prior[4]
  and n.filterLineCarriers==prior[5] and n.isLineCompatibleWithAnyCarrier==prior[6] and b.DataTable==prior[7])
 e._react.originalRecipeFn[41]=nil
 assert(not bad.install(),'missing native constructor dependency refuses partial installation')
 -- TF3 r3 game probe confirmed that unpack ignores start/end arguments.
 -- Exercise all three callbacks under that boundary, without diagnostics.
 local a,st,_,_,_,_,c,environment,bt,record=harness()
 local rangeIgnoring={};for key,value in pairs(table)do rangeIgnoring[key]=value end
 rangeIgnoring.unpack=function(values)return table.unpack(values)end
 environment.table=rangeIgnoring
 environment.api.type.ComponentType.TRANSPORT_VEHICLE='TRANSPORT_VEHICLE'
 environment.api.type.ComponentType.VEHICLE_DEPOT='VEHICLE_DEPOT'
 c.TRANSPORT_VEHICLE={[40]={line=1},[41]={line=2}}
 c.VEHICLE_DEPOT={[50]={},[51]={}}
 c.CONSTRUCTION[150]={fileName='::/depots/road/tram_depot/tram_depot.con'}
 c.CONSTRUCTION[151]={fileName='foreign::/depot.con'}
 assert(a.install())
 for _,case in ipairs({{id='vehicles',yes=40,no=41},{id='stations',yes=10,no=99},{id='depots',yes=50,no=51}})do
  local calls=0
  bt.DataTable(ref,{meta={id='menu.statistics.'..case.id},fnUserFilter=function(...)
   assert(select('#',...)==3 and select(2,...)=='extra'and select(3,...)==nil)
   calls=calls+1
   st.getCarrierFilterFromCategories(categories,{ulrOnly=true})
   return true
  end})
  local fn=record[#record][2].fnUserFilter
  local yes,no=table.pack(fn(case.yes,'extra',nil)),table.pack(fn(case.no,'extra',nil))
  assert(yes.n==1 and yes[1]==true and no.n==1 and no[1]==false and calls==2,
   'native singleboolean must not return pcall success flag: '..case.id)
 end
 print('PASS: all four native overview controls, exclusive carrier/ULR unions, native row constraints, constructor identity/chaining and transactional rollback. Native engine count/selection behavior remains in-game validation.')
end
