class_name TokenHud
extends RefCounted
## The bar block over a UnitToken: what is built into it, how high it reaches and where it
## sits (over the head, clear of neighbours and the header).

## Bottom of the lowest chip row, above the bars and marks.
const CHIPS_BOTTOM := -30.0


## The stem, the HP bar, the Block and Shield strips, the charge blocks, level and item dots
## and the row for the status chips.
static func build(token: UnitToken, level: int, is_enemy: bool, items: int) -> void:
	token._hud = Control.new()
	token._hud.z_index = 1
	token._hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token.add_child(token._hud)
	# Ties lifted bars to their unit.
	token._stem = token._bar_rect(Color(1, 1, 1, 0.55), Rect2(-1, -3, 2, 0))
	token._stem.visible = false
	token._bar_rect(Color(0, 0, 0, 0.8), Rect2(-token._bar_width / 2.0 - 1, -15, token._bar_width + 2, 7))
	token._hp_bar = token._bar_rect(Color("ff6b6b") if is_enemy else Color("7fd69c"), Rect2(-token._bar_width / 2.0, -14, token._bar_width, 5))
	token._block_bar = token._bar_rect(BlockShields.STRIP, Rect2(-token._bar_width / 2.0, -14, 0, 2))
	token._shield_bar = token._bar_rect(ShieldLook.COLOR, Rect2(-token._bar_width / 2.0, -15, 0, 3))
	token._shields = BlockShields.new()
	token._shields_at = -40.0 if items > 0 else -33.0 # Over the item dots.
	token._hud.add_child(token._shields)
	token._blocks = ChargeBlocks.new()
	token._blocks.name = "Charge"
	token._blocks.position = Vector2(-token._bar_width / 2.0 - 1, -8)
	token._blocks.size = Vector2(token._bar_width + 2, ChargeBlocks.HEIGHT)
	token._blocks.visible = false
	token._hud.add_child(token._blocks)
	if level > 1:
		var lv := TokenNumbers.outlined("%d" % level, 13, UiKit.SAND)
		lv.position = Vector2(-token._bar_width / 2.0 - 12, -21)
		token._hud.add_child(lv)
	for i in items:
		var dot := token._bar_rect(UiKit.GOLD, Rect2(-token._bar_width / 2.0 + i * 8, -22, 5, 5))
		dot.tooltip_text = ""
	token._chips = Control.new()
	token._chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	token._hud.add_child(token._chips)


## The bars sit above the head, lifted clear of neighbours, never under the top bar.
static func place(token: UnitToken) -> void:
	if token._intent != null and token._intent.visible:
		place_intent(token)
	var up := reach(token) + bars_up(token)
	token._hud_drop = maxf(UnitToken.TOP_BAR + up - token.position.y + token.hud_lift, 0.0) if token.board != null else 0.0
	token._hud.position = Vector2(token.size.x / 2.0, token._hud_drop - token.hud_lift - bars_up(token))
	token._stem.position.y = -3.0 + bars_up(token)
	if token.is_charmed():
		token._heart.position = Vector2(0, roundf(-reach(token) - 14.0 + sin(Time.get_ticks_msec() / 220.0) * 3.0))


## How far the bar block (intent, chips, marks, bars) reaches above its anchor.
static func reach(token: UnitToken) -> float:
	var high := 16.0 # Height of the bars above the token; status chips reach higher.
	if token._chip_count() > 0:
		high = -chips_top(token)
	elif token._shields != null and token._shields.count > 0:
		high = -token._shields_at
	if token._intent != null and token._intent.visible:
		high = -token._intent.position.y
	if token.is_marked_queued():
		high = maxf(high, 43.0)
	var matchup := token._hud.get_node_or_null("Matchup") as Control
	if matchup != null and matchup.visible:
		high = maxf(high, 48.0)
	return high


static func bars_up(token: UnitToken) -> float:
	return UnitToken.BLOCKS_UP if token._blocks != null and token._blocks.visible else 0.0


## Where the lowest chip row ends: above the shields, if any.
static func chips_bottom(token: UnitToken) -> float:
	return token._shields_at if token._shields != null and token._shields.count > 0 else CHIPS_BOTTOM


## Top of the highest chip row, relative to the bars.
static func chips_top(token: UnitToken) -> float:
	return chips_bottom(token) - mini(ceili(token._chip_count() / float(TokenChips.CHIPS_PER_ROW)), TokenChips.CHIP_ROWS) * TokenChips.CHIP_HEIGHT


static func intent_bottom(token: UnitToken) -> float:
	if token._chip_count() > 0:
		return chips_top(token) - 1.0
	if token._shields != null and token._shields.count > 0:
		return token._shields_at - 1.0
	return -23.0 if token._level > 1 else -17.0


## Over the bars, the shields and the status chips.
static func place_intent(token: UnitToken) -> void:
	var under := intent_bottom(token)
	token._intent.position = Vector2(-roundf(token._intent.size.x / 2.0), under - IntentTag.HEIGHT)


## The area of the bars, marks and chips in board coordinates, before any lift.
static func rect(token: UnitToken) -> Rect2:
	var left := -token._bar_width / 2.0 - 1
	var right := token._bar_width / 2.0 + 1
	var top := -15.0
	for child: Control in token._hud.get_children():
		if child == token._stem or child == token._chips or child == token._preview or not child.visible:
			continue
		left = minf(left, child.position.x)
		right = maxf(right, child.position.x + child.size.x)
		top = minf(top, child.position.y if child == token._shields or child == token._intent else maxf(child.position.y, -29.0))
	if token._chip_count() > 0:
		top = minf(top, chips_top(token) + 1)
		for chip: Control in token._chips.get_children():
			left = minf(left, chip.position.x)
			right = maxf(right, chip.position.x + chip.size.x)
	var bottom := ChargeBlocks.HEIGHT - 8.0 if bars_up(token) > 0.0 else -3.0
	return Rect2(token.position + Vector2(token.size.x / 2.0 + left, top + token._hud_drop - bars_up(token)), Vector2(right - left, bottom - top))


## The blinking end of the HP bar that this turn takes (LossCut).
static func place_loss(token: UnitToken, max_hp: int) -> void:
	if token._loss == null:
		return
	var left := clampf(float(token._shown_hp - token._lost) / maxf(max_hp, 1), 0.0, 1.0) * token._bar_width
	token._loss.position = token._hp_bar.position + Vector2(left, 0)
	token._loss.size = Vector2(maxf(token._hp_bar.size.x - left, 0.0), token._hp_bar.size.y)
	token._loss.visible = token._lost > 0 and token._loss.size.x > 0.0
