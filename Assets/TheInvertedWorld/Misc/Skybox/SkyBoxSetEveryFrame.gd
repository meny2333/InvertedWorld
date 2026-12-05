@tool
extends WorldEnvironment

const P3_SKYBOX_SHADER: Shader = preload("res://Assets/TheInvertedWorld/Misc/Skybox/P3Skybox.gdshader")

@export var starRotationRefTransform: Node3D
@export var skyBrightness: float = 1.0
@export var voronoiTexZ: float = 0.0
@export var gradientZ: float = 0.0
@export var starTrailIntensity: float = 1.0

func _process(_delta: float) -> void:
	if not environment or not environment.sky:
		return

	# AnimationPlayer selects the active sky through the WorldEnvironment resource.
	var material: ShaderMaterial = environment.sky.sky_material as ShaderMaterial
	if not material or material.shader != P3_SKYBOX_SHADER:
		return

	_setFloat(material, &"sky_brightness", skyBrightness)
	_setFloat(material, &"voronoi_tex_z", voronoiTexZ)
	_setFloat(material, &"gradient_z", gradientZ)
	_setFloat(material, &"star_trail_intensity", starTrailIntensity)

	if starRotationRefTransform:
		# The imported animation mirrors Unity's X axis, which reverses roll.
		var roll: float = -starRotationRefTransform.global_basis.orthonormalized().get_euler().z
		_setFloat(material, &"star_rotation", roll)

func _setFloat(material: ShaderMaterial, parameter: StringName, value: float) -> void:
	var previousValue: Variant = material.get_shader_parameter(parameter)
	if previousValue == null or not is_equal_approx(float(previousValue), value):
		material.set_shader_parameter(parameter, value)
