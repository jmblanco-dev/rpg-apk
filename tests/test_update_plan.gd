extends "res://tests/test_case.gd"
## update.json y la decisión entre parche (.pck), APK completo o página web.

const SHA_APK := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const SHA_PCK := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const APK := "project-aether.apk"

const RELEASE := """{
	"tag_name": "v0.2.0",
	"html_url": "https://example.com/release",
	"assets": [
		{"name": "project-aether.apk", "size": 27000000, "browser_download_url": "https://example.com/a.apk"},
		{"name": "project-aether.pck", "size": 9000000, "browser_download_url": "https://example.com/p.pck"},
		{"name": "update.json", "size": 300, "browser_download_url": "https://example.com/update.json"}
	]
}"""

var manifest_text := JSON.stringify({
	"version": "0.2.0",
	"native_build": "abc123",
	"apk": {"name": "project-aether.apk", "size": 27000000, "sha256": SHA_APK},
	"pck": {"name": "project-aether.pck", "size": 9000000, "sha256": SHA_PCK},
})


func _plan(manifest: Dictionary, local_native: String, rejected: String = "") -> UpdateChecker.ReleaseInfo:
	var info := UpdateChecker.parse_release(RELEASE, APK)
	return UpdateChecker.plan_update(info, manifest, local_native, rejected, APK)


func test_same_native_build_uses_patch() -> void:
	var info := _plan(UpdateChecker.parse_manifest(manifest_text), "abc123")
	assert_eq(info.kind, UpdateChecker.Kind.PATCH)
	assert_eq(info.download_url, "https://example.com/p.pck")
	assert_eq(info.size, 9000000)
	assert_eq(info.sha256, SHA_PCK)
	assert_eq(info.native_build, "abc123")


func test_different_native_build_needs_apk() -> void:
	var info := _plan(UpdateChecker.parse_manifest(manifest_text), "otro")
	assert_eq(info.kind, UpdateChecker.Kind.APK)
	assert_eq(info.download_url, "https://example.com/a.apk")
	assert_eq(info.sha256, SHA_APK)


func test_rejected_patch_falls_back_to_apk() -> void:
	var info := _plan(UpdateChecker.parse_manifest(manifest_text), "abc123", "0.2.0")
	assert_eq(info.kind, UpdateChecker.Kind.APK, "un parche que falló al arrancar no se vuelve a ofrecer")


func test_release_without_manifest_uses_apk_without_hash() -> void:
	var info := _plan({}, "abc123")
	assert_eq(info.kind, UpdateChecker.Kind.APK)
	assert_eq(info.size, 27000000)
	assert_eq(info.sha256, "")


func test_manifest_for_another_version_is_ignored() -> void:
	var manifest := UpdateChecker.parse_manifest(manifest_text.replace("0.2.0", "0.1.9"))
	assert_eq(_plan(manifest, "abc123").kind, UpdateChecker.Kind.APK)


func test_release_without_files_opens_page() -> void:
	var info := UpdateChecker.parse_release("{\"tag_name\": \"v0.2.0\", \"html_url\": \"https://example.com/release\"}", APK)
	assert_eq(info.kind, UpdateChecker.Kind.PAGE)
	assert_eq(info.download_url, "https://example.com/release")


func test_invalid_manifests_are_rejected() -> void:
	assert_eq(UpdateChecker.parse_manifest(""), {})
	assert_eq(UpdateChecker.parse_manifest("no es json"), {})
	assert_eq(UpdateChecker.parse_manifest("{\"version\": \"0.2.0\"}"), {}, "sin native_build")
	var bad_hash := UpdateChecker.parse_manifest(manifest_text.replace(SHA_PCK, "corto"))
	assert_false(bad_hash.has("pck"), "un hash inválido invalida esa entrada")
	assert_eq(_plan(bad_hash, "abc123").kind, UpdateChecker.Kind.APK)
