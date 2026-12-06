class_name Records
extends RefCounted
## Time Trial bests, kept between sessions in user://records.cfg: per track
## and lap count, the best total time and the best single lap (and who set them).

const PATH := "user://records.cfg"


static func best(track: String, laps: int) -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	var key := "%s_%d" % [track, laps]
	return {
		"total": float(cfg.get_value(key, "total", -1.0)), "total_by": str(cfg.get_value(key, "total_by", "")),
		"lap": float(cfg.get_value(key, "lap", -1.0)), "lap_by": str(cfg.get_value(key, "lap_by", "")),
	}


## Saves whatever was beaten (unless save is off); returns which ("total", "lap").
static func submit(track: String, laps: int, total: float, best_lap: float, driver: String, save := true) -> Array[String]:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	var key := "%s_%d" % [track, laps]
	var beaten: Array[String] = []
	var old_total := float(cfg.get_value(key, "total", -1.0))
	if old_total < 0.0 or total < old_total:
		cfg.set_value(key, "total", total)
		cfg.set_value(key, "total_by", driver)
		beaten.append("total")
	var old_lap := float(cfg.get_value(key, "lap", -1.0))
	if best_lap > 0.0 and (old_lap < 0.0 or best_lap < old_lap):
		cfg.set_value(key, "lap", best_lap)
		cfg.set_value(key, "lap_by", driver)
		beaten.append("lap")
	if save and not beaten.is_empty():
		cfg.save(PATH)
	return beaten
