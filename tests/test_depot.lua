-- Executed with the installed TF3 construction helpers by test_native_layout.py.
return function(resource, temp)
 local core='mrnickert_ultimate_metro::/'
 local descriptor=resource('depot.con.lua')
 local function resolve(ref)
  local file,fn=ref.fileName:match('^mrnickert_ultimate_metro::/(.+)@(.+)$')
  return assert(resource(file..'.lua')[fn])
 end
 local template=descriptor.constructionTemplates[1]
 assert(#descriptor.constructionTemplates==1 and template.type=='DYNAMIC')
 assert(next(template.data.params)==nil,'register the options only on the parent')
 assert(descriptor.description.icon==core..'depot.tga')
 assert(descriptor.description.previewIcon==core..'depot_preview.tga')
 local spec={ulrDepotMode={1,3},ulrTramSidings={3,3,3},ulrRailSidings={3,3,2},
             ulrRailPower={1,2,2},ulrRearRoad={1,2}}
 for _,row in ipairs(descriptor.params)do
  local expected=assert(spec[row.key],row.key)
  assert(row.uiType=='Button' and row.postConstructionModifiable==true,row.key)
  assert(row.defaultIndex==expected[1] and #row.values==expected[2],row.key)
  if expected[3]then
   local ref=row.checkEnabledScript
   local check=resolve(ref)
   for mode=1,3 do
    assert(check(ref.params,{ulrDepotMode=mode})==(mode==expected[3] and 'Hidden' or 'Enabled'),row.key)
   end
  end
  spec[row.key]=nil
 end
 assert(next(spec)==nil,'missing depot option')
 local models={}
 local update=resolve(descriptor.updateScript)
 local function check(mode,tram,rail,power,road)
  local r=update({},{seed=42,year=2020,state={track={railBase=.498,railHeight=.03199997}},
   ulrDepotMode=mode,ulrTramSidings=tram,ulrRailSidings=rail,ulrRailPower=power,ulrRearRoad=road})
  local n=mode==1 and 2 or 1
  assert(#r.subconstructions==n and #r.edgeLists==n+road-1)
  assert(r.cost==({960000,360000,600000})[mode] and r.cost==6*r.maintenanceCost)
  for i,child in ipairs(r.subconstructions)do
   local left=mode~=3 and i==1
   local edge=r.edgeLists[i]
   assert(edge.type==(left and 'STREET' or 'TRACK'))
   assert(#edge.snapNodes==1 and edge.snapNodes[1]==0)
   local snap=edge.edges[1][1]
   assert(snap[1]==(left and 7 or 27) and snap[2]==-54)
   -- Native store eligibility belongs to the individual hall. The four
   -- connecting lane modes on the track side remain unchanged.
   local streetModes='TRAM,ELECTRIC_TRAM'
   local trackModes='TRAM_TRACK,ELECTRIC_TRAM_TRACK'
   assert(table.concat(child.depot.transportModes,',')==(left and streetModes or trackModes))
   local expected=left and streetModes or streetModes..','..trackModes
   for _,lane in ipairs(child.laneLists)do
    assert(table.concat(lane.transportModes,',')==expected,'unexpected depot lane modes')
   end
   for _,nodes in ipairs({child.depot.inNodes,child.depot.outNodes})do
    assert(child.laneLists[nodes[1][1]+1].nodes[nodes[1][2]+1])
   end
   local present={}
   for _,model in ipairs(child.models)do
    models[model.id]=true
    present[model.id]=true
   end
   local count=(left and tram or rail)-1
   local detail=left and 'rail_detail_tram' or 'rail_detail_track'
   assert(present[core..detail..(count==2 and '' or '_'..count)..'.mdl'])
   assert((present[core..'station_power_strip.mdl']==true)==(not left and power==2))
   if left then
    assert(#child.laneLists==3 and child.laneLists[3].forwardOnly==false,'one shared tram lane')
   else
    assert(edge.params.type==core..(power==2 and 'depot_third' or 'depot_rail')..'.street_template')
    assert(#edge.edges==2*({6,10,12})[rail])
   end
  end
  if road==2 then
   local exit=r.edgeLists[n+1]
   assert(exit.type=='STREET' and #exit.edges==2 and exit.freeNodes[1]==0 and exit.snapNodes[1]==0)
   local point=exit.edges[1][1]
   assert(point[1]==({17,2,23})[mode] and point[2]==100)
  end
 end
 local count=0
 for mode=1,3 do
  for tram=1,mode==3 and 1 or 3 do
   for rail=1,mode==2 and 1 or 3 do
    for power=1,mode==2 and 1 or 2 do
     for road=1,2 do
      check(mode,tram,rail,power,road)
      count=count+1
     end
    end
   end
  end
 end
 assert(count==54)
 local out=assert(io.open(temp..'/depot_models.txt','w'))
 for id in pairs(models)do out:write(id,'\n')end
 out:close()
 print('PASS: 54 depot configurations, modifiable options, track variants, child lanes and road snaps.')
end
