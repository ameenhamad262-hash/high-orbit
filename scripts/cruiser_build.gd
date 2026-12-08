extends "res://scripts/flagship_build.gd"
## cruiser_build.gd - the meshes of the Meridian class cruisers (ESV MERIDIAN, and the support fleet's ESV HALCYON
## and ESV ORISON, which are copied from her). About 1030 units = 5 km, shown at its real size.
##
## The class is the Dawnbreaker's smaller sister: it uses the flagship's code for the armoured bow face, so its guns
## are part of the hull too -
##   * the main gun runs inside the hull: its muzzle opens in the middle of the bow face, under a long knife prow
##   * two secondary MACs open in the corners of the bow face, one on each side of the main gun
##   * the accelerator coils of the main gun show along a narrow trench on the spine
## but it keeps its own lines: a lower, flatter deck, a long tapering bow, the single command tower with its bridge
## deck, three engines, and long light-grey plating in its own pattern.
## Numbers are in sketch space (+y DOWN), like warship_build.gd.

# z, deck half-width, deck y, beam, upper knuckle y, lower knuckle y, keel half-width, keel y, trench half-width, depth
const C_HULL := [
	[-470.0, 66.0, -64.0, 98.0, -42.0, 40.0, 56.0, 66.0, 0.0, 0.0],
	[-440.0, 78.0, -72.0, 106.0, -46.0, 38.0, 50.0, 68.0, 0.0, 0.0],
	[-400.0, 84.0, -76.0, 112.0, -48.0, 38.0, 44.0, 68.0, 0.0, 0.0],
	[-344.0, 84.0, -76.0, 112.0, -48.0, 38.0, 44.0, 68.0, 0.0, 0.0],
	[-336.0, 84.0, -76.0, 112.0, -48.0, 38.0, 44.0, 68.0, 10.0, 8.0],
	[200.0, 84.0, -76.0, 112.0, -48.0, 38.0, 44.0, 68.0, 10.0, 8.0],
	[270.0, 76.0, -73.0, 101.0, -46.0, 35.0, 40.0, 63.0, 10.0, 8.0],
	[340.0, 64.0, -68.0, 86.0, -42.0, 30.0, 33.0, 55.0, 10.0, 8.0],
	[396.0, 52.0, -62.0, 70.0, -37.0, 25.0, 27.0, 47.0, 10.0, 7.0],
	[408.0, 50.0, -61.0, 68.0, -36.0, 25.0, 26.0, 46.0, 0.0, 0.0],
	[452.0, 42.0, -56.0, 58.0, -32.0, 22.0, 23.0, 42.0, 0.0, 0.0],
]


func _init(warship) -> void:
	super(warship)
	hull_t = C_HULL
	has_macs = true
	carrier_decks = false
	open_bays = true
	engines_t = ENGINES
	hangar_z = HANGAR_Z
	hangar_size = Vector2(42, 82)
	hangar_y = -2.0
	window_z = WINDOW_Z
	domes_t = DOMES
	greeble_n = 300
	greeble_z = Vector2(-430, 380)
	greeble_side = Vector2(-400, 200)
	plate_row = 18.0                               # long panels, but shorter and with wider seams than the flagship's
	plate_len = Vector2(80, 170)
	plate_gap = 0.45
	plate_var = 0.08
	plate_odd = 0.05
	strip_z = Vector2(-400, 200)
	strip_y = [-46.0, 36.0]
	ext_gun = false
	# the bow face: a smaller main gun, the MACs close beside it, and a longer, sharper prow than the flagship's
	muzzle_r = 18.0
	muzzle_cy = -4.0
	bore_len = 160.0
	mac_x = 42.0
	mac_r = 8.0
	prow_tip = 538.0
	prow_top = Vector2(20.0, -44.0)
	cut_bottom = -28.0
	chin_top_x = 24.0
	chin_len = 40.0
	coil_z = Vector2(-300, 380)
	coils = 14
	coil_r = 14.0
	trench_w = 10.0
	three_tier = false
