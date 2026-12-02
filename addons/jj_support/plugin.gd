## Adds the jj-support Android plugin (bin/*.aar, built by
## tools/android-plugins/build_support.sh) and its libraries to Android
## exports: the JJBilling and JJImagePicker singletons. Needs "Use Gradle
## Build" on in the Android preset.
@tool
extends EditorPlugin

var _export_plugin: AndroidExportPlugin


func _enter_tree() -> void:
	_export_plugin = AndroidExportPlugin.new()
	add_export_plugin(_export_plugin)


func _exit_tree() -> void:
	remove_export_plugin(_export_plugin)
	_export_plugin = null


class AndroidExportPlugin extends EditorExportPlugin:
	const AAR := "jj_support/bin/jj-support-release.aar"
	## Keep in step with tools/android-plugins/jj-support/build.gradle.
	const DEPENDENCIES := [
		"com.android.billingclient:billing-ktx:8.0.0",
		"androidx.exifinterface:exifinterface:1.3.7",
	]

	func _get_name() -> String:
		return "JJSupport"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	## Path is relative to res://addons/.
	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([AAR])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(DEPENDENCIES)
