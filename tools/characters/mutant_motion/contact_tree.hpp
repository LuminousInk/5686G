// Optional offline scanner. Build one hierarchy per surface group, then refit
// it for each sampled skin. All boxes and vertex positions are in metres.
#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <stdexcept>
#include <utility>
#include <vector>

namespace lab {

using Index = std::uint32_t;
using Point = std::array<float, 3>;
using Axis = std::array<double, 3>;
using Triangle = std::array<Index, 3>;

inline void check(bool ok, const char *message) {
    if (!ok) throw std::runtime_error(message);
}

inline Axis difference(Point a, Point b) {
    return {double(a[0])-b[0], double(a[1])-b[1], double(a[2])-b[2]};
}

inline Axis cross(Axis a, Axis b) {
    return {a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]};
}

inline double dot(Axis a, Axis b) {
    return a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
}

struct Box {
    Point low, high;

    void extend(const Box &b) {
        for (int k = 0; k < 3; ++k) {
            low[k] = std::min(low[k], b.low[k]);
            high[k] = std::max(high[k], b.high[k]);
        }
    }

    bool meets(const Box &other) const {
        for (int k = 0; k < 3; ++k)
            if (high[k] < other.low[k] || other.high[k] < low[k]) return false;
        return true;
    }

    float span(int k) const { return high[k] - low[k]; }
    float size() const { return span(0) + span(1) + span(2); }
};

struct Face {
    Point a, b, c;
    Box bounds() const {
        Box box{a, a};
        box.extend({b, b});
        box.extend({c, c});
        return box;
    }
};

// Closed triangles. Test the two planes, all edge cross products and the
// in-plane edge normals needed by coplanar pairs. No gameplay tolerance.
inline bool intersects(const Face &a, const Face &b) {
    Axis e[] = {difference(a.b, a.a), difference(a.c, a.b), difference(a.a, a.c)};
    Axis f[] = {difference(b.b, b.a), difference(b.c, b.b), difference(b.a, b.c)};
    Axis g[] = {difference(b.a, a.a), difference(b.b, a.a), difference(b.c, a.a)};
    auto separates = [&](Axis n) {
        const double x = dot(n, e[0]), y = -dot(n, e[2]);
        const double u = dot(n, g[0]), v = dot(n, g[1]), w = dot(n, g[2]);
        return std::max({0., x, y}) < std::min({u, v, w}) ||
               std::min({0., x, y}) > std::max({u, v, w});
    };
    const Axis na = cross(e[0], e[1]), nb = cross(f[0], f[1]);
    if (separates(na) || separates(nb)) return false;
    for (auto i : e) for (auto j : f) if (separates(cross(i, j))) return false;
    for (auto i : e) if (separates(cross(na, i))) return false;
    for (auto j : f) if (separates(cross(nb, j))) return false;
    return true;
}

struct Hit {
    std::uint64_t count = 0;
    std::pair<int, int> first{-1, -1};
    void add(Index a, Index b) {
        std::pair<int, int> value{int(a), int(b)};
        if (count == 0 || value < first) first = value;
        ++count;
    }
};

struct Mesh {
    std::vector<Point> points;
    std::vector<Triangle> faces;
    Face triangle(Index i) const {
        const auto &t = faces[i];
        return {points[t[0]], points[t[1]], points[t[2]]};
    }
};

class Tree {
    struct Entry {
        Index original;
        Box box;
    };
    struct Node {
        Box box;
        Index first, end, left, right;
        bool leaf() const { return left == 0; }
    };
    const Mesh *mesh = nullptr;
    std::vector<Entry> entries;
    std::vector<Node> nodes;

    Index build(Index start, Index end) {
        Box box = entries[start].box;
        for (Index i = start + 1; i < end; ++i) box.extend(entries[i].box);
        const Index here = Index(nodes.size());
        nodes.push_back({box, start, end, 0, 0});
        if (end - start <= 5) return here;
        int axis = box.span(1) > box.span(0) ? 1 : 0;
        if (box.span(2) > box.span(axis)) axis = 2;
        const Index mid = (start + end) / 2;
        std::nth_element(entries.begin()+start, entries.begin()+mid, entries.begin()+end,
            [axis](const Entry &a, const Entry &b) {
                return a.box.low[axis]+a.box.high[axis] < b.box.low[axis]+b.box.high[axis];
            });
        const Index left = build(start, mid);
        const Index right = build(mid, end);
        nodes[here].left = left;
        nodes[here].right = right;
        return here;
    }

    void visit(Index i, const Tree &other, Index j, Hit &out) const {
        const Node &a = nodes[i], &b = other.nodes[j];
        if (!a.box.meets(b.box)) return;
        if (a.leaf() && b.leaf()) {
            for (Index p = a.first; p < a.end; ++p) {
                const Entry &x = entries[p];
                if (!x.box.meets(b.box)) continue;
                for (Index q = b.first; q < b.end; ++q) {
                    const Entry &y = other.entries[q];
                    if (x.box.meets(y.box) &&
                            intersects(mesh->triangle(x.original), other.mesh->triangle(y.original)))
                        out.add(x.original, y.original);
                }
            }
        } else if (b.leaf() || (!a.leaf() && a.box.size() > b.box.size())) {
            visit(a.left, other, j, out);
            visit(a.right, other, j, out);
        } else {
            visit(i, other, b.left, out);
            visit(i, other, b.right, out);
        }
    }

public:
    void add(const Mesh &owner, Index face) {
        mesh = &owner;
        entries.push_back({face, {}});
    }
    void refit() {
        if (entries.empty()) return;
        for (auto &entry : entries) entry.box = mesh->triangle(entry.original).bounds();
        if (nodes.empty()) {
            build(0, Index(entries.size()));
            return;
        }
        // Children always have a larger index than their parent.
        for (auto it = nodes.rbegin(); it != nodes.rend(); ++it) {
            auto &node = *it;
            if (node.leaf()) {
                node.box = entries[node.first].box;
                for (Index k = node.first+1; k < node.end; ++k) node.box.extend(entries[k].box);
            } else {
                node.box = nodes[node.left].box;
                node.box.extend(nodes[node.right].box);
            }
        }
    }
    Hit compare(const Tree &other) const {
        Hit hit;
        if (!(nodes.empty() || other.nodes.empty())) visit(0, other, 0, hit);
        return hit;
    }
};

}  // namespace lab
