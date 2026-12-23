# random level generator - WIP
# fills a gridmap3d with random tiles
# could be extended with perlin noise and maze gen
# with symmetry / mirror axes for pacman style levels
# or even level chunks carved - rooms and halls

extends GridMap

@export var mapSize = Vector3i(100, 1, 100) # l x h x w
@export var mapDensity = 0.2 # 0.5 means 50% full of blocks

const Y_ROTATIONS = [0, 10, 16, 22] # 0deg, 90deg, 180deg, 270deg

# inits
func _ready() -> void:
	Log.info(self, "Initializing Random Gridmap...")
	if not mesh_library:
		Log.error(self, "This gridmap has no mesh library!")
		return
	generate_map()

# random level generator
func generate_map() -> void:
	var tiles_placed:int = 0
	clear() # delete all existing tiles
	
	var item_ids: PackedInt32Array = mesh_library.get_item_list()
	if item_ids.is_empty():
		Log.error(self, "ERROR: this gridmap's mesh library is empty!")
		return

	Log.info(self, "Map dimensions: "+str(mapSize.x)+"x"+str(mapSize.y)+"x"+str(mapSize.z))
	for x in range(mapSize.x): # width
		for y in range(mapSize.y): # height (floors)
			for z in range(mapSize.z): # length
				if randf() < mapDensity:
					var random_item = item_ids[randi() % item_ids.size()]
					var random_rotation = Y_ROTATIONS[randi() % Y_ROTATIONS.size()]
					set_cell_item(Vector3i(x, y, z), random_item, random_rotation)
					tiles_placed += 1
	Log.info(self, "Map generation complete. "+str(tiles_placed)+" of "+str(mapSize.x*mapSize.y*mapSize.z)+" tiles placed. Enjoy.")
