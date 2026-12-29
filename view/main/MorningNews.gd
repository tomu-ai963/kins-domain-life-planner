extends RefCounted

# ── 朝の知らせ: 日付が変わったときに出す「今日の発見」と、夜のあいだに起きたこと ──
# Main.gd から分けた(レビュー C4 の続き。2026-12-29)。Main が 1 つ持ち(Main.morning_news)、main を通して world・ほかの画面を使う。
# 文言を返すだけで、ゲームの状態は変えない(日付を進めるのは GameWorld.check_new_day、出すのは Main._check_new_day)
const MainScript = preload("res://Main.gd")
const GameWorld = preload("res://logic/GameWorld.gd")
const Msg = preload("res://view/main/Messages.gd")

var main: MainScript
var world: GameWorld:
	get:
		return main.world

func _init(m: MainScript) -> void:
	main = m

# 朝の知らせの行。id は今日の発見(Forest.DAILY_EVENTS)、notice は先頭に出す知らせ(セーブを控えから戻したとき。なければ "")
func lines(id: String, notice := "") -> PackedStringArray:
	var f := world.forest
	var out := PackedStringArray(["今日の発見: " + daily_message(id)])
	if notice != "":
		out.insert(0, notice)
	var own_drops: int = f.pickups.filter(func(p): return absf(p.pos.x) <= world.land.HALF and absf(p.pos.y) <= world.land.HALF).size()
	if own_drops > 0:
		out.append("育った木の根元に種が落ちている(%dか所)" % own_drops)
	if not world.wilds.last_drops.is_empty():
		out.append("外の林で%sの種が落ちている(今日だけ。境界の外の木の根元)" % main.words._names_of(world.wilds.last_drops))
	for sp in f.last_failed:
		out.append("%sの種 %d粒は芽が出なかった" % [f.SPECIES[sp].name, f.last_failed[sp]])
	var g := world.garden
	for kind in g.last_frost:
		out.append("霜で%sが枯れた(%d区画)" % [g.CROPS[kind].name, g.last_frost[kind]])
	var p := world.pests
	for d in p.last_damage:
		out.append(damage_text(d))
	if not p.last_damage.is_empty():
		out.append("(餌台に餌や野菜を置いて生き物と仲良くなると、畑を荒らさなくなる。仲良し度 %d/%d・%d で荒らさない)" % [p.friendship, p.FRIEND_MAX, p.FRIEND_SAFE])
	var weedy: int = g.weedy_count()
	if weedy > 0:
		out.append("雑草が生えている区画がある(%d区画。E で抜く。わらを敷いた区画には生えない)" % weedy)
	if g.frost_is_near(f.today()):
		out.append("もうすぐ霜が降りる(%s)。霜に弱い野菜は枯れるので、早めに収穫を" % g.frost_date_text())
	out.append_array(main.family_talk.family_help_lines())
	if main.has_node("Visitor") and world.visitors.is_here():
		out.append("%sが訪ねてきた(C で話す)" % world.visitors.name_of(world.visitors.who()))
	var pond := world.pond
	if pond.last_gain > 0:
		out.append("%sで池に水がたまった(%d%%)" % ["雪" if is_snow_day(f.season) else "雨", pond.water])
	for c in pond.last_arrivals:
		out.append("池に%sが来た" % pond.CREATURES[c].name)
	if world.bees.last_arrivals > 0:
		out.append("空の巣箱に蜂が入った(%d箱)" % world.bees.last_arrivals)
	out.append_array(main.shiitake_work.morning_lines())
	out.append_array(main.friends_work.morning_lines())
	if world.snow.last_fell:
		out.append("雪かきの道が雪で埋まった")
	if not world.market.last_delivered.is_empty():
		out.append("冬に注文した春の種が届いた(%s)" % main.words.orders_text(world.market.last_delivered))
	return out

# ゆうべ荒らされた区画の知らせ(Pests.last_damage の 1 件)
func damage_text(d: Dictionary) -> String:
	var who: String = world.wildlife.SPECIES[d.id].name
	var crop: String = world.garden.CROPS[d.kind].name
	if d.dug:
		return "ゆうべ%sが来て、%sの区画を掘り返した(区画が空いた)" % [who, crop]
	if d.gone:
		return "ゆうべ%sが来て、%sを食べ尽くした(区画が空いた)" % [who, crop]
	return "ゆうべ%sが来て、%sをかじった(その区画の収量が半分に)" % [who, crop]

# 発見の文言。雨の日は冬なら雪になる(降るものは WeatherView3D と同じ。効き目は雨と同じ)
func daily_message(id: String) -> String:
	var f := world.forest
	if id == "rain" and is_snow_day(f.season):
		return "雪が降った。今日は全部の木と野菜に水やり済み"
	if id == "birch_seed" and f.wind_seed() != "birch":
		var name: String = f.SPECIES[f.wind_seed()].name
		return "%s(%sの種 +1)" % [Msg.SEED_ARRIVALS.get(f.wind_seed(), "風で%sの種が飛んできた") % name, name]
	if id == "cedar_seed" and f.nut_seed() != "cedar":
		var name: String = f.SPECIES[f.nut_seed()].name
		return "%s(%sの種 +1)" % [Msg.SEED_ARRIVALS.get(f.nut_seed(), "風で%sの種が飛んできた") % name, name]
	return Msg.DAILY_MESSAGES[id]

# その季節の雨の日は雪になるか(雪の積もる土地の冬だけ。降るものは WeatherView3D と同じ)
func is_snow_day(season: String) -> bool:
	return season == "winter" and world.forest.snowy_winter()
