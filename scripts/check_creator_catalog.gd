extends SceneTree

# Optional user argument is a capture directory. Round-trip profiles in memory only.
func _initialize():
    create_timer(95).timeout.connect(func():quit(9))
    go.call_deferred()
func go():
    var args=OS.get_cmdline_user_args()
    var d=args[-1] if not args.is_empty() and DirAccess.dir_exists_absolute(args[-1]) else ""
    var app=load("res://app.tscn").instantiate()
    root.add_child(app)
    current_scene=app
    await process_frame
    app.show_character_creator()
    await process_frame
    var c=app.screen.get_child(-1)
    print("CREATOR ",c.ready_ui)
    if not c.ready_ui:quit(2);return
    c.switch_body(0)
    c.reset_zones()
    c.equip_mail("Ashscale")
    c.pick_face(3)
    c.select_cut(17)
    c.paint(Color("392520"),"Hair")
    c.paint(Color("f6c7a4"),"Skin")
    c.paint(Color("573828"),"Eyes")
    c.apply_zones()
    c.show_page("Equipment")
    c.frame("Front")
    print("LOADED ",c.gear," ",c.current," ",c.cut)
    for i in 6:await RenderingServer.frame_post_draw
    if d:root.get_texture().get_image().save_png(d+"/CreatorGear.png")
    c.show_page("Head")
    c.frame("Face")
    for i in 6:await RenderingServer.frame_post_draw
    if d:root.get_texture().get_image().save_png(d+"/CreatorFace.png")

    var fails=[]
    var snapshot=JSON.parse_string(JSON.stringify(c.character_profile()))
    c.show_page("Equipment")
    c.frame("Front")
    for sex in [1,0]:
        c.switch_body(sex)
        c.apply_zones()
        await process_frame
        if c.mail.current!="Ashscale" or c.mail.fit_sex!=sex or c.mail.layers.Mail_coat.skin.get_bind_count()!=53:fails.append(["coat",sex])
        for slot in c.mail.GUARD:
            var key=c.mail.GUARD[slot]
            if c.gear[slot]!=key or not c.variants[sex][key].visible:fails.append([key,sex])
        if sex==0:
            if not c.apply_character_profile(snapshot) or not c.guard_face or c.cut!=17:fails.append("face profile")
        c.change_zone(24,"Waist")
        c.apply_zones()
        await process_frame
        var coat=c.mail.layers.Mail_coat.mesh
        if coat.get_surface_count()!=1 or coat.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()!=7812:fails.append(["refit",sex])
        c.reset_zones()
        c.apply_zones()
        var peak=0.0
        for move in [2,3,4,0]:
            c.play(move,0.)
            c.player.pause()
            for j in 12:
                c.player.seek(c.player.current_animation_length*(j+.5)/12.,true)
                await process_frame
                await RenderingServer.frame_post_draw
                peak=maxf(peak,c.parts.ScaleGuardLeggings.get_blend_shape_value(0))
                if d and j==3:root.get_texture().get_image().save_png(d+"/Integrated"+str(sex)+"_"+str(move)+".png")
        print("MOVEMENT ",sex," knee ",peak)
        if peak<=0:fails.append(["knee",sex])
        for id in ["MailGambeson","BrassMail","Ashscale"]:
            c.equip_mail(id)
            c.apply_zones()
            var data=JSON.parse_string(JSON.stringify(c.character_profile()))
            c.equip("Base")
            c.apply_zones()
            var restored=c.apply_character_profile(data)
            c.apply_zones()
            if not restored or c.mail.current!=id or c.gear.Legs!=data.gear.Legs or c.gear.Boots!=data.gear.Boots:fails.append(["restore",id,sex])
            await process_frame
        c.equip_mail("Ashscale")
    c.equip_mail("ScaleMail")
    c.apply_zones()
    await process_frame
    if c.gear.Tassets!="ScaleTassets" or not c.mail.layers.Mail_apron.visible:fails.append("tassets")
    c.equip("Base")
    for slot in c.mail.GUARD:c.choose(c.spec.slots[slot].find(c.mail.GUARD[slot]),slot)
    c.apply_zones()
    if c.mail.current!="" or not c.parts.ScaleGuardBoots.visible or not c.parts.ScaleGuardLeggings.visible:fails.append("separate pieces")
    for i in 5:await RenderingServer.frame_post_draw
    if d:root.get_texture().get_image().save_png(d+"/SeparatePieces.png")
    print("failures ",fails)
    quit(int(not fails.is_empty()))

