extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const L := preload("FlightText.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const Voyage := Run.Voyage
const Ordeals := Voyage.Ordeals

static func reserve(r: Run) -> String:
	if r.uses_defense():
		if not r.defense_limit(): return ""
		return L.msg("campaign_text_defense")%[r.defense,r.defense_limit()]
	return L.msg("campaign_text_rescues")%r.rescues

static func trigger_status(r: Run,n: int) -> String:
	if r.unlimited(n):
		return L.msg("campaign_text_triggers_stacks_total")%[r.uses.get(n,0),r.gains.get(n,0)]
	return L.msg("campaign_text_triggers_stacks")%[r.uses.get(n,0),r.trigger_limit(n),r.gains.get(n,0)]

static func stage_name(r: Run,id: int) -> String:
	var slot := Voyage.BOSS.find(id)
	if slot<0 or slot>=r.schedule.size(): return Voyage.NAMES[id]
	return (L.msg("campaign_text_finale") if id==15 else "")+L.t(Voyage.Stats.ROWS[r.schedule[slot]][Voyage.Stats.NAME])

static func title(plan: Voyage) -> String:
	if plan.endless: return L.msg("campaign_text_endless")%plan.endless + ("    "+L.t(Voyage.Stats.ROWS[plan.boss_key][Voyage.Stats.NAME]) if plan.boss_key!="" else "")
	if plan.boss_key!="": return (L.msg("campaign_text_finale") if plan.enhanced else "")+L.t(Voyage.Stats.ROWS[plan.boss_key][Voyage.Stats.NAME])
	return Voyage.NAMES[plan.id]

const TERMS := [Msg.campaign_text_hp,Msg.campaign_text_damage,Msg.campaign_text_damage_taken_while_guarded]
static func ordeal(choice: Dictionary) -> String:
	var k: int = choice.kind
	if L.english and k==2: return L.msg("campaign_text_guarded_foes_take_less_damage")%choice.percent
	return L.fmt(Msg.campaign_text_enemy,[TERMS[k],Msg.campaign_text_pattern if k==2 else Msg.campaign_text_pattern_2,choice.percent])

static func summary(contract: Ordeals) -> String:
	if contract.history.is_empty(): return Msg.campaign_text_no_ordeals
	var effects := PackedStringArray()
	if contract.hull>1: effects.append(L.msg("campaign_text_hp_2")%[(contract.hull-1)*100])
	if contract.power>1: effects.append(L.msg("campaign_text_damage_2")%[(contract.power-1)*100])
	if contract.received<1: effects.append(L.msg("campaign_text_guard")%[(1-contract.received)*100])
	return "   ".join(effects)
