class_name BodyPart
extends Node3D

const AUTO_CONNECT_SIGNALS = [
	"attack_start", 
	"attack_end",
	"special_start", 
	"special_end",
	"dash_start", 
	"dash_end",
	"walk_start",
	"walk_end",
	"change_direction",
]

enum Slot {
	head,
	torso,
	arm_l,
	arm_r,
	legs,
}

## which slots does this body part have, that could be swapped out?
@export var has_slots: Array[Slot] = []

## Which slots can this part potentially occupy?
@export var can_occupy_slots: Array[Slot] = []

## additional animation tracks that should be copied
## (beyond the ones that touch the actual part and its children)
@export var extra_tracks: Array[String] = []

## Other body parts that come along with this one
## If these nodes are also body parts, and they're not already occupying
## a child slot on this part, they'll replace other parts on the body if
## possible (TODO, not implemented yet)
@export var extra_nodes: Array[Node3D] = []

## How this body part impacts the overall player stats
## See body_part.gd#merge for how this stats are aggregated
@export var stats: StatBlock = StatBlock.new()

@export var active_slot: Slot

@export_group("Optional overrides")
@export var active_parent_part: BodyPart # null means the container is the parent
@export var container: BodyPartContainer

var is_for_display := false

func _ready() -> void:
	if not container:
		container = _get_body_part_container()
	if not container and not is_for_display:
		Log.error(self, "No body part container found!")
	if not active_slot:
		active_slot = can_occupy_slots[0] if can_occupy_slots.size() > 0 else Slot.torso
	if not active_parent_part:
		active_parent_part = _get_parent_part()
	for signal_name in AUTO_CONNECT_SIGNALS:
		var method_name: String = "_on_" + signal_name
		if has_method(method_name) and container and not is_for_display:
			Log.debug(self, name, "connecting", signal_name, "to", method_name)
			container.connect(signal_name, _handle_container_signal.bind(method_name))


func _handle_container_signal(dir: Vector3, method_name: String):
	call_deferred(method_name, dir)


func _get_body_part_container() -> BodyPartContainer:
	var p = get_parent()
	while p and p is Node:
		if p is BodyPartContainer:
			return p
		p = p.get_parent()
	return null


func _get_parent_part() -> BodyPart:
	var p = get_parent()
	while p and p is Node:
		# TODO: it'd be nice to interect and check the slots but prob not necessary now, maybe ever
		if p is BodyPart: #and p.has_slots:
			return p
		p = p.get_parent()
	return p


func _get_animation_player() -> AnimationPlayer:
	var p: Node3D = get_parent()
	while p:
		var ap = p.get_node_or_null("AnimationPlayer")
		if ap:
			return ap
		p = p.get_parent()
	return null


func _get_animation_tree() -> AnimationTree:
	var p: Node3D = get_parent()
	while p:
		var ap = p.get_node_or_null("AnimationTree")
		if ap:
			return ap
		p = p.get_parent()
	return null


func get_child_body_parts() -> Array[BodyPart]:
	var queue: Array[Node] = []
	var out: Array[BodyPart] = []
	queue.append_array(get_children())
	while not queue.is_empty():
		var n = queue.pop_back()
		if n is BodyPart:
			out.append(n)
		else:
			queue.append_array(n.get_children())
	return out


# returns mesh objects that are part of this part, but not
# child body parts
func get_direct_meshes() -> Array[Node3D]:
	var queue: Array[Node] = []
	var out: Array[Node3D] = []
	queue.append_array(get_children())
	while not queue.is_empty():
		var n = queue.pop_back()
		if n is MeshInstance3D:
			out.append(n)
		elif n is not BodyPart:
			queue.append_array(n.get_children())
	return out

const MEASURE_TAGS = {
	Slot.head: "swap:head",
	Slot.torso: "swap:torso",
	Slot.arm_l: "swap:arm_l",
	Slot.arm_r: "swap:arm_r",
	Slot.legs: "swap:legs",
}
func replace_with_body_part(src_part: BodyPart) -> BodyPart:
	Log.measure_start(MEASURE_TAGS[active_slot])
	# grab some references to nodes in the animation tree so we can adjust the
	# filtered tracks later on. we may find this constraining later on, but it's
	# the simplest approach i could think of for now
	var anim_tree: AnimationTree = _get_animation_tree()
	var attack_oneshot: AnimationNodeOneShot
	if anim_tree and anim_tree.tree_root is AnimationNodeBlendTree:
		attack_oneshot = anim_tree.tree_root.get_node(&"attack")

	# make a copy of the animation library on the destination host, 
	# because we're going to make destructive edits
	var dest_player: AnimationPlayer = _get_animation_player()
	var dest_anim_root: Node = dest_player.get_node(dest_player.root_node)
	var dest_anim_lib: AnimationLibrary = dest_player.get_animation_library(&"").duplicate_deep()
	dest_player.remove_animation_library(&"")
	dest_player.add_animation_library(&"", dest_anim_lib)
	
	var src_player: AnimationPlayer = src_part._get_animation_player()
	var src_anim_lib: AnimationLibrary = src_player.get_animation_library(&"")
	var src_anim_root: Node = src_player.get_node(src_player.root_node)

	var cloned_part := _do_replacement(
		src_part,
		src_anim_root,
		src_anim_lib,
		self,
		dest_anim_root,
		dest_anim_lib,
		get_child_body_parts(),
		attack_oneshot
	)

	dest_player.clear_caches()
	container.parts_changed.emit(self, cloned_part)
	queue_free()

	Log.measure_end(MEASURE_TAGS[active_slot], 200)
	return cloned_part


func _do_replacement(
	src_part: BodyPart,
	src_anim_root: Node,
	src_anim_library: AnimationLibrary,
	dest_part: BodyPart,
	dest_anim_root: Node,
	dest_anim_library: AnimationLibrary,
	parts_to_keep: Array[BodyPart],
	attack_oneshot: AnimationNodeOneShot
) -> BodyPart:
	var host: Node3D = dest_part.get_parent()
	var src_part_path: String = src_anim_root.get_path_to(src_part).get_concatenated_names()
	var dest_part_path: String = dest_anim_root.get_path_to(dest_part).get_concatenated_names()
	var part_paths_to_keep: Array[StringName] = []
	part_paths_to_keep.assign(parts_to_keep.map(func(bp: BodyPart): return dest_anim_root.get_path_to(bp).get_concatenated_names()))

	Log.debug(self, "Swapping", src_part, "for", dest_part, "src path=", src_part_path, "dest path=", dest_part_path)
	Log.debug(self, "paths to keep", part_paths_to_keep)

	# replace any extra mesh nodes the src body calls out first
	for extra_node in src_part.extra_nodes:
		var np: NodePath = src_part.get_path_to(extra_node)
		var old_node: Node3D = self.get_node_or_null(np)
		if old_node:
			old_node.get_parent().remove_child(old_node)
			old_node.queue_free()
		var cloned_node: Node3D = extra_node.duplicate()
		host.add_child(cloned_node)
		Log.debug(self, "adding extra node", np, old_node)

	# replace the main mesh node
	host.remove_child(self)
	var cloned_part: Node3D = src_part.duplicate()
	cloned_part.container = container
	host.add_child(cloned_part)
	cloned_part.active_parent_part = active_parent_part
	cloned_part.active_slot = active_slot
	# TODO: this probably won't hold up. We'll probably need some ways to override it
	cloned_part.position = dest_part.position
	cloned_part.rotation = Vector3.ZERO
	Log.debug(self, "adding main cloned part at", cloned_part.position, cloned_part.global_position)

	# restore the parts that we want to keep (e.g. arms on the torso)
	for new_child_part: BodyPart in cloned_part.get_child_body_parts():
		for old_child_part: BodyPart in parts_to_keep:
			if new_child_part.active_slot == old_child_part.active_slot:
				var new_child_parent := new_child_part.get_parent()
				new_child_parent.remove_child(new_child_part)
				old_child_part.reparent(new_child_parent, false)
				old_child_part.position = new_child_part.position
				old_child_part.active_parent_part = cloned_part
				new_child_part.queue_free()
				Log.debug(self, "reparenting", old_child_part.get_path())
				break

	# adjust the height of the torso if swapping out the legs and they're different
	# lengths. this is needed because the two are siblings but visually depend on each
	# other. i left them independent originally to give us more animation options.
	# you could imagine legs being attached to the torso or vice versa, but i'm going
	# to stick with that original decision for now and thus we need to do this
	var torso_pos_diff := Vector3.ZERO
	var torso_track_path := ""
	if active_slot == Slot.legs and src_part.container:
		var dest_torso := container._find_body_part(Slot.torso)
		var src_torso := src_part.container._find_body_part(Slot.torso)
		if dest_torso and src_torso:
			torso_track_path = dest_anim_root.get_path_to(dest_torso).get_concatenated_names()
			torso_pos_diff = (src_torso.position - src_part.position) - (dest_torso.position - position)
			Log.debug(self, "adjusting torso position from", dest_torso.position, "by", torso_pos_diff, "to", dest_torso.position + torso_pos_diff)
			dest_torso.position += torso_pos_diff

	# replace the animations, first by removing conflicting animation tracks
	# from the destination (i.e. tracks referencing the node(s) we're replacinig)
	for anim_name in dest_anim_library.get_animation_list():
		var dest_anim: Animation = dest_anim_library.get_animation(anim_name)
		var torso_pos_track := -1

		for i in range(dest_anim.get_track_count(), 0, -1):
			var np: NodePath = dest_anim.track_get_path(i - 1)
			var nps: String = np.get_concatenated_names()

			if nps == torso_track_path and dest_anim.track_get_type(i - 1) == Animation.TrackType.TYPE_POSITION_3D:
				Log.debug(self, "found torso pos track", np, i - 1)
				torso_pos_track  = i - 1

			if part_paths_to_keep.find_custom(func(ptk: String): return nps.begins_with(ptk)) >= 0:
				Log.debug(self, "Animation", anim_name, "skipping track", i - 1, "for dest", nps, np.get_concatenated_subnames())
				continue

			var remove := false
			for t in dest_part.extra_tracks:
				if nps == t:
					remove = true
			for t in src_part.extra_tracks:
				if nps == t:
					remove = true
			if nps.begins_with(dest_part_path):
				remove = true
			for extra_node in src_part.extra_nodes:
				if nps.begins_with(src_anim_root.get_path_to(extra_node).get_concatenated_names()):
					remove = true

			if remove:
				Log.debug(self, "Animation", anim_name, "removing track", i - 1, "for dest", nps)
				dest_anim.remove_track(i - 1)
				if attack_oneshot:
					attack_oneshot.set_filter_path(np, false)

		# add the relevant animation tracks from the new body part to the
		# destination animation player, if one exists
		if src_anim_library.has_animation(anim_name):
			var src_anim: Animation = src_anim_library.get_animation(anim_name)
			for i in range(src_anim.get_track_count()):
				var np: NodePath = src_anim.track_get_path(i)
				var nps: String = np.get_concatenated_names()

				if part_paths_to_keep.find_custom(func(ptk: String): return nps.begins_with(ptk)) >= 0:
					Log.debug(self, "Animation", anim_name, "skipping track", i - 1, "for src", nps, np.get_concatenated_subnames())
					continue

				var add := false
				for t in src_part.extra_tracks:
					if nps == t:
						add = true
				if nps.begins_with(src_part_path):
					add = true
				for extra_node in src_part.extra_nodes:
					if nps.begins_with(src_anim_root.get_path_to(extra_node).get_concatenated_names()):
						add = true

				if add:
					Log.debug(self, "Animation", anim_name, "adding track", i, "for src", nps, np.get_concatenated_subnames())
					src_anim.copy_track(i, dest_anim)
					if !is_equal_approx(src_anim.length, dest_anim.length):
						_stretch_track(dest_anim, dest_anim.get_track_count() - 1, src_anim.length)
					if attack_oneshot and src_part.stats.attack_cooldown > 0:
						attack_oneshot.set_filter_path(np, true)
						Log.debug(self, "Animation", anim_name, "filtering attack track", i, "for src", nps)

					#var new_idx := dest_anim.get_track_count() - 1
					#dest_anim.track_set_path(new_idx, dest_part_path)
					# TODO: if we hit this case where the parts aren't 1 for 1, we'll need this
					#if src_part_path != dest_part_path:
					#	# what? probably convert to string and then replace src prefix with dest?

		# if the torso height is changing, and any animation track pins it, we need to adjust the key frames
		if torso_pos_track >= 0 and torso_pos_diff.length() > 0:
			for i in range(dest_anim.track_get_key_count(torso_pos_track)):
				var cur_val = dest_anim.track_get_key_value(torso_pos_track, i)
				dest_anim.track_set_key_value(torso_pos_track, i, cur_val + torso_pos_diff)
				Log.debug(self, "adjusting torso position track", torso_pos_track, "key", i, "from", cur_val, "to", cur_val + torso_pos_diff)

	return cloned_part


func _stretch_track(dest_anim: Animation, track_idx: int, src_anim_len: float) -> void:
	var ratio: float = dest_anim.length / src_anim_len
	Log.debug(self, "stretching track", track_idx, "from", src_anim_len, "to", dest_anim.length, "ratio", ratio)
	for i in range(dest_anim.track_get_key_count(track_idx)):
		var orig_time := dest_anim.track_get_key_time(track_idx, i)
		dest_anim.track_set_key_time(track_idx, i, orig_time * ratio)
		Log.debug(self, "track", track_idx, "key", i, "from time", orig_time, "to time", orig_time * ratio)
