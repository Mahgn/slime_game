extends RefCounted

# New authored floor plan. IDs retain gameplay roles, not old geometry.
const NEW_MAP_ID := "masonry_dungeon_fixed"
const PASSAGE_WIDTH := 3.6
const REGION_TITLES := {"brood":"Нижние помещения", "garden":"Оранжерея", "water":"Водосбор", "service":"Служебные комнаты", "trial":"Верхний зал"}

static func rooms() -> Dictionary:
	var result: Dictionary = {}
	var specs := _specs()
	for id: String in specs:
		var spec: Dictionary = specs[id]
		var room: Dictionary = spec.duplicate(true)
		room.theme = id
		room.region_title = REGION_TITLES[spec.region]
		room.footprint = _footprint(id, spec.half)
		room.spawn = spec.center + spec.spawn
		room.enemy_spawns = _global(spec.enemies, spec.center)
		room.walk_points = _global(spec.walk, spec.center)
		room.review_anchor = spec.center + spec.get("review", Vector3.ZERO)
		room.links = []
		room.exits = []
		room.ports = {}
		room.port_paths = {}
		for key: String in ["enemies","walk","review"]: room.erase(key)
		if id == "archive":
			room.reward = "core"
			room.lore = "Второй слот открыт до конца попытки."
			room.reward_position = spec.center + Vector3(0,0,1)
		result[id] = room
	result.summit.exit_point = result.summit.center + Vector3(0,0,-5.35)
	for link: Dictionary in connections():
		var path: Array = link.path
		for side: int in 2:
			var id: String = link.a if side == 0 else link.b
			var neighbor: String = link.b if side == 0 else link.a
			var at: Vector3 = path[0] if side == 0 else path[-1]
			var beyond: Vector3 = path[1] if side == 0 else path[-2]
			var normal: Vector3 = (link.normal if side == 0 else -link.normal) if link.get("doorway",false) else (beyond-at).normalized()
			result[id].ports[neighbor] = {"position":at,"normal":normal,"width":link.width}
			result[id].links.append(neighbor)
			result[id].exits.append(neighbor)
			result[id].port_paths[neighbor] = [at-normal*1.4,at]
	return result

static func _footprint(id: String, half: Vector2) -> PackedVector2Array:
	if id in ["entry","spring","hub"]:
		var notch := 1.6 if id == "entry" else 2.5
		var depth := 1.7 if id == "hub" else 1.5
		return PackedVector2Array([Vector2(-half.x,-half.y),Vector2(half.x,-half.y),Vector2(half.x,half.y-depth),Vector2(half.x-notch,half.y-depth),Vector2(half.x-notch,half.y),Vector2(-half.x,half.y)])
	if id == "barracks":
		return PackedVector2Array([Vector2(-half.x,-half.y),Vector2(half.x,-half.y),Vector2(half.x,half.y),Vector2(-half.x+1.8,half.y),Vector2(-half.x+1.8,half.y-2.0),Vector2(-half.x,half.y-2.0)])
	return PackedVector2Array([Vector2(-half.x,-half.y),Vector2(half.x,-half.y),Vector2(half.x,half.y),Vector2(-half.x,half.y)])

static func _global(points: Array, origin: Vector3) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for at: Vector3 in points: result.append(origin+at)
	return result

static func connections() -> Array:
	# Shared door planes replace only the seven former short floor strips.
	# The three actual corridor paths below are unchanged from the baseline.
	var result: Array = [
		_door("entry","barracks",Vector3(-10,0,5),Vector3.FORWARD),
		_door("barracks","cistern",Vector3(-10,0,-7.25),Vector3.FORWARD),
		_door("barracks","spring",Vector3(-3.4,0,-1),Vector3.RIGHT),
		_door("spring","furnace",Vector3(3,0,-6.5),Vector3.FORWARD),
		_door("cistern","furnace",Vector3(-3,0,-15),Vector3.RIGHT),
		_door("furnace","archive",Vector3(10.25,0,-14),Vector3.RIGHT),
	]
	for edge: Array in [
		["furnace","hub",[Vector3(3,0,-18),Vector3(3,0,-20),Vector3(4,0,-20),Vector3(4,0,-22)]],
		["cistern","hub",[Vector3(-10,0,-21.5),Vector3(-10,0,-27),Vector3(-2,0,-27)]],
		["archive","hub",[Vector3(17,0,-18.5),Vector3(17,0,-27),Vector3(10,0,-27)]]
	]: result.append({"a":edge[0],"b":edge[1],"path":edge[2],"width":PASSAGE_WIDTH,"doorway":false})
	result.append(_door("hub","summit",Vector3(4,0,-33.5),Vector3.FORWARD))
	return result

static func _door(a: String, b: String, at: Vector3, normal: Vector3) -> Dictionary:
	return {"a":a,"b":b,"path":[at,at],"normal":normal,"width":PASSAGE_WIDTH,"doorway":true}

static func mechanisms(attempt: int) -> Dictionary:
	var shift := -0.35 if attempt%2 == 0 else 0.35
	return {"gates":[
		{"name":"ReleaseGate","position":Vector3(3,0,-6.5+shift),"rotation":0.0,"width":PASSAGE_WIDTH,"phase":0.0,"rooms":["spring","furnace"],"drive_offset":Vector3(0.7,0,1.8)},
		{"name":"WaterDrive","position":Vector3(-9.5,-0.55,-15.375),"rotation":0.0,"width":2.7,"phase":1.4,"rooms":["cistern"]},
		{"name":"TrialGate","position":Vector3(4,0,-33.5+shift),"rotation":0.0,"width":PASSAGE_WIDTH,"phase":2.2,"rooms":["hub","summit"],"drive_offset":Vector3(0.7,0,1.8)}],
		"membrane":{"position":Vector3(-3,0,-15),"rotation":0.0,"width":PASSAGE_WIDTH}}

static func _specs() -> Dictionary:
	return {
		"entry":{"title":"Место пробуждения","region":"brood","subtitle":"Ты провалился в старое подземелье. Мастер принял тебя за авантюриста. Найди дорогу к своим.",
			"center":Vector3(-10,0,9.5),"half":Vector2(4.8,4.5),"spawn":Vector3(0,0,2),"review":Vector3(0,0,0.7),"waves":[],"enemies":[],
			"walk":[Vector3(0,0,2),Vector3.ZERO,Vector3(0,0,-2.5),Vector3(2,0,0),Vector3(-2,0,1)]},
		"barracks":{"title":"Кормовое помещение","region":"brood","subtitle":"Здесь выращивают корм для обитателей. Кислота жуков растворяет органические преграды.",
			"center":Vector3(-9.3,0,-1.125),"half":Vector2(5.9,6.125),"spawn":Vector3(0,0,3.2),"waves":[["acid"]],"enemies":[Vector3(1.8,0,-0.8)],
			"walk":[Vector3(0,0,3.2),Vector3.ZERO,Vector3(0,0,-3.4),Vector3(3.5,0,0),Vector3(1.8,0,-0.8),Vector3(-2,0,0)]},
		"spring":{"title":"Выводная комната","region":"brood","subtitle":"Паучий секрет удерживает добычу и механизмы. Удерживай E возле останков, чтобы поглотить приём.",
			"center":Vector3(2.3,0,-1.75),"half":Vector2(5.7,4.75),"spawn":Vector3(-3.2,0,0),"waves":[["sticky"]],"enemies":[Vector3(1.0,0,-0.6)],
			"walk":[Vector3(-3.2,0,0),Vector3.ZERO,Vector3(0,0,-2.5),Vector3(1,0,-0.6),Vector3(1,0,2)]},
		"cistern":{"title":"Камера водосбора","region":"water","subtitle":"Обойди чашу по сухому полу или спустись в воду. Клей на приводе останавливает течение.",
			"center":Vector3(-9.5,0,-14.375),"half":Vector2(6.5,7.125),"spawn":Vector3(-3.5,0,4.8),"review":Vector3(-3.6,0,0),
			"waves":[["sticky","sticky","sticky"]],"enemies":[Vector3(-3.7,0,-2.6),Vector3(3.7,0,-2.6),Vector3(3.7,0,2.7)],
			"walk":[Vector3(-3.5,0,4.8),Vector3(-3.6,0,0),Vector3(-3.5,0,-4),Vector3(0,0,-5),Vector3(3.5,0,-4),Vector3(3.5,0,0),Vector3(3.5,0,4.8),Vector3(0,0,5.1),Vector3(0,-0.275,3.5),Vector3(0,-0.55,2.3),Vector3(0,-0.55,0)]},
		"furnace":{"title":"Грибная оранжерея","region":"garden","subtitle":"На грядах выращивают пищу для подземелья. Кислота откроет короткий проход к водосбору.",
			"center":Vector3(3.625,0,-12.25),"half":Vector2(6.625,5.75),"spawn":Vector3(0,0,3.5),"waves":[["acid","acid","acid"]],
			"enemies":[Vector3(-2,0,-1.7),Vector3(2,0,-1.7),Vector3(1.8,0,1.8)],
			"walk":[Vector3(0,0,3.5),Vector3.ZERO,Vector3(0,0,-3.5),Vector3(-3,0,-2),Vector3(3.3,0,-1),Vector3(-2,0,-1.7),Vector3(2,0,-1.7),Vector3(1.8,0,1.8)]},
		"archive":{"title":"Кладовая ядра","region":"service","subtitle":"Среди старых записей осталось ядро. E — открыть второй слот. Можно пройти мимо.",
			"center":Vector3(15.875,0,-14),"half":Vector2(5.625,4.5),"spawn":Vector3(-2.7,0,0),"waves":[],"enemies":[],
			"walk":[Vector3(-2.7,0,0),Vector3.ZERO,Vector3(0,0,1),Vector3(0,0,-3),Vector3(2.5,0,0)]},
		"hub":{"title":"Мастерская смотрителя","region":"service","subtitle":"Здесь обслуживали всё подземелье. За решёткой — зал последнего стража.",
			"center":Vector3(4,0,-27.75),"half":Vector2(6,5.75),"spawn":Vector3(0,0,3.2),"waves":[["acid","sticky"]],"enemies":[Vector3(-2.4,0,-0.7),Vector3(2.4,0,-0.7)],
			"walk":[Vector3(0,0,3.2),Vector3.ZERO,Vector3(-4.3,0,0),Vector3(4.3,0,0),Vector3(0,0,-3.4),Vector3(-2.4,0,-0.7),Vector3(2.4,0,-0.7)]},
		"summit":{"title":"Зал последнего стража","region":"trial","subtitle":"Мастер завершит испытание после победы над стражем. За шлюзом — путь к семье.",
			"center":Vector3(4,0,-40.25),"half":Vector2(7,6.75),"spawn":Vector3(0,0,4),"waves":[["guardian"]],"enemies":[Vector3(0,0,-1.5)],
			"walk":[Vector3(0,0,4),Vector3.ZERO,Vector3(-4,0,0),Vector3(4,0,0),Vector3(-3,0,-3),Vector3(3,0,-3),Vector3(0,0,-5.35)]}
	}
