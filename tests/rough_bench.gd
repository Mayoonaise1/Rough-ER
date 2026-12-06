extends Node2D
var design := CellDesign.new()
var sample := 0
var measures: Array[int] = []

func _ready() -> void:
	material = CellBody.material()
	design.arch = "amoebe"
	design.init_nucleus()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for part in [["mouth",1,0],["toxin",1,-1],["flagellum",-1,0],["fin",-1,1],["mito",0,1]]:
		design.add_part(PartDB.make_inst(part[0],1,rng),part[1],part[2],CellDesign.outward_rot(part[1],part[2]))

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var start := Time.get_ticks_usec()
	for i in 64:
		PartDraw.draw_cell(self,design,(i+sample)*.13,{"organic":true,"anims":[.45,.65]})
	var elapsed := Time.get_ticks_usec()-start
	sample+=1
	if sample > 8:
		measures.append(elapsed)
	if sample == 50:
		measures.sort()
		print("64 Zellen: Median CPU us ",measures[measures.size()/2])
		get_tree().quit()
