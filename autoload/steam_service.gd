extends Node
## Steam, through the GodotSteam GDExtension in addons/godotsteam (the same
## add-on Project Seedling uses). Optional: if the add-on is missing, Steam
## isn't running, or `-- --no-steam` is passed, `available` is false and the
## game plays exactly as before (Online falls back to LAN by address).
##
## TEMPORARY: we use Valve's test App ID 480 ("Spacewar") until G-Kart has its
## own. Steam shows you as playing Spacewar. When the real App ID arrives,
## change APP_ID here (and steam_appid.txt next to the exe) - nowhere else.
##
## Lobbies:
##   host_lobby()     a friends-only lobby; Online hosts the race on it, and
##                    friends join from the Steam friends list ("Join game")
##                    or from an invite (invite_friends(): the overlay).
##   join_requested   fires when you accept an invite / pick "Join game"
##                    while the game is running; Online takes you there.

signal lobby_ready(lobby_id: int)           ## our lobby exists (we're hosting on it)
signal lobby_failed(reason: String)
signal lobby_entered(lobby_id: int)         ## we joined someone's lobby
signal join_requested(lobby_id: int)        ## a friend's invite / "Join game"

const APP_ID := 480   # TEMPORARY: Valve's test app (Spacewar)
const MAX_MEMBERS := 8

var available := false
var steam_id := 0
var persona := ""
## Lobby we're in (hosting or joined), 0 if none.
var lobby_id := 0
## Set by "+connect_lobby <id>" on the command line (launched from an invite).
var launch_lobby := 0

var _steam: Object = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Headless runs (tests, recordings) never touch Steam.
	if "--no-steam" in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless" \
			or not Engine.has_singleton("Steam"):
		return
	_steam = Engine.get_singleton("Steam")
	if not _steam.isSteamRunning():
		_steam = null
		return
	var r: Dictionary = _steam.steamInitEx(APP_ID, true)   # true: callbacks run on their own
	if int(r.get("status", 1)) != 0:
		push_warning("Steam didn't start: %s" % r.get("verbal", ""))
		_steam = null
		return
	available = true
	steam_id = _steam.getSteamID()
	persona = _steam.getPersonaName()
	_steam.lobby_created.connect(_on_lobby_created)
	_steam.lobby_joined.connect(_on_lobby_joined)
	_steam.join_requested.connect(func(lobby: int, _friend: int) -> void: join_requested.emit(lobby))
	# "Join game" on a friend in the Steam friends list (their rich presence "connect").
	_steam.join_game_requested.connect(func(_friend: int, connect: String) -> void:
		var lobby := _lobby_from(connect)
		if lobby != 0:
			join_requested.emit(lobby))
	# Launched by accepting an invite while the game wasn't running.
	launch_lobby = _lobby_from(" ".join(OS.get_cmdline_args()) + " " + str(_steam.getLaunchCommandLine()))
	_steam.setRichPresence("status", "In the menus")


# --- Lobbies ---------------------------------------------------------------------------

## Open a friends-only lobby. lobby_ready / lobby_failed follow.
func host_lobby() -> void:
	if not available:
		lobby_failed.emit("Steam isn't running")
		return
	_steam.createLobby(_k("LOBBY_TYPE_FRIENDS_ONLY"), MAX_MEMBERS)


func _on_lobby_created(result: int, id: int) -> void:
	if result != _k("RESULT_OK"):
		lobby_failed.emit("Steam couldn't make a lobby (result %d)" % result)
		return
	lobby_id = id
	_steam.setLobbyJoinable(id, true)
	_steam.setLobbyData(id, "name", "%s's race" % persona)
	_steam.setLobbyData(id, "game", "g-kart")
	_steam.setRichPresence("connect", "+connect_lobby %d" % id)   # "Join game" in the friends list
	lobby_ready.emit(id)


## Join a friend's lobby. lobby_entered / lobby_failed follow.
func join_lobby(id: int) -> void:
	if not available:
		lobby_failed.emit("Steam isn't running")
		return
	_steam.joinLobby(id)


func _on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if response != _k("CHAT_ROOM_ENTER_RESPONSE_SUCCESS"):
		var why: String = {
			_k("CHAT_ROOM_ENTER_RESPONSE_DOESNT_EXIST"): "that race has ended",
			_k("CHAT_ROOM_ENTER_RESPONSE_FULL"): "that lobby is full",
			_k("CHAT_ROOM_ENTER_RESPONSE_NOT_ALLOWED"): "not allowed to join",
		}.get(response, "Steam error %d" % response)
		lobby_failed.emit("Couldn't join: %s" % why)
		return
	lobby_id = id
	if _steam.getLobbyOwner(id) != steam_id:   # (hosts get this too, for their own lobby)
		lobby_entered.emit(id)


func leave_lobby() -> void:
	if available and lobby_id != 0:
		_steam.leaveLobby(lobby_id)
		_steam.setRichPresence("connect", "")
	lobby_id = 0


## The Steam overlay's invite window for our lobby (needs the overlay: start
## the game normally, not from the editor's embedded game view).
func invite_friends() -> void:
	if available and lobby_id != 0:
		_steam.activateGameOverlayInviteDialog(lobby_id)


## Our lobby as a SteamMultiplayerPeer (host), or a client peer for a joined lobby.
func make_peer(host: bool) -> MultiplayerPeer:
	if not available or lobby_id == 0 or not ClassDB.class_exists("SteamMultiplayerPeer"):
		return null
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = peer.host_with_lobby(lobby_id) if host else peer.connect_to_lobby(lobby_id)
	if err != OK:
		push_warning("SteamMultiplayerPeer failed (%d)" % err)
		return null
	return peer


func set_status(text: String) -> void:
	if available:
		_steam.setRichPresence("status", text)


func _exit_tree() -> void:
	leave_lobby()


## A Steam constant by name (the add-on may be missing, so no `Steam.X` here).
static func _k(constant: String) -> int:
	return ClassDB.class_get_integer_constant("Steam", constant)


## The lobby id in "+connect_lobby <id>" (0 if there isn't one).
static func _lobby_from(text: String) -> int:
	var parts := text.split(" ", false)
	for i in parts.size() - 1:
		if parts[i] == "+connect_lobby":
			return parts[i + 1].to_int()
	return 0
