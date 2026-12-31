extends SceneTree
const Policy = preload("res://scripts/update_policy.gd")
const Store = preload("res://scripts/update_store.gd")
const Service = preload("res://scripts/update_service.gd")
var checks := 0
var failures := 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)
func _init() -> void:
	check(Store.BUILTIN_VERSION == "1.3.47", "stable installed bootstrap version")
	check(Service.CURRENT_VERSION == "1.3.47", "stable updater version")
	check(ProjectSettings.get_setting("application/config/version") == "1.3.47", "stable project version")
	var stable := {"tag_name":"v1.3.44", "draft":false, "prerelease":false}
	var candidate := {"tag_name":"v1.3.45-test.8", "draft":false, "prerelease":true}
	var future_stable := {"tag_name":"v1.3.47", "draft":false, "prerelease":false}
	check(Policy.select_release([candidate, stable], "1.3.43", "stable") == stable, "older stable client keeps stable channel")
	check(Policy.select_release([candidate, stable], "1.3.44", "stable").is_empty(), "current stable client ignores candidate")
	check(Policy.select_release([candidate, stable], "1.3.44", "testing") == candidate, "explicit testing client accepts candidate")
	for channel in ["stable", "testing"]:
		check(Policy.select_release([candidate, stable], "1.3.45-test.8", channel).is_empty(), "candidate cannot downgrade/reinstall: " + channel)
		check(Policy.select_release([future_stable, candidate, stable], "1.3.45-test.8", channel) == future_stable, "candidate upgrades to future stable: " + channel)
		check(Policy.select_release([future_stable, candidate, stable], "1.3.44", channel) == future_stable, "44 selects final even with test8 listed: " + channel)
		check(Policy.select_release([future_stable, candidate, stable], "1.3.47", channel).is_empty(), "final cannot reinstall or downgrade: " + channel)
	var previous := {"tag_name":"v1.3.46", "draft":false, "prerelease":false}
	check(Policy.select_release([future_stable, candidate, previous], "1.3.46", "stable") == future_stable, "46 selects 47 on stable without switching channels")
	var mislabeled := candidate.duplicate();mislabeled.prerelease=false
	check(Policy.select_release([mislabeled], "1.3.44", "stable").is_empty(), "test suffix remains excluded if API flag is wrong")
	var draft := candidate.duplicate();draft.draft=true
	for channel in ["stable", "testing"]:
		check(Policy.select_release([draft], "1.3.44", channel).is_empty(), "draft remains unavailable: " + channel)
	check(Policy.compare("1.3.48-test.1", Store.BUILTIN_VERSION) > 0, "next-version update fixture is newer")
	print("Stable release metadata: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
