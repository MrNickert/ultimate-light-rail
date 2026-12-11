return function(resource)
 local build=resource('light_rail_station.script.lua').updateFn
 local gauge=1.435/2
 for index,L in ipairs({40,60,80,100,120})do
  local r=build({},{placement=1,stationType=1,turnback=2,platformLength=index,ulrUndergroundAngle=3,seed=42})
  local coverage={}
  for _,side in ipairs({-2.5,2.5})do for _,g in ipairs({-gauge,gauge})do coverage[string.format('%.4f',side+g)]={}end end
  for _,model in ipairs(r.subconstructions[1].models)do
   if model.id=='::/infrastructure/track/shared/single_rail.mdl' and math.abs(model.transf[2])<1e-8 then
    local m=model.transf;local key=string.format('%.4f',m[14]);local segments=coverage[key]
    if segments then
     local half=2*math.abs(m[1]);segments[#segments+1]={m[13]-half,m[13]+half}
     assert(math.abs(m[15]+18.52)<1e-6,'Rail visual remains at underground track height')
    end
   end
  end
  for _,segments in pairs(coverage)do
   table.sort(segments,function(a,b)return a[1]<b[1]end)
   assert(#segments==60,'Both 30m switch approaches need continuous straight rails')
   local finish=-30
   for i,segment in ipairs(segments)do
    if i==31 then assert(math.abs(finish)<1e-6);finish=L end
    assert(math.abs(segment[1]-finish)<1e-6,'Gap or duplicate straight rail')
    finish=segment[2]
   end
   assert(math.abs(finish-L-30)<1e-6)
  end
 end
 local con=resource('underground_interchange.con.lua')
 local update=resource('underground_interchange.script.lua').updateFn
 local expected={{1,0},{math.sqrt(.5),math.sqrt(.5)},{0,1},{-math.sqrt(.5),math.sqrt(.5)}}
 local params={seed=42,levelCount=2,levelAngle1=1,levelAngle2=3,levelLength1=3,levelLength2=3}
 -- Replay changing selections on an already configured station, including zero
 -- degrees after 45 degrees. The stored values are choice indices, not degrees.
 for _,choice in ipairs({3,2,1,4,1})do
  params.levelAngle2=choice
  local r=update({},params);local a=r.edgeLists[3].edges[2][1];local b=r.edgeLists[4].edges[1][1]
  local dx,dy=b[1]-a[1],b[2]-a[2];local length=math.sqrt(dx*dx+dy*dy)
  assert(math.abs(dx/length-expected[choice][1])<1e-6 and math.abs(dy/length-expected[choice][2])<1e-6,'Interchange angle mapping differs from selected value')
  assert(params.levelAngle2==choice,'Builder changed the persisted selection')
 end
 assert(con.params[4].key=='levelAngle2' and con.params[4].values[1]=='0°' and con.params[4].values[3]=='90°')
 print('PASS: all four straight rails across both switch sections at five lengths; underground edit-angle sequence 90,45,0,135,0 maps correctly')
end
