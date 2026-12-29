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
    },
    "8812190537": {
        "shambles": (74, -.225, ()), "corner": (53, -.15, ()), "mercantile": (31, -.1, ()),
        "brick": (85, -.15, ()), "tenement": (10, -.1, ()), "draper": (42, -.15, ()),
    },
    "8642648636": {
        "bench": 46, "banner": 32, "streetlight": 40, "mast": 25, "no_entry": 20,
        "dead_end": 17, "stop": 1, "warning": 6, "rail_sign": 12, "right": 7,
        "trash": 52, "litter": 49, "kerb": 38, "dumpster": 14,
    },
    "8605675662": {"snag": 23, "maple": 20, "bough": 11, "stump": 8},
    "8628629385": {"chain": 42, "lean": 36, "chain_end": 21, "gate": 45},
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
        "roundel": 4690, "broom": 5993,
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
}
