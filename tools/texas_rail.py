"""Simplify FRA passenger tracks into two continuous branches at the playable yard."""

import itertools
import json

import networkx as nx
import numpy as np
from shapely.geometry import LineString


def branches(file, xy, yard, origin):
    graph = nx.Graph()
    for feature in json.loads(file.read_text())["features"]:
        if feature["properties"]["STATEAB"] != "TX":
            continue
        points = xy(np.array(feature["geometry"]["coordinates"]))
        graph.add_edge(
            tuple(points[0].round(1)),
            tuple(points[-1].round(1)),
            points=points,
            weight=LineString(points).length,
        )
    # FRA snapshot omits a short link near New Braunfels. Bound that repair.
    small, big = sorted(nx.connected_components(graph), key=len)
    gap, u, v = min(
        (np.linalg.norm(np.subtract(x, y)), x, y) for x in small for y in big
    )
    if gap > 25:
        raise ValueError("Check the disconnected FRA segments")
    graph.add_edge(u, v, points=np.array([u, v]), weight=gap)

    def nearest(target):
        return min(graph, key=lambda p: np.linalg.norm(np.subtract(target, p)))

    path = nx.shortest_path(
        graph, nearest([0, 0]), nearest([0, 14000]), weight="weight"
    )
    points = []
    for u, v in itertools.pairwise(path):
        p = graph[u][v]["points"]
        points.extend(p if tuple(p[0].round(1)) == u else p[::-1])
    route = np.round(LineString(points).simplify(12).coords).astype(int)
    x, z = origin
    west, east = yard["main"][0], yard["main"][-1]
    tail = yard["passing"][-1]
    # Tie into the single west lead and the midpoint of the two eastern tracks.
    south = [
        [x + west[0], z + west[1]],
        [x - 60, z + 130],
        [x - 20, z + 185],
        [x + 82, z + 267],
    ]
    north = [
        [x + east[0], z + (east[1] + tail[1]) / 2],
        [x + 123, z + 26],
        [x + 155, z - 12],
        [x + 146, z - 83],
        [x + 64, z - 154],
        [x - 52, z - 222],
    ]
    south.extend([[int(u), int(-v)] for u, v in route[::-1] if 130 < v < 7000])
    # Keep the rail span west of the I-35 truss through the San Marcos cut.
    south = [[min(x, 1026), z] if -2550 <= z <= -2460 else [x, z] for x, z in south]
    north.extend([[int(u), int(-v)] for u, v in route if v > 7620])
    south.extend([[-28, -85], [30, -8]])
    return south, north
