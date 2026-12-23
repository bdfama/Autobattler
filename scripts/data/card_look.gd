class_name CardLook
extends Resource
## A card design (data/card_looks): frames per element plus where the windows of that frame
## are. All rects are in units of a 174x261 card (CardFace.BASE).

const DEFAULT := &"gold"

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
## Folder with 288x432 frames: <element>.png and bridge.png.
@export_dir var folder: String = ""
@export var name_rect: Rect2
@export var art_rect: Rect2
@export var text_rect: Rect2
## Sockets: element left, cost or caster portrait right, combo type in the middle.
@export var element_rect: Rect2
@export var cost_rect: Rect2
@export var type_rect: Rect2
@export var unlocked_by_default: bool = false


## Frame file of a card; neutral cards use the light frame.
func frame_path(element: CardData.Element, combo_type: int) -> String:
	var file := "bridge"
	if combo_type != CardData.ComboType.BRIDGE:
		file = "light" if element == CardData.Element.NEUTRAL else CardData.element_name(element).to_lower()
	return folder.path_join(file + ".png")


## The look of the running class (outside a run: the class picked last): the one chosen for it
## if owned, else the class's own, else gold.
static func current() -> CardLook:
	var player: PlayerClassData = RunState.player_class if RunState.active else null
	if player == null:
		player = CardDB.get_class_data(StringName(SaveManager.last_class))
	return for_class(player)


static func for_class(player: PlayerClassData) -> CardLook:
	var chosen := DEFAULT
	if player != null:
		var picked := StringName(SaveManager.card_looks.get(String(player.id), ""))
		chosen = picked if SaveManager.owns_look(picked) else player.card_look
	return CardDB.card_looks.get(chosen, CardDB.card_looks.get(DEFAULT))
