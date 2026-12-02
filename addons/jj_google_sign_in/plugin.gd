## Adds the JJGoogleSignIn Android plugin (bin/*.aar, built by
## tools/android-plugins/build_google_sign_in.sh) and its libraries to
## Android exports. Needs "Use Gradle Build" on in the Android preset.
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
	const AAR := "jj_google_sign_in/bin/jj-google-sign-in-release.aar"
	## Keep in step with tools/android-plugins/jj-google-sign-in/build.gradle.
	const DEPENDENCIES := [
		"androidx.credentials:credentials:1.3.0",
		"androidx.credentials:credentials-play-services-auth:1.3.0",
		"com.google.android.libraries.identity.googleid:googleid:1.1.1",
		"org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1",
	]

	func _get_name() -> String:
		return "JJGoogleSignIn"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	## Path is relative to res://addons/.
	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray([AAR])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(DEPENDENCIES)
