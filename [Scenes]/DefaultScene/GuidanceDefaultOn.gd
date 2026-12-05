extends Node

## 兼容旧关卡：新模板 StartPage 的 GuidanceEnabled 默认关闭 guidance，
## 这里在 StartPage 实例化后自动打开，玩家仍可用底栏引导按钮关闭。

func _ready() -> void:
	for i in range(4):
		await get_tree().process_frame

	var scene: Node = get_tree().current_scene
	if not scene:
		return

	var buttons: Array[Node] = []
	_collect_guidance_buttons(scene, buttons)
	for button: Node in buttons:
		if button.has_method("SetGuidance"):
			button.SetGuidance(true)

func _collect_guidance_buttons(node: Node, result: Array[Node]) -> void:
	if node is GuidanceEnabled:
		result.append(node)
	for child: Node in node.get_children():
		_collect_guidance_buttons(child, result)
