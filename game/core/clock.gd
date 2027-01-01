extends RefCounted
## The hour repairs are counted with: the one of the site the game comes from, never the one of the device, which
## anybody can move. Between two answers of the site it goes on with the time the game has been running.
## Without network it waits: what passed while the game was shut counts as soon as the site answers again.

var known := 0.0  # seconds since 1970 at the last answer, 0 if the site never answered
var at := Time.get_ticks_msec()  # of this run, when `known` was true


func now() -> float:
	return known + (Time.get_ticks_msec() - at) / 1000.0 if known > 0.0 else 0.0


func set_to(seconds: float) -> void:
	known = seconds
	at = Time.get_ticks_msec()


## Seconds since 1970 from the Date header of an answer, such as "Fri, 01 Jan 2027 10:42:25 GMT"; 0 if it cannot be read.
static func read(date: String) -> float:
	var p := date.strip_edges().split(" ", false)
	if p.size() != 6 or p[5] != "GMT":
		return 0.0
	var month := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"].find(p[2]) + 1
	if month == 0 or not p[1].is_valid_int() or not p[3].is_valid_int():
		return 0.0
	return Time.get_unix_time_from_datetime_string("%s-%02d-%sT%s" % [p[3], month, p[1], p[4]])
