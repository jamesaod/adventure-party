extends SceneTree
func _initialize():
	var Field=load("res://outdoor_field.gd")
	var Rules=load("res://movement_rules.gd")
	var field=Field.load_field()
	assert(field.trees.size()>100 and field.trees.size()<300)
	var quarters=[0,0,0,0]
	for tree in field.trees:
		assert(tree.border_depth>=3)
		assert(Field.dry_tree_site(tree.x,tree.z))
		var cell=Vector2i(tree.cell[0],tree.cell[1])
		assert(field.blocked.has(Rules.key(cell)))
		for anchor in [Vector2i(-8,0),Vector2i(8,0),Vector2i(2,0)]:assert(Rules.distance(cell,anchor)>=5)
		quarters[(1 if tree.x>0 else 0)+(2 if tree.z>0 else 0)]+=1
	for count in quarters:assert(count>15)
	var before=JSON.stringify(field.trees)
	Field.place_trees(field,[],8276)
	assert(before==JSON.stringify(field.trees))
	print("TREE_DISTRIBUTION_PASS count=",field.trees.size()," quadrants=",quarters)
	quit()
