extends SceneTree
var c
var v
var pawn
var label
var deck=[]
var idx=0
var yaw=0.
var pitch=deg_to_rad(25.)
var prior_pitch=pitch
var size=10.5
var pawns=[]
var still=[]
var origin
var marker=MeshInstance3D.new()
var looks=[]
const Field=preload("res://outdoor_field.gd")
var baked={}
var outfits={}
var shared=false
var roaming=false
var rnd=RandomNumberGenerator.new()
var accumulator=0.
func refresh_driver():
    var reuse=(shared and roaming)
    c.actor.visible=not reuse
    still[idx].visible=reuse
    players[idx].active=reuse
    gait=-1
func cache_garment(j):
    var tag=deck[j][1]
    if tag not in ["Mantle","Sylvan","Dress","SlitDress","Tartan","Tartan Slits","Wizard"]:return
    var wizard=tag=="Wizard"
    var key=str(deck[j][0])+("W" if wizard else ("S" if c.dress_slits else "D"))+str(c.tartan_button.button_pressed)
    if tag=="Mantle":key=str(deck[j][0])+"Mantle"
    if tag=="Sylvan":key=str(deck[j][0])+"Elf"
    var hem=still[j].get_node("Standard" if tag=="Mantle" else ("ElfCape" if tag=="Sylvan" else "Hem"))
    var cape=still[j].get_node_or_null("Cloak")
    outfits[j]=[key,hem,cape,hem.mesh,cape.mesh if cape else null]
    if baked.has(key):return
    baked[key]={}
    for mode in [2,4]:
        var pool=[]
        c.play(mode,0)
        c.player.pause()
        if wizard or tag=="Mantle":
            var gate=c.travel_cloak
            var kind="wizard" if wizard else "standard"
            var n=gate.load_cycle(deck[j][0],mode,kind).frames.size()
            for f in n:
                gate.prior_clip=""
                gate.held_live=0.
                c.player.seek(f*c.player.current_animation_length/n,true)
                c._process(c.player.current_animation_length/n)
                assert(not c.wardrobe_cycles.active.is_empty())
                pool.append([c.long_cloth.cloth.mesh,c.parts.ArcaneMantle.mesh] if wizard else [gate.mesh,null])
            baked[key]["Walk" if mode==2 else "Run"]=pool
            continue
        if tag=="Sylvan":
            var cloak=c.parts.SylvanCloak
            var n=cloak.load_cycle(deck[j][0],mode).frames.size()
            for f in n:
                cloak.prior_clip=""
                cloak.held_live=0.
                c.player.seek(f*c.player.current_animation_length/n,true)
                c._process(c.player.current_animation_length/n)
                assert(cloak.replaying)
                pool.append([cloak.mesh,null])
            baked[key]["Walk" if mode==2 else "Run"]=pool
            continue
        c.long_cloth.springs.clear()
        for frame in range(-3,20):
            c.player.seek(posmod(frame,20)*c.player.current_animation_length/20.,true)
            c._process(c.player.current_animation_length/20.)
            if frame>=0:pool.append([c.parts.SylvanCloak.mesh if tag=="Sylvan" else c.long_cloth.cloth.mesh,c.parts.ArcaneMantle.mesh if wizard else null])
            if frame%5==0:await process_frame
        baked[key]["Walk" if mode==2 else "Run"]=pool
func dress_units():
    for j in outfits:
        if j==idx and not (shared and roaming):continue
        var a=outfits[j]
        var ap=players[j]
        var clip=ap.current_animation
        if not baked[a[0]].has(clip):
            a[1].mesh=a[3]
            if a[2]:a[2].mesh=a[4]
            continue
        var samples=baked[a[0]][clip]
        var pair=samples[roundi(samples.size()*ap.current_animation_position/ap.current_animation_length)%samples.size()]
        if a[1].mesh!=pair[0]:
            a[1].mesh=pair[0]
            if a[2]:a[2].mesh=pair[1]
var targets=[]
var pace=[]
var safety=0
var players=[]
func dry(base):
    for x in range(-49,50):
        for z in range(-38,39):
            if Field.sample(base.x+x*.125,base.z+z*.125).y>.0001:return false
    return true
func route(j):
    var p=pawns[j].position
    var target=p
    for attempt in 12:
        var offset=Vector3.RIGHT.rotated(Vector3.UP,rnd.randf()*TAU)*rnd.randf_range(1.8,5.)
        target=p+offset
        if abs(target.x-origin.x)<5.45 and abs(target.z-origin.z)<4.05:break
        target=origin+Vector3(rnd.randf_range(-5.,5.),0,rnd.randf_range(-3.9,3.9))
    targets[j]=target
    pace[j]=2+2*rnd.randi_range(0,1)
func drift(dt):
    for j in pawns.size():
        var unit=pawns[j]
        var dir=targets[j]-unit.position
        dir.y=0
        if dir.length()<.17:
            route(j)
            dir=targets[j]-unit.position
            dir.y=0
        var mode=pace[j]
        var clip="Run" if mode==4 else "Walk"
        if (shared or j!=idx) and players[j].current_animation!=clip:players[j].play(clip,.16)
        var vel=dir.normalized()
        for other in pawns:
            if other==unit:continue
            var diff=unit.position-other.position
            diff.y=0
            if diff.length_squared()<.32:
                vel+=diff.normalized()*(.57-diff.length())*2.6
        var p=unit.position+vel.normalized()*dt*(2. if mode==4 else .68)
        if abs(p.x-origin.x)>5.47 or abs(p.z-origin.z)>4.09 or Field.sample(p.x,p.z).y>.0001:
            route(j)
            continue
        unit.position=v.grounded_position(p)
        unit.rotation.y=lerp_angle(unit.rotation.y,atan2(vel.x,vel.z),minf(1.,dt*10.))
    pawn.transform=pawns[idx].transform
func set_roam(on):
    roaming=on
    refresh_driver()
    goal=null
    for j in pawns.size():
        if on:route(j)
        else:players[j].play("Stand",.16)

var idle_on=false
var fps_label=Label.new()
var ready=false
var testing=false
var tracking=false
var last_pose=-1
var cache={}
var current_key=""
var elapsed=0.
var frames=0
var goal
var gait=-1
func _initialize():
    pass
    start.call_deferred()
func start():
    rnd.seed=4826
    root.title="Adventure Party - Mosh Pit"
    var app=load("res://app.tscn").instantiate()
    root.add_child(app)
    current_scene=app
    await process_frame
    app.show_character_creator()
    await process_frame
    c=app.screen.get_child(-1)
    c.reparent(root)
    c.hide()
    app.launch_encounter()
    v=app.preview
    v.ai_enabled=false
    v.combat_started=false
    while not v.ready_for_test:await process_frame
    v.combat_camera.manual()
    v.combat_camera.set_process(false)
    app.process_mode=Node.PROCESS_MODE_DISABLED
    for a in v.views.values():a.hide()
    pawn=Node3D.new()
    v.add_child(pawn)
    pawn.process_mode=Node.PROCESS_MODE_ALWAYS
    pawn.position=v.views[v.controller.selected().id].position
    pawn.scale=Vector3.ONE*preload("res://render_scale.gd").AUTHORED_TO_WORLD
    c.actor.reparent(pawn,false)
    c.actor.rotation=Vector3.ZERO
    var layer=CanvasLayer.new()
    root.add_child(layer)
    layer.layer=100
    var display=TextureRect.new()
    layer.add_child(display)
    display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    display.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    var vp=v.get_parent()
    vp.get_parent().stretch=false
    vp.size=root.size
    root.size_changed.connect(func():vp.size=root.size)
    display.texture=vp.get_texture()
    await process_frame
    print("ASPECT source ",vp.size," display ",display.size," pawn ",pawn.global_basis.get_scale())
    label=Label.new()
    layer.add_child(label)
    label.position=Vector2(20,14)
    label.add_theme_constant_override("outline_size",6)
    for sex in [0,1]:
        for item in ["Rowan","Laced Tunic","Padded","Leather","Studded","Brigandine","Wizard"]:
            deck.append([sex,item])
    for item in ["Basic","Field","Dress","SlitDress","Tartan"]:
        deck.append([0,item])
    var original=deck.duplicate()
    deck.append_array(original)
    for name in ["Rowan","Padded","Leather","Studded","Laced Tunic","Brigandine","Wizard","Laced Tunic","Leather"]:
        deck.append([1,name])
    deck.pop_back()
    deck.pop_back()
    seed(4826)
    deck.shuffle()
    deck.push_front([0,"Briar"])
    deck.push_front([0,"Briar"])
    deck.push_front([0,"Tartan Slits"])
    var first_wizard=deck.find([0,"Wizard"])
    deck[first_wizard]=deck[0]
    deck[0]=[0,"Wizard"]
    deck[1]=[0,"Sylvan"]
    var swap=deck[0]
    deck[0]=deck[1]
    deck[1]=swap
    for i in 12:deck[i]=[i%2,"Sylvan"]
    for i in 4:deck[12+i]=[i%2,"Wizard"]
    for i in 4:deck[16+i]=[i%2,"Mantle"]
    deck[0]=[0,"Wizard"]
    deck[12]=[0,"Sylvan"]
    deck[1]=[1,"Wizard"]
    deck[13]=[1,"Sylvan"]
    deck[2]=[0,"Mantle"]
    deck[16]=[0,"Sylvan"]
    deck[3]=[1,"Mantle"]
    deck[17]=[1,"Sylvan"]
    print("DECK ",deck)
    for entry in deck:
        looks.append([randi_range(0,13 if entry[0]==0 else 12),["2c201c","704129","4b3022","ab693f","d5b477","302523","795343","a18c78","b5b0a3"].pick_random(),["345471","47614b","8c4141","66405c","8c6238","276465","55576c","763748","4d6031","526879"].pick_random(),["502b1c","78402d","54392a","935336","392d29"].pick_random()])
    origin=pawn.position
    origin=Vector3(16,0,0)
    for x in [13.,-13.,16.,-16.,20.,-20.,25.,-25.]:
        origin.x=x
        if dry(origin):break
    assert(dry(origin))
    print("Dry field ",origin)
    c.long_cloth.preview_cache=false
    c.set_process(false)
    for j in deck.size():
        var unit=Node3D.new()
        v.add_child(unit)
        unit.position=v.grounded_position(origin+Vector3(0,0,.36)+Vector3((j%8-3.5)*1.06,0,(2.5-j/8)*1.39))
        unit.scale=pawn.scale
        pawns.append(unit)
        targets.append(unit.position)
        pace.append(0)
        still.append(null)
    var ring=TorusMesh.new()
    ring.inner_radius=.59
    ring.outer_radius=.65
    marker.mesh=ring
    var gold=StandardMaterial3D.new()
    gold.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    gold.albedo_color=Color("ffce62")
    marker.material_override=gold
    pawn.add_child(marker)
    marker.position.y=.04
    for j in range(deck.size()-1,-1,-1):
        idx=j
        pawn.position=pawns[j].position
        show_item()
        label.text="Preparing outfits   %d / 48"%(48-j)
        c.play(0,0)
        c.player.seek(.11,true)
        await process_frame
        c._process(.016)
        await process_frame
        still[j]=copy_pose(pawns[j])
        players.push_front(still[j].get_node("Idle"))
        await cache_garment(j)
    still[0].hide()
    show_item()
    ready=true
    c.long_cloth.preview_cache=true
    layer.add_child(fps_label)
    fps_label.position=Vector2(20,70)
    root.window_input.connect(input)
    process_frame.connect(tick)
    enable_idle(true)
    refresh_driver()
    print("CACHED GROUPS ",baked.keys()," VIEW ",v.get_parent().size," WINDOW ",root.size)
    await create_timer(4.).timeout
    await measure("idle")
    set_roam(true)
    await create_timer(7.).timeout
    await measure("roaming")
    print("RUNNERS ",pace.count(4)," WALKERS ",pace.count(2))
    print("READY ALL ",players.size())
    var motion_check=[]
    for ap in players:motion_check.append(ap.current_animation_position)
    for j in 6:await process_frame
    var moving_count=0
    for j in players.size():
        if motion_check[j]!=players[j].current_animation_position:moving_count+=1
    print("Advancing background animations ",moving_count," plus selected ",c.player.is_playing())
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[-1]+"/WardrobeMosh.png")
    if OS.get_cmdline_user_args().has("test"):quit()
    else:
        for sample in 3:await measure("extra"+str(sample))
func measure(tag):
    var cape=c.wardrobe_cycles
    cape.replay_count=0
    cape.live_count=0
    var times=[]
    var start_us=Time.get_ticks_usec()
    var prev=start_us
    while prev-start_us<4000000:
        await process_frame
        var now=Time.get_ticks_usec()
        times.append(now-prev)
        prev=now
    print("HYBRID ",tag," baked ",cape.replay_count," live ",cape.live_count)
    times.sort()
    print("SAMPLE ",tag," ",times.size()*1000000./(prev-start_us)," FPS p95ms ",times[int(times.size()*.95)]*.001)
func enable_idle(on):
    if on and not idle_on:
        for j in players.size():players[j].seek(fposmod(.113*j,1.)*players[j].current_animation_length,true)
    idle_on=on
    for j in players.size():
        players[j].active=on and j!=idx
func show_item():
    var sex=deck[idx][0]
    var item=deck[idx][1]
    if c.body_select.selected!=sex:c.switch_body(sex)
    c.tartan_button.set_pressed_no_signal(item.begins_with("Tartan"))
    if item=="Mantle":
        c.equip("Rowan")
        c.choose(c.spec.slots.Cape.find("Mantle"),"Cape")
    elif item in ["Laced Tunic","Padded"]:
        c.equip("Rowan")
        c.choose(c.spec.slots.Torso.find("BasicTunic" if item=="Laced Tunic" else "Gambeson"),"Torso")
    else:c.equip({"Tartan":"Dress","Tartan Slits":"SlitDress"}.get(item,item))
    for slot in ["Sword","Shield"]:c.choose(c.spec.slots[slot].find(""),slot)
    var look=looks[idx]
    c.select_cut((16 if sex==0 else 0) if item=="Sylvan" else 15 if item=="Briar" else look[0])
    if item=="Briar":
        c.paint(Color("dad2ac" if idx==2 else "556635"),"Briar top")
        c.paint(Color("c5b893" if idx==2 else "4d3443"),"Briar skirt")
    c.paint(Color("d6bc8e" if idx==2 else look[1]),"Hair")
    for key in ["Tunic","Laced linen","Padded cloth","Dress linen","Robe linen","Brigandine","Helmet cloth","Bodice"]:
        if c.dyes.has(key):c.paint(Color(look[2]),key)
    for key in ["Leather","Leather gloves","Boots","Hat felt"]:
        if c.dyes.has(key):c.paint(Color(look[3]),key)
    assert(c.gear.Sword=="" and c.gear.Shield=="")
    c.reset_lock_motion()
    gait=-1
    label.text="%d / %d    %s   •   %s\nWASD or click to move   ·   Shift run   ·   ← → select   ·   F focus   ·   Right-drag orbit   ·   Wheel zoom   ·   P level   ·   Esc exit"%[idx+1,deck.size(),"Female" if sex==0 else "Male",item]
    print("WEARING ",item," ",c.gear)
func copy_pose(unit):
    return preload("res://creator/character_assembly.gd").build(c,pawn,unit)
func pick(point):
    var best=-1
    var dist=INF
    for j in pawns.size():
        var p=pawns[j].position
        var a=v.camera.unproject_position(p+Vector3.UP*.1)
        var b=v.camera.unproject_position(p+Vector3.UP*.86)
        var d=point.distance_to(Geometry2D.get_closest_point_to_segment(point,a,b))
        if d<dist and d<maxf(9.,a.distance_to(b)*.32):
            best=j
            dist=d
    return best
func choose_unit(j):
    if idx==j:return
    still[idx].show()
    idx=j
    enable_idle(idle_on)
    still[idx].hide()
    pawn.transform=pawns[idx].transform
    c.long_cloth.previous_cycle=""
    c.long_cloth.cycles.clear()
    goal=null
    show_item()
    refresh_driver()
func input(e):
    if e is InputEventKey and e.pressed and not e.echo:
        if e.keycode==KEY_P:
            if pitch==0.:pitch=prior_pitch
            else:
                prior_pitch=pitch
                pitch=0.
                tracking=true
                size=1.6
        if e.keycode==KEY_I:set_roam(not roaming)
        if e.keycode==KEY_ESCAPE:quit()
        if e.keycode in [KEY_LEFT,KEY_RIGHT]:
            choose_unit(posmod(idx+(1 if e.keycode==KEY_RIGHT else -1),deck.size()))
        if e.keycode==KEY_F:
            tracking=not tracking
            size=2. if tracking else 10.5
    if e is InputEventMouseMotion and e.button_mask&MOUSE_BUTTON_MASK_RIGHT:
        yaw-=e.relative.x*.008
        pitch=clampf(pitch+e.relative.y*.006,.06,1.4)
    if e is InputEventMouseButton and e.pressed:
        if e.button_index==1:
            var pointer=e.position/root.get_visible_rect().size*Vector2(v.get_parent().size)
            var hit=pick(pointer)
            if hit>=0:choose_unit(hit)
            else:
                if roaming:set_roam(false)
                goal=v.terrain_pointer_hit(pointer)
        if e.button_index in [4,5]:
            size=clampf(size*(.88 if e.button_index==4 else 1.14),.65,14.)
            tracking=size<5.
func tick():
    if not is_instance_valid(pawn):
        quit()
        return
    var dt=minf(.06,root.get_process_delta_time())
    var dir=Vector3.ZERO
    dir.x=float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
    dir.z=float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))
    dir=dir.rotated(Vector3.UP,yaw)
    if dir.length()>.01:
        goal=null
        if roaming:set_roam(false)
    if goal!=null:
        dir=goal-pawn.position
        dir.y=0
        if dir.length()<.04:
            dir=Vector3.ZERO
            goal=null
    var action=0
    if roaming:
        accumulator+=dt
        while accumulator>=1./60.:
            drift(1./60.)
            accumulator-=1./60.
        action=pace[idx]
    if dir.length()>.01:
        action=4 if Input.is_key_pressed(KEY_SHIFT) else 2
        pawn.rotation.y=lerp_angle(pawn.rotation.y,atan2(dir.x,dir.z),minf(1.,dt*15.))
        var proposed=pawn.position+dir.normalized()*dt*(2. if action==4 else .68)
        if abs(proposed.x-origin.x)<5.46 and abs(proposed.z-origin.z)<4.08:pawn.position=v.grounded_position(proposed)
        else:goal=null
    if action!=gait and not (shared and roaming):
        gait=action
        c.play(gait,.12)
    pawns[idx].transform=pawn.transform
    dress_units()
    if not roaming and action!=0 and pawn.position.distance_to(origin)>6.2:tracking=true
    var center=(pawn.position if tracking else origin)+Vector3.UP*.47
    frames+=1
    elapsed+=dt
    fps_label.text="Mosh Pit    ·    %d FPS    ·    I   %s"%[Engine.get_frames_per_second(),"Random walk / run" if roaming else "All idling"]
    if elapsed>=2.:
        print("DRAW FPS ",Engine.get_frames_per_second()," ",idx)
        elapsed=0
        frames=0
    if not (shared and roaming):c._process(dt)
    
    frame_field(center)

func frame_field(center):
    # Orthographic zoom fixes the footprint. Move the near plane back along
    # the viewing axis until its bottom edge clears the ground at shallow pitch.
    v.camera.size=size
    var distance=8.
    if pitch>0.:
        var half_height=size*.5
        if v.camera.keep_aspect==Camera3D.KEEP_WIDTH:
            var viewport=v.get_parent().size
            half_height*=float(viewport.y)/maxi(1,viewport.x)
        var required=(half_height*cos(pitch)+.65)/sin(pitch)+v.camera.near
        distance=clampf(required,8.,v.camera.far*.49)
    v.camera.position=center+Vector3(0,sin(pitch),cos(pitch)).rotated(Vector3.UP,yaw)*distance
    v.camera.look_at(center)
