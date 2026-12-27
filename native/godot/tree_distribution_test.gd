extends SceneTree
func _initialize():
	var Field=load("res://outdoor_field.gd")
	var Rules=load("res://movement_rules.gd")
	var field=Field.load_field()
	assert(field.trees.size()==ceili(field.tree_evaluation.before_thinning*.5))
	var grouped:=0
	var occupied:Dictionary={}
	var quarters=[0,0,0,0]
	for tree in field.trees:
		assert(tree.border_depth>=3)
		assert(Field.dry_tree_site(tree.x,tree.z))
		var cell=Vector2i(tree.cell[0],tree.cell[1])
		assert(field.blocked.has(Rules.key(cell)) and not occupied.has(cell))
		occupied[cell]=true
		assert(tree.species in (Field.Forest.PACK_SPECIES if Field.USE_COAN_TREES else Field.SPEEDTREE_SPECIES))
		assert(not preload("res://bridge_road.gd").contains(tree.x,tree.z,.55))
		for anchor in [Vector2i(-8,0),Vector2i(8,0),Vector2i(2,0)]:assert(Rules.distance(cell,anchor)>=5)
		quarters[(1 if tree.x>0 else 0)+(2 if tree.z>0 else 0)]+=1
	for cell in occupied:
		if occupied.keys().any(func(other):return other!=cell and Rules.distance(cell,other)<=3):grouped+=1
	assert(grouped>field.trees.size()/2)
	for count in quarters:assert(count>0)
	var before=JSON.stringify(field.trees)
	Field.place_trees(field,[],8276)
	assert(before==JSON.stringify(field.trees))
	print("TREE_DISTRIBUTION_PASS count=",field.trees.size()," quadrants=",quarters)
	quit()
