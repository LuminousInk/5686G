"""Node selections from the owner's *exact* GLBs. All distances are metres.

Each key maps to one source node, optionally a measured street plane and exclusions.
No GLB, textures, transformed geometry or owner cache belongs in source control.
"""
# Whole scenes stay together. Exclude invisible trigger boxes, untextured editor
# guides, three test rigs and loose billboard planes with no graphics. Lower
# these prefab streets by their actual road surfaces, not the buried foundations.
PARTS = {
    "10408941057": {"crossroads": (1171, 3.835, tuple(range(1159, 1170)))},
    "12198355361": {"blackout": (116, .735, ())},
    "13991147764": {"filling_station": (992, 36.25, (554, 637, 644, 962, 990))},
    "8587855708": {
        "double": (82, 14.532, ()), "pier": (76, 14.534, (70,)),
        "shear": (91, 14.532, ()), "west_end": (38, 14.53, ()),
        "east_end": (98, 14.52, ()), "deck_chunk": 14, "fracture": 21,
        "buckled": (31, 14.53, ()), "cantilever": (106, 14.53, ()),
        "fall": (45, 14.53, ()), "bend": (8, 14.53, ()), "turn": (69, 15.83, ()),
        "fork": (60, 13.48, ()),
    },
    "7730892469": {
        "car_gate": 87, "theatre": (65, None, (58, 59, 60)), "wedge": 316, "hotel": 242, "wheel_wall": 100,
        "hulk_stack": 51, "scrap": 137, "stoop": 446, "tyres": 329, "wreck": 209,
        "bus_front": 197, "stone": 356, "avalanche": 260, "spill": 201, "rubble": 412,
        "sedan": 319, "wagon": 437, "husk": 322, "shop": 418, "arcade": 176,
        "paving": (428, .65, ()), "parking": (245, .77, ()), "apron": (30, .60, ()), "wall": 43, "dividing": 422,
    },
    "9535840182": {
        "four_way": (29, .565, ()), "asphalt": (102, .55, ()), "cracked": (108, 1.18, ()),
        "alley": (114, .625, ()), "stub": (87, .68, ()), "cut": (82, 1.11, ()),
        "bay": (58, .55, ()), "loading": (46, .32, ()), "stop_left": (52, .32, ()),
        "stop_right": (17, .32, ()),
        "road_t": (5, .792, ()), "road_y": (11, .792, ()), "street_cross": (23, .792, ()),
        "sweep": (64, .68, ()), "return": (126, .68, ()), "left_cut": (41, 1.184, ()),
        "right_cut": (76, .755, ()), "curve": (120, 1.11, ()), "bend_end": (35, 1.11, ()),
        "alley_end": (70, .585, ()), "pier_end": (93, .59, ()),
    },
    "8812190537": {
        "shambles": (74, -.225, ()), "corner": (53, -.15, ()), "mercantile": (31, -.1, ()),
        "brick": (85, -.15, ()), "tenement": (10, -.1, ()), "draper": (42, -.15, ()),
    },
    "8642648636": {
        "bench": 46, "banner": 32, "streetlight": 40, "mast": 25, "no_entry": 20,
        "dead_end": 17, "stop": 1, "warning": 6, "rail_sign": 12, "right": 7,
        "trash": 52, "litter": 49, "drift": 55, "sweepings": 35, "kerb": 38, "dumpster": 14,
    },
    "8605675662": {"snag": 23, "maple": 20, "bough": 11, "stump": 8,
                   "forked": 32, "sapling": 29, "charred": 26, "skein": 14, "lean_tree": 5},
    "8628629385": {"chain": 42, "lean": 36, "chain_end": 21, "gate": 45,
                   "short_link": 6, "open_link": 18, "sag": 39, "post": 0},
    "9484483417": {"ring": 11, "trailer": 7, "bedroll": 0},
    "8045442677": {"coach": 27, "cityliner": 13},
    "8034108219": {"cab": 15, "tractor": 7},
    "8612743191": {"lift": 22, "crane": 19, "sweeper": 25},
    "9599310299": {"loader": 77, "tipper": 21},
    "9492830542": {"engine": 5, "crusher": 16, "junk": 10, "heap": 13, "parts": 19},
    "13206239330": {
        "container": 61, "empty": 53, "freight": 26, "crate": 63, "pallet": 50, "boxes": 44,
    },
    "9530604898": {
        "glasshouse": 280, "crop": 26, "melon": 23, "gourd": 22, "spade": 20,
        "fertilizer": 16, "rail": 9, "broken_rail": 12, "planter": 2,
    },
    "10011663148": {"grocer": 64, "trolley": 18, "rack": 20},
    "10492677716": {
        "desk": 12, "files": 9, "seat": 13, "papers": 5, "typewriter": 4, "coffee": 10,
    },
    "108106412564690": {
        "gatehouse": (976, .55, ()), "portal": (551, .50, ()), "sandbags": 4428,
        "firetruck": 4803, "van": 5950, "ambulance": 5067, "fuel_trailer": 4971,
        "prime_mover": 4967, "pump": (5058, .74, ()), "shop_bay": (5051, .74, ()),
        "roundel": 4690, "broom": 5993, "yard_crane": 4629,
        "flatbed": 4798, "panel_van": 2147, "pickup": 4535, "stripped": 4530,
        "rolled_cab": 5969,
    },
    "8483872631": {
        "bank": 2569, "fronts": 76, "red_car": 349, "taxi": 345,
        "army_truck": 2694, "shuttle": 2519,
    },
    "11574854937": {
        "signal": 85, "switcher": 60, "boxcar": 13, "flatcar": 48,
        "siding": (65, 1.34, ()), "torn_rails": 38, "tank": 128,
    },
    "17074785847": {"diner": (810, .555, ())},
    "8585734338": {"airframe": 17, "wing": 1, "wingtip": 0},
    # Houston Street and the laundry on the surviving walk. Door sills
    # and porch pads, measured above the authored cellar walls.
    "12015661880": {
        "sliver": (117, 6.37, ()), "court_wing": (112, 6.15, ()),
        "printshop": (95, 5.92, ()), "burned": (74, 6.04, ()),
        "alley_shop": (64, 5.9, ()), "cafe_corner": (53, 5.94, ()),
        "flats": (31, 6.12, ()), "lodging": (19, 6.07, ()), "tailor": (10, 6.13, ()),
        "timber_brick": (106, 5.91, ()), "corner_store": (85, 5.94, ()),
        "department": (42, 6.03, ()),
    },
    "8638891696": {
        "boarding": (68, .69, ()), "porch": (56, .86, ()), "attic": (36, .84, ()),
        "duplex": (20, .73, ()), "red_house": (8, .67, ()), "gable": (46, .86, ()),
        "lean_to": (27, .42, ()),
    },
    "8639689582": {
        "wood_corner": (151, .07, ()), "collapsed": (118, .22, ()),
        "burned_end": (105, .08, ()), "store": (95, .04, ()), "printworks": (88, .03, ()),
        "dry_store": (77, .21, ()), "scorched": (51, .01, ()), "upstairs": (14, 0., ()),
        "double_gable": (40, .12, ()), "wood_row": (6, .06, ()),
        "kiosk": (126, -.045, ()), "wood_bay": (68, -.045, ()),
        "clerk": (32, -.08, ()), "frame_shop": (59, -.015, ()),
        "outside_stairs": (136, .08, ()),
    },
    # Only the individual physical signs. Omit the thumbnail and test rig.
    "85170450162138": {
        "bakery_sign": 43, "hotel_sign": 39, "parts_sign": 66, "cleaners_sign": 65,
        "cafe_sign": 52, "motel_sign": 63, "travel_sign": 45, "steak_sign": 76,
    },
    "8616614917": {
        "kennel": 18, "bowl": 7, "trike": 5, "pink_bird": 12, "yard_chair": 6,
        "parasol": 1, "cafe_chair": 3, "sunshade": 0,
    },
    "9528430690": {
        "break_left": 34, "break_right": 22, "scab": 31, "gouge": 28, "rut": 13,
        "taper": 19, "work_sign": 5, "cone": 4, "curl": 1,
    },
    "8603984443": {"pylon": 5, "struck_pylon": 2, "twisted_pylon": 0},
    "9483167217": {
        "ranch": (691, -.13, ()), "veranda": (582, -.13, ()), "turquoise": (515, -.14, ()),
        "wrecked_ranch": (671, .02, ()), "open_ranch": (653, .02, ()),
        "roof_lost": (487, .02, ()), "carport": (706, -.14, ()), "siding_heap": 718,
    },
    "7940550031": {"grill": 9, "picnic": 8, "swing": 6, "seesaw": 5, "monkey": 10},
    # Shot with the built-in curb towards the carriageway. Keys are
    # intentionally distinct even where paving widths happen to agree.
    "8643327437": {
        "walk": 4, "walk_half": 18, "walk_square": 7, "walk_bad": 12,
        "walk_end": 42, "walk_smash": 51, "walk_cove": 46, "walk_fan": 15,
        "walk_wide": 25, "walk_worn": 55, "walk_broad": 29, "walk_round": 34,
        "walk_curve": 63, "walk_bare": 0,
    },
    "13211718275": {
        "school_bunker": (469, .54, ()), "guard_annex": (115, .70, ()),
        "airlock": (873, .71, ()), "spall": 474, "detritus": 480, "detritus_b": 477,
    },
    # Keep the entire furnished tenement together, including both landings,
    # kitchen, upper flat and damaged top floor. The original porch is 3.4 m
    # above its own cellar wall. The other packs are independent parts.
    "10527996678": {"walkup": (71, 3.407, ())},
    "14503026369": {"jack": 0, "workshop": 1},
    "9485641856": {
        "supper_table": 1, "kitchen_chair": 3, "fridge": 18, "kitchen_counter": 11,
        "corner_kitchen": 32, "shaded_lamp": 131, "sofa": 134, "dresser": 135,
        "changing_table": 138, "armchair": 140, "end_table": 141, "rug": 145,
        "crib": 149, "television": 158,
    },
    "13991950186": {
        "swivel": 0, "camp_table": 1, "medical_cart": 2, "wooden_case": 3,
        "scale": 5, "iron_bed": 6, "hospital_bed": 7,
    },
    "13337984511": {
        "supper_plate": 0, "basket": 1, "saucepan": 2, "newsprint": 3, "hot_plate": 4,
        "extinguisher": 10, "soap": 11, "tin": 13, "bottle_crate": 16, "breadbox": 17,
        "stockpot": 19, "jerrycan": 20, "tumbler": 21, "milk": 22, "newspaper": 23,
        "telephone": 26, "fan": 55, "desk_lamp": 58,
    },
    # Use the weathered cooler and the individual original signs. The
    # separate thumbnail stand is display geometry and stays out of town.
    "93816830834174": {
        "toy_truck": 0, "cola_fridge": 10, "cola_clock": 28, "cola_banner": 29,
        "quantum_banner": 30, "bottle_sign": 35,
    },
    "16109879826": {"streamliner": 0},
    # Roadside remnants from the owner's station and billboard bundles.
    # These are the stripped filling post, weathered ads and shells. Leave
    # the duplicate pre-war scene, blank decal planes and previews behind.
    "7924004700": {"petrol": 1, "rocket_rate": 0, "rocket_shop": 52, "refill": 25},
    "8596329272": {"atom_board": 47, "atom_remains": 11, "rocket_board": 30,
                   "torn_board": 7, "wall_ad": 22},
    "18252554915": {"park_truck": 0, "farm_truck": 1},
    "8072986974": {"bungalow": 10, "joists": 3},
    # The original Poseidon forecourt has three separate foundations. The
    # truck and van selections skip the posed preview nodes in the archive.
    "8025101293": {"poseidon": 20, "canopy": 6, "trident": 12},
    "103871163110674": {"caravan": 5},
    "18250910839": {"sky_cab": 52, "sky_trailer": 15, "freight_bed": 73},
    "17657109307": {"vice": 1},
    "120021550592132": {"sunset": 0, "returnable": 1},
}
