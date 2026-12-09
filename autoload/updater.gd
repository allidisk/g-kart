extends Node
## Auto updates from the game's GitHub releases (allidisk/g-kart).
##
## At boot (exported Windows builds only) it asks GitHub for the releases,
## pre-releases included, and if one is newer than this build's version
## (project setting application/config/version) it holds it in `latest`.
## The title screen then asks the player (UpdatePanel). If they say yes:
##   1. the release's "...-Windows.zip" downloads to <game folder>/.update/
##      and its SHA-256 is checked against the one GitHub lists,
##   2. every file in it is unpacked to .update/new/ (on a thread),
##   3. the game writes .update/install.ps1, starts it (hidden) and quits; it
##      waits for the game to close, renames each old file to "<name>.old",
##      moves the new one in (all put back if one won't move) and starts
##      the new G-Kart.exe with the same arguments.
## The next boot deletes the .old files and the .update folder.
##
## Never installs in the editor or a debug run (that would write over Godot's
## own folder): only in an exported release build.
##
## Test flags: --noupdate (don't check), --fakeversion=0.1.0-alpha.6 (pretend
## to be that version), --updatecheck (check even when not exported; still
## never installs there), --updatenow (exported: install straight away, no
## question; for testing the whole round trip), --updatezip=<path> (install
## that zip instead of downloading; still checked against the release).

signal changed

const REPO := "allidisk/g-kart"
const API := "https://api.github.com/repos/%s/releases?per_page=20" % REPO
const ASSET_SUFFIX := "-Windows.zip"
const STAGE := ".update"
const AGENT := "G-Kart-Updater"

## idle -> checking -> (none | available) -> downloading -> unpacking
## -> installing -> restarting;  any step can go to failed.
var state := "idle"
var latest := {}   # {tag, name, url, size, sha256, notes}
var error := ""
var asked := false   # the title screen asked once this run
var current := ""

var _http: HTTPRequest
var _thread: Thread
var _unpacked := 0
var _unpack_total := 1
var _unpack_err := ""
var _args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var s := a.trim_prefix("--")
		var i := s.find("=")
		_args[s.substr(0, i) if i >= 0 else s] = s.substr(i + 1) if i >= 0 else true
	current = str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	if _args.has("fakeversion"):
		current = str(_args.fakeversion)
	if can_install():
		_clean_up()
	if _args.has("noupdate") or DisplayServer.get_name() == "headless":
		return
	if can_install() or _args.has("updatecheck"):
		check()


## Only a real exported Windows build may change its own files.
func can_install() -> bool:
	return OS.has_feature("template") and OS.get_name() == "Windows" and not OS.has_feature("editor")


func game_dir() -> String:
	return OS.get_executable_path().get_base_dir()


func stage_dir() -> String:
	return game_dir().path_join(STAGE)


# --- Checking ------------------------------------------------------------------------

func check() -> void:
	_set_state("checking")
	_http = _new_http()
	_http.request_completed.connect(_on_releases)
	if _http.request(API, _headers()) != OK:
		_set_state("none")


func _on_releases(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_http.queue_free()
	_http = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		print("UPDATE check failed (%d / HTTP %d)" % [result, code])
		_set_state("none")   # (offline, rate-limited...: just play)
		return
	var list: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (list is Array):
		_set_state("none")
		return
	var best := {}
	for r: Variant in list:
		if not (r is Dictionary) or r.get("draft", false):
			continue
		var tag := str(r.get("tag_name", ""))
		if compare(tag, current) <= 0:
			continue
		if not best.is_empty() and compare(tag, best.tag) <= 0:
			continue
		for a: Variant in r.get("assets", []):
			if a is Dictionary and str(a.get("name", "")).ends_with(ASSET_SUFFIX):
				best = {
					"tag": tag,
					"name": str(r.get("name", tag)),
					"url": str(a.get("browser_download_url", "")),
					"size": int(a.get("size", 0)),
					"sha256": str(a.get("digest", "")).trim_prefix("sha256:"),
					"notes": str(r.get("body", "")),
				}
				break
	if best.is_empty():
		print("UPDATE none (this is %s)" % current)
		_set_state("none")
		return
	latest = best
	print("UPDATE available %s (this is %s)" % [latest.tag, current])
	_set_state("available")
	if _args.has("updatenow") and can_install():
		asked = true
		download()


## <0 if a is older than b, 0 the same, >0 newer. "v0.1.0-alpha.7" style:
## numbers first, then a pre-release (alpha < beta < rc < none) and its number.
static func compare(a: String, b: String) -> int:
	var ka := _key(a)
	var kb := _key(b)
	for i in maxi(ka.size(), kb.size()):
		var x: int = ka[i] if i < ka.size() else 0
		var y: int = kb[i] if i < kb.size() else 0
		if x != y:
			return 1 if x > y else -1
	return 0


static func _key(v: String) -> Array[int]:
	v = v.strip_edges().trim_prefix("v").trim_prefix("V")
	var dash := v.find("-")
	var core := v.substr(0, dash) if dash >= 0 else v
	var pre := v.substr(dash + 1) if dash >= 0 else ""
	var k: Array[int] = []
	var nums := core.split(".")
	for i in 3:
		k.append(nums[i].to_int() if i < nums.size() else 0)
	if pre == "":
		k.append_array([3, 0])
	else:
		var parts := pre.split(".")
		var rank := {"alpha": 0, "beta": 1, "rc": 2}
		k.append(int(rank.get(parts[0].to_lower(), 0)))
		k.append(parts[1].to_int() if parts.size() > 1 else 0)
	return k


# --- Downloading ---------------------------------------------------------------------

func download() -> void:
	if latest.is_empty() or not can_install():
		return
	DirAccess.make_dir_recursive_absolute(stage_dir())
	var part := stage_dir().path_join("update.zip.part")
	if FileAccess.file_exists(part):
		DirAccess.remove_absolute(part)
	if _args.has("updatezip"):   # (test: a zip already on disk instead of the download)
		DirAccess.copy_absolute(str(_args.updatezip), part)
		_set_state("downloading")
		_unpack_start.call_deferred()
		return
	_http = _new_http()
	_http.download_file = part
	_http.download_chunk_size = 1 << 20
	_http.request_completed.connect(_on_downloaded)
	_set_state("downloading")
	if _http.request(str(latest.url), _headers()) != OK:
		_fail("Couldn't start the download.")


## 0..1 while downloading or unpacking.
func progress() -> float:
	if state == "downloading" and _http:
		var total := int(latest.get("size", 0))
		if total <= 0:
			total = _http.get_body_size()
		return clampf(_http.get_downloaded_bytes() / float(maxi(total, 1)), 0.0, 1.0)
	if state == "unpacking":
		return clampf(_unpacked / float(maxi(_unpack_total, 1)), 0.0, 1.0)
	return 1.0 if state in ["installing", "restarting"] else 0.0


func downloaded_bytes() -> int:
	return _http.get_downloaded_bytes() if _http else 0


func _on_downloaded(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	_http.queue_free()
	_http = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail("The download didn't finish (%s). Check your internet and try again." % ("HTTP %d" % code if result == HTTPRequest.RESULT_SUCCESS else "error %d" % result))
		return
	_unpack_start()


func _unpack_start() -> void:
	var part := stage_dir().path_join("update.zip.part")
	var zip := stage_dir().path_join("update.zip")
	if FileAccess.file_exists(zip):
		DirAccess.remove_absolute(zip)
	DirAccess.rename_absolute(part, zip)
	_set_state("unpacking")
	_unpacked = 0
	_unpack_total = 1
	_unpack_err = ""
	_thread = Thread.new()
	_thread.start(_unpack.bind(zip, str(latest.get("sha256", "")), int(latest.get("size", 0))))


# --- Unpacking (on a thread) ---------------------------------------------------------

func _unpack(zip_path: String, sha: String, size: int) -> void:
	_unpack_err = _verify(zip_path, sha, size)
	if _unpack_err == "":
		_unpack_err = _extract(zip_path, stage_dir().path_join("new"))
	_unpack_done.call_deferred()


func _verify(path: String, sha: String, size: int) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return "The download went missing."
	if size > 0 and f.get_length() != size:
		return "The download was the wrong size. Try again."
	if sha == "":
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	_unpack_total = f.get_length() * 2   # (checking is the first half of the bar)
	while f.get_position() < f.get_length():
		ctx.update(f.get_buffer(1 << 20))
		_unpacked = f.get_position()
	if ctx.finish().hex_encode() != sha.to_lower():
		return "The download was damaged. Try again."
	return ""


func _extract(zip_path: String, out: String) -> String:
	if DirAccess.dir_exists_absolute(out):
		_remove_tree(out)
	var z := ZIPReader.new()
	if z.open(zip_path) != OK:
		return "Couldn't open the download."
	var files := z.get_files()
	var root := _common_root(files)
	var total := 0
	for f in files:
		if not f.ends_with("/"):
			total += 1
	if _unpack_total <= 1:
		_unpack_total = total
		_unpacked = 0
	var base := _unpacked
	var step := (_unpack_total - base) / float(maxi(total, 1))
	var n := 0
	for f in files:
		if f.ends_with("/"):
			continue
		var rel := f.substr(root.length())
		if rel == "" or rel.contains("..") or rel.begins_with("/") or rel.contains(":"):
			continue   # (never write outside the game folder)
		var dst := out.path_join(rel)
		DirAccess.make_dir_recursive_absolute(dst.get_base_dir())
		var data := z.read_file(f)
		var w := FileAccess.open(dst, FileAccess.WRITE)
		if w == null:
			z.close()
			return "Couldn't write the new files (is the game folder read-only?)."
		w.store_buffer(data)
		w.close()
		n += 1
		_unpacked = base + int(step * n)
	z.close()
	return "" if n > 0 else "The download was empty."


## "G-Kart/" if every entry sits in that one folder, else "".
static func _common_root(files: PackedStringArray) -> String:
	if files.is_empty():
		return ""
	var first := files[0]
	var slash := first.find("/")
	if slash < 0:
		return ""
	var root := first.substr(0, slash + 1)
	for f in files:
		if not f.begins_with(root):
			return ""
	return root


func _unpack_done() -> void:
	_thread.wait_to_finish()
	_thread = null
	if _unpack_err != "":
		_fail(_unpack_err)
		return
	_install()


# --- Installing ----------------------------------------------------------------------

func _install() -> void:
	# The game can't swap its own files while it runs (Godot keeps G-Kart.exe
	# open to read the game data from it), so a little PowerShell script does
	# it: it waits for this game to close, moves each old file to .old and the
	# new one in (putting everything back if one won't move), then starts
	# G-Kart again. The next boot tidies up (_clean_up).
	_set_state("installing")
	var ps := stage_dir().path_join("install.ps1")
	var f := FileAccess.open(ps, FileAccess.WRITE)
	if f == null:
		_fail("Couldn't write to the game folder (is it read-only?).")
		return
	var args := PackedStringArray()
	for a in OS.get_cmdline_args():
		args.append(_ps_quote(a))
	# (Engine flags don't show up there: keep the renderer the player picked,
	# e.g. the "graphical issues" launcher's D3D12.)
	var drv := RenderingServer.get_current_rendering_driver_name()
	if drv != "" and drv != "vulkan" and not OS.get_cmdline_args().has("--rendering-driver"):
		args.append_array([_ps_quote("--rendering-driver"), _ps_quote(drv)])
	f.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))   # (UTF-8 mark, for odd folder names)
	f.store_string(INSTALL_PS % [
		_ps_quote(game_dir().replace("/", "\\")),
		OS.get_process_id(),
		_ps_quote(OS.get_executable_path().get_file()),
		", ".join(args) if not args.is_empty() else "",
	])
	f.close()
	var pid := OS.create_process("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass",
		"-WindowStyle", "Hidden", "-File", ps.replace("/", "\\")])
	if pid <= 0:
		_fail("Couldn't start the installer.")
		return
	print("UPDATE installing %s (installer pid %d)" % [latest.tag, pid])
	_set_state("restarting")
	get_tree().quit()


static func _ps_quote(s: String) -> String:
	return "'" + s.replace("'", "''") + "'"


const INSTALL_PS := """$game = %s
$gamePid = %d
$exe = %s
$launch = @(%s)
$stage = Join-Path $game '.update'
$new = Join-Path $stage 'new'
try { Wait-Process -Id $gamePid -Timeout 120 -ErrorAction Stop } catch {}
Start-Sleep -Milliseconds 500
$done = @()
$ok = $true
foreach ($f in Get-ChildItem -LiteralPath $new -Recurse -File) {
	$rel = $f.FullName.Substring($new.Length + 1)
	$dst = Join-Path $game $rel
	for ($i = 0; $i -lt 30; $i++) {
		try {
			if (Test-Path -LiteralPath $dst) { Move-Item -LiteralPath $dst -Destination ($dst + '.old') -Force -ErrorAction Stop }
			New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
			Move-Item -LiteralPath $f.FullName -Destination $dst -Force -ErrorAction Stop
			break
		} catch { Start-Sleep -Seconds 1 }
	}
	if (Test-Path -LiteralPath $f.FullName) {
		$ok = $false
		$done += $dst
		break
	}
	$done += $dst
}
if (-not $ok) {
	foreach ($d in $done) {
		if (Test-Path -LiteralPath ($d + '.old')) {
			if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Force }
			Move-Item -LiteralPath ($d + '.old') -Destination $d -Force
		}
	}
	Set-Content -LiteralPath (Join-Path $stage 'failed.txt') -Value 'A file was in use.'
}
if ($launch.Count -gt 0) { Start-Process -FilePath (Join-Path $game $exe) -WorkingDirectory $game -ArgumentList $launch }
else { Start-Process -FilePath (Join-Path $game $exe) -WorkingDirectory $game }
"""


func _list_files(dir: String, rel: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir.path_join(rel))
	if d == null:
		return out
	for f in d.get_files():
		out.append(rel.path_join(f) if rel != "" else f)
	for sub in d.get_directories():
		out.append_array(_list_files(dir, rel.path_join(sub) if rel != "" else sub))
	return out


## Last update's leftovers: the .old files and the .update folder.
func _clean_up() -> void:
	if FileAccess.file_exists(stage_dir().path_join("failed.txt")):
		error = "The last update couldn't replace a file. Your game is unchanged."
		print("UPDATE last install failed")
	if DirAccess.dir_exists_absolute(stage_dir()):
		_remove_tree(stage_dir())
	for rel in _list_files(game_dir(), ""):
		if rel.ends_with(".old"):
			DirAccess.remove_absolute(game_dir().path_join(rel))


func _remove_tree(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	for sub in d.get_directories():
		_remove_tree(path.path_join(sub))
	DirAccess.remove_absolute(path)


# --- Bits ----------------------------------------------------------------------------

func _new_http() -> HTTPRequest:
	var h := HTTPRequest.new()
	h.use_threads = true
	h.max_redirects = 10
	add_child(h)
	return h


func _headers() -> PackedStringArray:
	return PackedStringArray(["User-Agent: " + AGENT, "Accept: application/vnd.github+json"])


func cancel() -> void:
	if state == "downloading" and _http:
		_http.cancel_request()
		_http.queue_free()
		_http = null
		_set_state("available")


func _fail(msg: String) -> void:
	error = msg
	print("UPDATE failed: " + msg)
	_set_state("failed")


func _set_state(s: String) -> void:
	state = s
	changed.emit()
