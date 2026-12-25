@tool
extends EditorPlugin

const Factory = preload("factory.gd")
const MENU := "S7 Characters"
var window: Window
var panel: VBoxContainer
var kind: OptionButton
var title: LineEdit
var code: LineEdit
var info: Label
var template: EditorResourcePicker

func _enter_tree() -> void:
	add_tool_menu_item(MENU, _open_window)

func _open_window() -> void:
	if not is_instance_valid(window):
		_build_window()
	if window.visible:
		window.grab_focus()
		return
	var scale := EditorInterface.get_editor_scale()
	window.popup_centered_clamped(Vector2i(Vector2(460, 420) * scale), 0.85)
	title.grab_focus()

func _build_window() -> void:
	window = Window.new()
	window.visible = false
	window.title = MENU
	window.exclusive = false
	window.transient = true
	window.close_requested.connect(window.hide)
	EditorInterface.get_base_control().add_child(window)
	var scroll := ScrollContainer.new()
	window.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, roundi(14 * EditorInterface.get_editor_scale()))
	panel = VBoxContainer.new()
	margin.add_child(panel)
	panel.name = "S7 Characters"
	kind = OptionButton.new()
	kind.add_item("Герой")
	kind.add_item("Враг")
	panel.add_child(kind)
	title = LineEdit.new()
	title.placeholder_text = "Имя персонажа"
	panel.add_child(title)
	code = LineEdit.new()
	code.placeholder_text = "ID, например birn_03"
	panel.add_child(code)
	_button("Create Character",false)
	var label := Label.new()
	label.text = "Шаблон для копирования"
	panel.add_child(label)
	template = EditorResourcePicker.new()
	template.base_type = "Resource"
	template.tooltip_text = "Перетащите сюда карточку HeroData или EnemyData из FileSystem."
	panel.add_child(template)
	_button("Duplicate Character",true)
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.text = "Для копирования перетащите карточку .tres в поле шаблона. Откройте результат в FileSystem."
	panel.add_child(info)


func _button(caption: String, copy: bool) -> void:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(_create.bind(copy))
	panel.add_child(button)

func _create(copy: bool) -> void:
	var source: Resource = template.edited_resource if copy else null
	if copy and not source:
		info.text = "Сначала укажите карточку в поле шаблона."
		return
	var factory := Factory.new()
	var card := factory.make(kind.selected==0,title.text,code.text,source)
	if not card:
		info.text = factory.error
		return
	EditorInterface.get_resource_filesystem().scan()
	info.text = "Создано "+card.resource_path+"\n"+("Добавьте карточку в Party Data → Heroes." if kind.selected==0 else "Назначьте карточку точке появления врага.")

func _exit_tree() -> void:
	remove_tool_menu_item(MENU)
	if is_instance_valid(window):
		window.hide()
		window.queue_free()
		window = null

