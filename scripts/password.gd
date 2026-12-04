extends RefCounted

# A 16-cell, binary dot matrix: progress/version byte plus CRC-8.
static func encode(cleared: Array) -> int:
	var payload := 0xA0
	for stage in cleared:
		if stage in range(4):
			payload |= 1 << int(stage)
	return payload | (_crc(payload) << 8)

static func decode(matrix: int) -> Dictionary:
	if matrix < 0 or matrix > 65535:
		return {"valid": false}
	var payload := matrix & 255
	if payload >> 4 != 0xA or _crc(payload) != matrix >> 8:
		return {"valid": false}
	var cleared: Array = []
	for i in 4:
		if payload & (1 << i):
			cleared.append(i)
	# Campaign progress is sequential; reject impossible but correctly checksummed grids.
	if (payload & 15) not in [0, 1, 3, 7, 15]:
		return {"valid": false}
	return {"valid": true, "cleared": cleared}

static func code(matrix: int) -> String:
	return "AGZ-%04X" % matrix

static func parse_code(text: String) -> int:
	var clean := text.strip_edges().to_upper().trim_prefix("AGZ-")
	if clean.length() != 4 or not clean.is_valid_hex_number():
		return -1
	return clean.hex_to_int()

static func _crc(value: int) -> int:
	var crc := value
	for i in 8:
		crc = ((crc << 1) ^ 0x07) & 255 if crc & 128 else (crc << 1) & 255
	return crc
