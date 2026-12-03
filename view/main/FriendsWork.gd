extends RefCounted

# ── 生き物と仲良くなったときの良いこと: 朝の知らせ・贈り物を拾う・持ち物・木のそばの行の文言(2026-12-03) ──────────
# Main が 1 つ持ち(Main.friends_work)、main を通して world・HUD を使う。ルールは logic/Friends.gd
const MainScript = preload("res://Main.gd")
const GameWorld = preload("res://logic/GameWorld.gd")

const KEEPSAKE_NAMES := {"feather": "羽", "pebble": "きれいな小石"}
const KEEPSAKE_UNITS := {"feather": "枚", "pebble": "個"}

var main: MainScript
var world: GameWorld:
	get:
		return main.world
var hud: Node:
	get:
		return main.get_node("HUD")

func _init(m: MainScript) -> void:
	main = m

func _who(id: String) -> String:
	return world.wildlife.SPECIES[id].name if world.wildlife.SPECIES.has(id) else "生き物"

func _tree(species: String) -> String:
	return world.forest.SPECIES[species].name if world.forest.SPECIES.has(species) else species

# 木の実の呼び名: どんぐりの木は「どんぐり」、ほかは「○○の実」
func nut_name(species: String) -> String:
	if species in ["konara", "kunugi", "mizunara", "shirakashi", "sudajii"]:
		return "%sのどんぐり" % _tree(species)
	return "%sの実" % _tree(species)

# 朝の知らせ(日付が変わったとき)
func morning_lines() -> PackedStringArray:
	var fr := world.friends
	var lines := PackedStringArray()
	var sprouted := {}  # "by:species" → 本数
	for s in fr.last_sprouted:
		var key := "%s:%s" % [s.by, s.species]
		sprouted[key] = int(sprouted.get(key, 0)) + 1
	for key in sprouted:
		var parts: PackedStringArray = key.split(":")
		lines.append("%sが埋めておいた%sから、芽が出た(%d本)" % [_who(parts[0]), nut_name(parts[1]), sprouted[key]])
	if not fr.last_cached.is_empty():
		lines.append("%sが%sを土に埋めていた(食べ忘れると、春に芽を出すかもしれない)" % [_who(fr.last_cached.by), nut_name(fr.last_cached.species)])
	if fr.last_gifts > 0:
		lines.append("餌台のそばに、生き物が何か置いていった(近づくと拾える)")
	return lines

# 歩いて近づくと、餌台のそばの贈り物を拾う
func collect() -> void:
	for g in world.friends.collect_near(main.player_pos()):
		if g.kind == "seed":
			hud.show_message("%sが置いていった%sを拾った(%sの種 +%d)" % [_who(g.by), nut_name(g.species), _tree(g.species), g.amount], 5.0)
		else:
			var n: int = int(world.friends.keepsakes.get(g.kind, 0))
			hud.show_message("%sが置いていった%sを拾った(%s %d%s。持ち物に残る)" % [_who(g.by), KEEPSAKE_NAMES[g.kind], KEEPSAKE_NAMES[g.kind], n, KEEPSAKE_UNITS[g.kind]], 5.0)

# 持ち物の仲良し度の行に足す: 「  記念品: 羽 3枚・きれいな小石 1個  埋めた実 2」
func stock_text() -> String:
	var fr := world.friends
	var parts := PackedStringArray()
	for k in fr.KEEPSAKES:
		if int(fr.keepsakes.get(k, 0)) > 0:
			parts.append("%s %d%s" % [KEEPSAKE_NAMES[k], int(fr.keepsakes[k]), KEEPSAKE_UNITS[k]])
	var text := ("  記念品: " + "・".join(parts)) if not parts.is_empty() else ""
	if not fr.caches.is_empty():
		text += "  埋めた実 %d(春に芽を出すかもしれない)" % fr.caches.size()
	return text

# 仲良くなったときの良いことの説明(持ち物と、仲良し度が上がったときの文言)
static func tame_note() -> String:
	return "畑を荒らさない・近づいても逃げない・木の実を埋める・餌台に贈り物"

# 左上に出す、生き物が埋めた実から生えた木のそばの 1 行。そばになければ ""
func wild_tree_line() -> String:
	var f := world.forest
	var i: int = f.nearest_index(main.player_pos(), main.REACH, "")
	if i < 0:
		return ""
	var t: Dictionary = f.trees[i]
	if str(t.get("wild_by", "")) == "":
		return ""
	return "%s: %sが埋めた%sから生えた木" % [_tree(str(t.species)), _who(str(t.wild_by)), nut_name(str(t.species))]
