--[=[
Underwater Facility: one-file procedural survival starter
Place this Script in ServerScriptService and press Play.
All geometry, materials, lights, prompts and the status screen are created here.
No external assets or additional scripts are required.
]=]

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local ROOT_NAME = "GeneratedUnderwaterFacility"
local old = Workspace:FindFirstChild(ROOT_NAME)
if old then old:Destroy() end
local root = Instance.new("Folder")
root.Name = ROOT_NAME
root.Parent = Workspace

local C = {
  hull = Color3.fromRGB(42, 67, 78), trim = Color3.fromRGB(84, 126, 136),
  floor = Color3.fromRGB(44, 55, 61), panel = Color3.fromRGB(25, 37, 43),
  orange = Color3.fromRGB(225, 113, 54), cream = Color3.fromRGB(196, 207, 195),
  cyan = Color3.fromRGB(66, 201, 215), green = Color3.fromRGB(104, 196, 128),
  red = Color3.fromRGB(202, 75, 67), glass = Color3.fromRGB(53, 156, 181),
}
local function part(name, size, pos, color, material, shape, parent, collide)
  local p = Instance.new("Part")
  p.Name, p.Size, p.Position = name, size, pos
  p.Anchored = true
  p.Color = color or C.hull
  p.Material = material or Enum.Material.Metal
  p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
  p.CanCollide = collide ~= false
  if shape then p.Shape = shape end
  p.Parent = parent or root
  return p
end
local function label(parent, text, size, color)
  local s = Instance.new("SurfaceGui")
  s.Name, s.Face, s.SizingMode, s.PixelsPerStud = "PanelDisplay", Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 45
  s.Parent = parent
  local t = Instance.new("TextLabel")
  t.Size, t.BackgroundTransparency, t.TextColor3 = UDim2.fromScale(1,1), 1, color or C.cyan
  t.Font, t.TextScaled, t.TextWrapped = Enum.Font.GothamBold, true, true
  t.Text = text
  t.Parent = s
  return t
end
local function prompt(parent, action, object, callback, hold)
  local pr = Instance.new("ProximityPrompt")
  pr.ActionText, pr.ObjectText = action, object
  pr.HoldDuration, pr.MaxActivationDistance, pr.RequiresLineOfSight = hold or 0.8, 11, false
  pr.Parent = parent
  pr.Triggered:Connect(function(player)
    -- ProximityPrompt events are server-received but still need server-side validation.
    if not player or not player:IsA("Player") then return end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local rootPart = character and character:FindFirstChild("HumanoidRootPart")
    if not humanoid or humanoid.Health <= 0 or not rootPart then return end
    if not parent:IsA("BasePart") then return end
    if (rootPart.Position - parent.Position).Magnitude > pr.MaxActivationDistance + 3 then return end
    callback(player)
  end)
  return pr
end
local function sign(txt, x, z)
  local p = part("RoomLabel", Vector3.new(13, 3, 0.35), Vector3.new(x, 17, z), C.panel, Enum.Material.Metal)
  local gui = Instance.new("SurfaceGui")
  gui.Face, gui.SizingMode, gui.PixelsPerStud = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 35
  gui.Parent = p
  local t = Instance.new("TextLabel")
  t.Size, t.BackgroundTransparency, t.TextColor3 = UDim2.fromScale(1,1), 1, C.cream
  t.Font, t.TextScaled, t.Text = Enum.Font.GothamBold, true, txt
  t.Parent = gui
end

-- Floor plan: 52-stud control hub; four 48-stud rooms touch its sides.
local LEVEL = 20
local rooms = {
  {name="CONTROL CENTER", x=0, z=0, w=52, d=52},
  {name="REACTOR", x=0, z=-50, w=48, d=48},
  {name="WORKSHOP", x=-50, z=0, w=48, d=48},
  {name="LIVING QUARTERS", x=50, z=0, w=48, d=48},
  {name="SUBMARINE BAY", x=0, z=50, w=48, d=48},
}
for _, r in ipairs(rooms) do
  part(r.name.." floor", Vector3.new(r.w, 1.2, r.d), Vector3.new(r.x,-0.6,r.z), C.floor, Enum.Material.DiamondPlate)
  part(r.name.." roof", Vector3.new(r.w, 1, r.d), Vector3.new(r.x,LEVEL+0.5,r.z), C.hull, Enum.Material.Metal)
end
local WALL_H, WALL_T, DOOR_W, DOOR_H = LEVEL, 1.4, 12, 13
local function wallSeg(name, x, z, sx, sz, y, sy, color)
  return part(name, Vector3.new(sx,sy,sz), Vector3.new(x,y,z), color or C.hull, Enum.Material.Metal)
end
-- The hub's four walls each have an actual doorway; lintels retain hull strength.
local function hubSide(side, cx, cz, span)
  local alongX = (side=="N" or side=="S")
  local z = cz + (side=="N" and -span/2 or side=="S" and span/2 or 0)
  local x = cx + (side=="W" and -span/2 or side=="E" and span/2 or 0)
  if alongX then
    local remaining=(span-DOOR_W)/2
    wallSeg("Hub wall",cx-span/2+remaining/2,z,remaining,WALL_T,WALL_H/2,WALL_H)
    wallSeg("Hub wall",cx+span/2-remaining/2,z,remaining,WALL_T,WALL_H/2,WALL_H)
    wallSeg("Door lintel",cx,z,DOOR_W,WALL_T,DOOR_H+(WALL_H-DOOR_H)/2,WALL_H-DOOR_H)
  else
    local remaining=(span-DOOR_W)/2
    wallSeg("Hub wall",x,cz-span/2+remaining/2,WALL_T,remaining,WALL_H/2,WALL_H)
    wallSeg("Hub wall",x,cz+span/2-remaining/2,WALL_T,remaining,WALL_H/2,WALL_H)
    wallSeg("Door lintel",x,cz,WALL_T,DOOR_W,DOOR_H+(WALL_H-DOOR_H)/2,WALL_H-DOOR_H)
  end
end
hubSide("N",0,0,52); hubSide("S",0,0,52); hubSide("W",0,0,52); hubSide("E",0,0,52)
-- Panoramic observation windows have collidable glass set into the outer hull.
local function observationWindow(axis, cx, cz, outward)
  local wallPos=Vector3.new(cx,11,cz)
  local paneSize=axis=="z" and Vector3.new(14,8,0.35) or Vector3.new(0.35,8,14)
  -- Keep the viewing pane collidable so the hull window cannot become an exit hole.
  part("Panoramic glass",paneSize,wallPos,C.glass,Enum.Material.Glass).Transparency=0.22
  if axis=="z" then
    for _,dx in ipairs({-7.25,7.25}) do part("Window frame",Vector3.new(0.5,8.8,1.6),wallPos+Vector3.new(dx,0,0),C.trim,Enum.Material.Metal) end
    for _,dy in ipairs({-4.25,4.25}) do part("Window frame",Vector3.new(14.8,0.5,1.6),wallPos+Vector3.new(0,dy,0),C.trim,Enum.Material.Metal) end
  else
    for _,dz in ipairs({-7.25,7.25}) do part("Window frame",Vector3.new(1.6,8.8,0.5),wallPos+Vector3.new(0,0,dz),C.trim,Enum.Material.Metal) end
    for _,dy in ipairs({-4.25,4.25}) do part("Window frame",Vector3.new(1.6,0.5,14.8),wallPos+Vector3.new(0,dy,0),C.trim,Enum.Material.Metal) end
  end
  local backdropPos=wallPos+Vector3.new(outward.X*4,0,outward.Z*4)
  local backSize=axis=="z" and Vector3.new(22,16,0.4) or Vector3.new(0.4,16,22)
  part("Deep sea view backdrop",backSize,backdropPos,Color3.fromRGB(7,35,57),Enum.Material.SmoothPlastic,nil,nil,false)
  for _,offset in ipairs({-6,6}) do
    local rockPos=backdropPos+(axis=="z" and Vector3.new(offset,-5,0.35) or Vector3.new(0.35,-5,offset))
    part("Distant reef silhouette",Vector3.new(3,2.5,2.5),rockPos,Color3.fromRGB(20,74,83),Enum.Material.Slate,Enum.PartType.Ball,nil,false)
  end
end
-- Connected-side walls are omitted toward the hub; all other hull sides have a real view window.
local function outerRoom(cx,cz,halfX,halfZ,openSide)
  for _, side in ipairs({"N","S","W","E"}) do
    if side ~= openSide then
      local axis=(side=="N" or side=="S") and "z" or "x"
      local sign=(side=="N" or side=="W") and -1 or 1
      local wallX=cx+(axis=="x" and sign*halfX or 0)
      local wallZ=cz+(axis=="z" and sign*halfZ or 0)
      local along=axis=="z" and halfX*2 or halfZ*2
      local alongX=(axis=="z")
      local isBayHatch=(cx==0 and cz==50 and side=="S")
      local openingWidth=isBayHatch and 16 or 14
      if isBayHatch then
        local sideWidth=(along-openingWidth)/2
        local dims=alongX and Vector3.new(sideWidth,WALL_H,WALL_T) or Vector3.new(WALL_T,WALL_H,sideWidth)
        local shift=alongX and Vector3.new((openingWidth+sideWidth)/2,0,0) or Vector3.new(0,0,(openingWidth+sideWidth)/2)
        wallSeg("Bay hatch pier",wallX-shift.X,wallZ-shift.Z,dims.X,dims.Z,WALL_H/2,WALL_H)
        wallSeg("Bay hatch pier",wallX+shift.X,wallZ+shift.Z,dims.X,dims.Z,WALL_H/2,WALL_H)
        local header=alongX and Vector3.new(openingWidth,WALL_T,WALL_T) or Vector3.new(WALL_T,WALL_T,openingWidth)
        wallSeg("Bay hatch header",wallX,wallZ,header.X,header.Z,16,WALL_H-12)
      else
        local sill=alongX and Vector3.new(along, WALL_T, WALL_T) or Vector3.new(WALL_T,WALL_T,along)
        local header=alongX and Vector3.new(along,WALL_T,WALL_T) or Vector3.new(WALL_T,WALL_T,along)
        wallSeg("Pressure hull sill",wallX,wallZ,sill.X,sill.Z,3.5,7)
        wallSeg("Pressure hull header",wallX,wallZ,header.X,header.Z,17.5,5)
        local pierWidth=(along-14)/2
        local pier=alongX and Vector3.new(pierWidth,8,WALL_T) or Vector3.new(WALL_T,8,pierWidth)
        local endOffset=(along+14)/4
        wallSeg("Pressure hull pier",wallX+(alongX and -endOffset or 0),wallZ+(alongX and 0 or -endOffset),pier.X,pier.Z,11,8)
        wallSeg("Pressure hull pier",wallX+(alongX and endOffset or 0),wallZ+(alongX and 0 or endOffset),pier.X,pier.Z,11,8)
        local outward=axis=="z" and Vector3.new(0,0,sign) or Vector3.new(sign,0,0)
        observationWindow(axis,wallX,wallZ,outward)
      end
    end
  end
end
outerRoom(0,-50,24,24,"S"); outerRoom(-50,0,24,24,"E")
outerRoom(50,0,24,24,"W"); outerRoom(0,50,24,24,"N")
-- Rounded observation ports: dark bezels, blue panes and inset luminous rims.
local function window(cx, y, cz, axis)
  -- Cylinder length is local X; rotate it so the round face points out through the hull.
  local frame=part("Round porthole rim",Vector3.new(1.2,7,7),Vector3.new(cx,y,cz),C.trim,Enum.Material.Metal,Enum.PartType.Cylinder)
  local pane=part("Porthole glass",Vector3.new(0.35,6,6),Vector3.new(cx,y,cz),C.glass,Enum.Material.Glass,Enum.PartType.Cylinder,nil,false)
  if axis=="z" then frame.Orientation=Vector3.new(0,90,0); pane.Orientation=Vector3.new(0,90,0) end
  pane.Transparency=0.28
end
-- Decorative portholes sit inside hull; no openings or unsupported glazing collision gaps.
for _,v in ipairs({{-16,10,-73,"z"},{16,10,-73,"z"},{-73,10,-14,"x"},{-73,10,14,"x"},{73,10,-14,"x"},{73,10,14,"x"},{-16,10,73,"z"},{16,10,73,"z"}}) do window(v[1],v[2],v[3],v[4]) end

-- Recessed ceiling strips and practical, low-count fixtures.
for _,r in ipairs(rooms) do
  local lamp=part("Ceiling light",Vector3.new(4,0.3,1.1),Vector3.new(r.x,19,r.z),C.cyan,Enum.Material.Neon,nil,nil,false)
  local l=Instance.new("PointLight"); l.Color=C.cyan; l.Brightness=1.7; l.Range=27; l.Parent=lamp
  sign(r.name,r.x, r.z+(r.name=="REACTOR" and 20 or -20))
end
-- Stripe edging and wall-mounted pipe runs add readable industrial scale.
for _,pos in ipairs({Vector3.new(-23,2,-23),Vector3.new(23,2,-23),Vector3.new(-23,2,23),Vector3.new(23,2,23)}) do
  part("Control console station",Vector3.new(7,3,2.2),pos,C.panel,Enum.Material.Metal)
end
local function pipe(a,b,radius,color)
  local mid=(a+b)/2; local delta=b-a
  local p=part("Hull service pipe",Vector3.new(radius,delta.Magnitude,radius),mid,color,Enum.Material.Metal,Enum.PartType.Cylinder)
  p.CFrame=CFrame.new(mid,a) * CFrame.Angles(math.pi/2,0,0)
end
-- Main room apparatus: reactor vessel, workshop benches, bunks, and submarine silhouette.
local reactor=part("Reactor pressure vessel",Vector3.new(15,12,12),Vector3.new(0,7.5,-58),C.panel,Enum.Material.Metal,Enum.PartType.Cylinder)
reactor.Orientation=Vector3.new(0,0,90)
for _,y in ipairs({2,7.5,13}) do
  local ring=part("Reactor containment ring",Vector3.new(0.55,14,14),Vector3.new(0,y,-58),C.orange,Enum.Material.Neon,Enum.PartType.Cylinder,nil,false)
  ring.Orientation=Vector3.new(0,0,90)
end
local core=part("Reactor core glow",Vector3.new(10,6,6),Vector3.new(0,7,-58),C.cyan,Enum.Material.Neon,Enum.PartType.Cylinder,nil,false)
core.Orientation=Vector3.new(0,0,90)
local coreLight=Instance.new("PointLight"); coreLight.Color=C.cyan; coreLight.Range=20; coreLight.Brightness=2; coreLight.Parent=core
for _,x in ipairs({-63,-49}) do
  local bench=part("Workshop bench",Vector3.new(15,2,5),Vector3.new(x,2,-8),C.trim,Enum.Material.Metal)
  for _,dx in ipairs({-5,0,5}) do part("Tool case",Vector3.new(2.4,1.3,2.2),Vector3.new(x+dx,3.65,-8),C.orange,Enum.Material.Metal) end
end
for _,x in ipairs({43,57}) do
  part("Bunk frame",Vector3.new(5,1,13),Vector3.new(x,1.3,-7),C.trim,Enum.Material.Metal)
  part("Bunk mattress",Vector3.new(4.5,0.7,12),Vector3.new(x,2,-7),C.cream,Enum.Material.Fabric)
end
part("Galley locker",Vector3.new(12,7,4),Vector3.new(50,3.5,15),C.panel,Enum.Material.Metal)
-- Nose points through the south hatch; all attached pieces fit inside its 16-stud opening.
local subModel=Instance.new("Model"); subModel.Name="Submersible"; subModel.Parent=root
local sub=part("Submersible hull",Vector3.new(25,9,9),Vector3.new(0,5.2,53),C.trim,Enum.Material.Metal,Enum.PartType.Cylinder,subModel)
sub.Orientation=Vector3.new(0,90,0)
local nose=part("Submersible nose",Vector3.new(10,8,8),Vector3.new(0,5.2,67),C.hull,Enum.Material.Metal,Enum.PartType.Ball,subModel)
local canopy=part("Sub cockpit window",Vector3.new(7,2,8),Vector3.new(0,9,60),C.glass,Enum.Material.Glass,Enum.PartType.Ball,subModel,false); canopy.Transparency=.25
for _,x in ipairs({-6.5,6.5}) do
  part("Submersible stabilizer",Vector3.new(2,1,9),Vector3.new(x,4,60),C.orange,Enum.Material.Metal,nil,subModel)
end
subModel.PrimaryPart=sub
local subHomePivot=subModel:GetPivot()
local subLight=Instance.new("PointLight")
subLight.Color=C.green; subLight.Brightness=2; subLight.Range=25; subLight.Enabled=false; subLight.Parent=sub
for _,z in ipairs({43,75}) do
  part("Bay rail",Vector3.new(2,1.4,12),Vector3.new(-14,1.2,z),C.orange,Enum.Material.Metal)
  part("Bay rail",Vector3.new(2,1.4,12),Vector3.new(14,1.2,z),C.orange,Enum.Material.Metal)
end
local bayHatch=part("Exterior submarine hatch",Vector3.new(16,12,1.4),Vector3.new(0,6,74),C.orange,Enum.Material.Metal)
local deepView=part("Open-ocean backdrop",Vector3.new(110,70,0.5),Vector3.new(0,18,190),Color3.fromRGB(5,25,48),Enum.Material.SmoothPlastic,nil,nil,false)

-- Spawn points are safely inside the control center.
local spawn=Instance.new("SpawnLocation")
spawn.Name,spawn.Size,spawn.Position= "Facility Spawn",Vector3.new(7,1,7),Vector3.new(0,0.55,0)
spawn.Anchored,spawn.Neutral,spawn.AllowTeamChangeOnTouch=true,true,false
spawn.Parent=root

local state={scrap=0,parts=0,fuel=0,power=false,powerElapsed=0,oxygen=100,leaks=2,day=1,subRepairs=0,subFuel=0,launched=false,subMoving=false,hatchOpen=false}
local inventory={}
local function inv(player)
  inventory[player]=inventory[player] or {scrap=0,parts=0}
  return inventory[player]
end
Players.PlayerRemoving:Connect(function(p)
  local i=inventory[p]
  if i then state.scrap=math.max(0,state.scrap-i.scrap); state.parts=math.max(0,state.parts-i.parts) end
  inventory[p]=nil
end)
local function node(name,pos,color,action,callback)
  local n=part(name,Vector3.new(3.5,3.5,3.5),pos,color,Enum.Material.Metal,Enum.PartType.Ball)
  local glow=part(name.." marker",Vector3.new(1,0.35,1),pos+Vector3.new(0,2.1,0),C.cyan,Enum.Material.Neon,nil,nil,false)
  local available=true
  local pr
  pr=prompt(n,action,name,function(p)
    if not available then return end
    available=false; pr.Enabled=false; n.Transparency=0.65; glow.Transparency=1
    callback(p)
    task.delay(15,function()
      if n.Parent then available=true; pr.Enabled=true; n.Transparency=0; glow.Transparency=0 end
    end)
  end,1)
  return n
end
node("Scrap cache",Vector3.new(-61,2.5,11),C.orange,"Scavenge",function(p) local i=inv(p); i.scrap+=1; state.scrap+=1 end)
node("Spare parts crate",Vector3.new(-40,2.5,11),C.trim,"Scavenge",function(p) local i=inv(p); i.parts+=1; state.parts+=1 end)
node("Fuel canister",Vector3.new(11,2.5,-62),C.orange,"Collect fuel",function() state.fuel+=1 end)
node("Supply locker",Vector3.new(59,2.5,12),C.cream,"Scavenge",function(p) local i=inv(p); i.scrap+=1; state.scrap+=1 end)
-- Control dashboard: live facility status on a readable physical screen.
local console=part("Systems status monitor",Vector3.new(10,6,1),Vector3.new(0,5,16),C.panel,Enum.Material.Metal)
local statusText=label(console,"FACILITY SYSTEMS",Vector3.new(1,1,1),C.cyan)
local function refresh()
  statusText.Text=string.format("FACILITY STATUS\nDAY %02d / 99\nPOWER: %s   O2: %d%%\nLEAKS: %d   FUEL: %d\nSCRAP: %d   PARTS: %d\nSUB: %s",
    state.day,state.power and "ONLINE" or "OFFLINE",math.floor(state.oxygen),state.leaks,state.fuel,state.scrap,state.parts,state.launched and "LAUNCHED" or (state.subRepairs.."/3 REPAIRS"))
end
refresh()
local reactorPrompt=prompt(reactor,"Start / stop reactor","Reactor",function(p)
  if state.power then state.power=false; state.powerElapsed=0
  elseif state.fuel>0 then state.power=true; state.powerElapsed=0
  else return end
  refresh()
end,1.5)
local repairBench=part("Fabrication terminal",Vector3.new(7,4,2),Vector3.new(-50,2,-18),C.panel,Enum.Material.Metal)
prompt(repairBench,"Craft repair kit (2 scrap)","Workshop terminal",function(p)
  local i=inv(p)
  if i.scrap>=2 then i.scrap-=2; i.parts+=1; state.scrap=math.max(0,state.scrap-2); state.parts+=1; refresh() end
end,1.2)
local leakLocations={Vector3.new(-23,1.5,10),Vector3.new(23,1.5,-10)}
local leakPrompts={}
for idx,pos in ipairs(leakLocations) do
  local valve=part("Leak repair valve "..idx,Vector3.new(2.2,3.5,2.2),pos,C.red,Enum.Material.Metal,Enum.PartType.Cylinder)
  local indicator=part("Leak warning lamp",Vector3.new(1,1,1),pos+Vector3.new(0,2.4,0),C.red,Enum.Material.Neon,Enum.PartType.Ball,nil,false)
  local sealed=false
  local thisPrompt
  thisPrompt=prompt(valve,"Seal leak (1 part)","Hull leak",function(p)
    local i=inv(p)
    if not sealed and i.parts>0 then
      sealed=true; thisPrompt.Enabled=false; i.parts-=1; state.parts=math.max(0,state.parts-1)
      state.leaks=math.max(0,state.leaks-1); indicator.Color=C.green; refresh()
    end
  end,1.5)
  leakPrompts[idx]=thisPrompt
end
local subStation=part("Sub repair panel",Vector3.new(5,4,1.5),Vector3.new(0,3,38),C.panel,Enum.Material.Metal)
prompt(subStation,"Repair sub (1 part)","Submersible",function(p)
  local i=inv(p)
  if state.subRepairs<3 and i.parts>0 then i.parts-=1; state.parts=math.max(0,state.parts-1); state.subRepairs+=1; refresh() end
end,1.5)
prompt(subStation,"Load sub fuel","Submersible",function()
  local reserveForReactor=state.power and 1 or 0
  if state.fuel>reserveForReactor and state.subFuel<1 then state.fuel-=1; state.subFuel+=1; refresh() end
end,1)
prompt(bayHatch,"Open bay hatch","Exterior hatch",function()
  if not state.hatchOpen and state.subRepairs>=3 and state.subFuel>=1 and state.power and state.oxygen>=25 then
    state.hatchOpen=true
    bayHatch.CanCollide=false
    TweenService:Create(bayHatch,TweenInfo.new(1.8,Enum.EasingStyle.Sine,Enum.EasingDirection.Out),{CFrame=bayHatch.CFrame+Vector3.new(0,16,0)}):Play()
    refresh()
  end
end,1.5)
prompt(subStation,"Launch submersible","Submersible",function()
  if not state.launched and not state.subMoving and state.hatchOpen and state.subRepairs>=3 and state.subFuel>=1 and state.power and state.oxygen>=25 then
    state.launched=true; state.subMoving=true; sub.Color=C.green; subLight.Enabled=true
    local startPivot=subModel:GetPivot()
    local endPivot=startPivot+Vector3.new(0,0,70)
    task.spawn(function()
      for step=1,40 do subModel:PivotTo(startPivot:Lerp(endPivot,step/40)); task.wait(0.05) end
      state.subMoving=false; refresh()
    end)
    refresh()
  end
end,2)
prompt(subStation,"Recall submersible","Submersible",function()
  if state.launched and not state.subMoving then
    state.subMoving=true
    local startPivot=subModel:GetPivot()
    task.spawn(function()
      for step=1,40 do subModel:PivotTo(startPivot:Lerp(subHomePivot,step/40)); task.wait(0.05) end
      state.launched=false; state.subMoving=false; sub.Color=C.trim; subLight.Enabled=false; refresh()
    end)
  end
end,2)
-- Day and life-support loop: one game day is two real minutes.
task.spawn(function()
  local elapsed=0
  while root.Parent do
    task.wait(5); elapsed+=5
    if state.power then
      state.oxygen=math.min(100,state.oxygen+(state.leaks==0 and 4 or 2))
      state.powerElapsed+=5
      if state.powerElapsed>=60 then
        state.powerElapsed-=60
        if state.fuel>0 then state.fuel-=1 end
      end
      if state.fuel<=0 then state.power=false; state.powerElapsed=0 end
    else
      state.oxygen=math.max(0,state.oxygen-(state.leaks>0 and 2 or 1))
    end
    if elapsed>=120 then elapsed=0; state.day=math.min(99,state.day+1) end
    if state.oxygen<=0 then
      for _,p in ipairs(Players:GetPlayers()) do
        local ch=p.Character; local hum=ch and ch:FindFirstChildOfClass("Humanoid")
        if hum then hum:TakeDamage(4) end
      end
    end
    refresh()
  end
end)
-- Each supply node uses one bounded delayed respawn after a successful pickup.
-- Small player-facing instruction panel near spawn.
local guide=part("Mission briefing",Vector3.new(12,5,0.7),Vector3.new(0,4,24),C.panel,Enum.Material.Metal)
local guideText=label(guide,"SURVIVE 99 DAYS\nScavenge supplies in the workshop and quarters. Craft parts, seal both control-room leaks, then power the reactor. Repair the sub 3 times, load fuel, and launch while power and oxygen hold. Use Recall at the sub panel to return it.",Vector3.new(1,1,1),C.cream)
print("Underwater facility generated. Use prompts to scavenge, craft, seal leaks, power systems, and launch or recall the sub.")
