// Local, optional companion to wardrobe_audit.py. No filesystem access.
// Python verifies native streams and supplies little-endian, bounded records.
#include "contact_tree.hpp"
#include <iostream>
#include <iomanip>
#include <limits>

namespace lab {
constexpr Index groups = 7;
using Trees = std::array<Tree, groups>;
using Palette = std::array<float, 12>;

template<class T>
void input(T *data, std::size_t size) {
    std::cin.read(reinterpret_cast<char *>(data), std::streamsize(size * sizeof(T)));
    check(bool(std::cin), "Truncated input");
}

Index integer() {
    Index value;
    input(&value, 1);
    return value;
}

template<class T>
std::vector<T> array(std::size_t count) {
    std::vector<T> result(count);
    input(result.data(), count);
    return result;
}

struct Weight {
    Index joint;
    double x, y, z, w;
};

struct Surface {
    Mesh mesh;
    std::vector<Index> start;
    std::vector<Weight> weights;
    std::vector<Palette> matrices;
    std::vector<Index> bottom;
    std::vector<Point> reference;

    void read(Trees &trees, bool body) {
        const Index vertices = integer(), faces = integer(), joints = integer(), width = integer();
        check(vertices > 2 && vertices <= 600000 && faces && faces <= 600000 &&
              joints && joints <= 2048 && (width == 4 || width == 8), "Invalid surface counts");
        const auto rest = array<Point>(vertices);
        const auto slots = array<Index>(vertices * width);
        const auto values = array<float>(vertices * width);
        mesh.faces = array<Triangle>(faces);
        const auto kinds = array<std::uint8_t>(faces);
        matrices.resize(joints);
        mesh.points.resize(vertices);
        float lowest = std::numeric_limits<float>::infinity();
        for (Index v = 0; v < vertices; ++v) {
            for (float x : rest[v]) check(std::abs(x) < 10000.f, "Invalid point");
            lowest = std::min(lowest, rest[v][1]);
            start.push_back(Index(weights.size()));
            double sum = 0;
            for (Index k = v*width; k < (v+1)*width; ++k) {
                const double w = values[k];
                check(w >= 0 && w <= 1 && slots[k] < joints, "Invalid influence");
                if (w > 0) weights.push_back({slots[k], rest[v][0]*w, rest[v][1]*w, rest[v][2]*w, w});
                sum += w;
            }
            check(std::abs(1-sum) < .001, "Invalid skin weights");
        }
        start.push_back(Index(weights.size()));
        if (!body) for (Index v = 0; v < vertices; ++v)
            if (rest[v][1] <= lowest + .02) bottom.push_back(v);
        for (Index i = 0; i < faces; ++i) {
            for (Index v : mesh.faces[i]) check(v < vertices, "Index out of range");
            check(kinds[i] < groups && ((kinds[i] == 0) == body), "Invalid contact group");
            trees[kinds[i]].add(mesh, i);
        }
    }

    void pose() {
        input(matrices.data(), matrices.size());
        for (const auto &pose : matrices)
            for (float n : pose) check(std::abs(n) < 10000.f, "Invalid matrix");
        for (Index v = 0; v < mesh.points.size(); ++v) {
            Axis p{};
            for (Index k = start[v]; k < start[v+1]; ++k) {
                const auto &w = weights[k];
                const auto &m = matrices[w.joint];
                for (int d = 0; d < 3; ++d) {
                    const float *row = &m[d*4];
                    p[d] += row[0]*w.x + row[1]*w.y + row[2]*w.z + row[3]*w.w;
                }
            }
            mesh.points[v] = {float(p[0]), float(p[1]), float(p[2])};
        }
    }

    void ground() {
        if (reference.empty()) for (Index v : bottom) reference.push_back(mesh.points[v]);
        float low = mesh.points.front()[1];
        for (const auto &v : mesh.points) low = std::min(low, v[1]);
        double max_d2 = 0;
        for (Index i = 0; i < bottom.size(); ++i) {
            const Axis d = difference(mesh.points[bottom[i]], reference[i]);
            max_d2 = std::max(max_d2, dot(d, d));
        }
        std::cout << ' ' << low << ' ' << std::sqrt(max_d2);
    }
};

void scan() {
    static_assert(sizeof(Point)==12 && sizeof(Triangle)==12 && sizeof(Palette)==48);
    check(integer() == 0x3157434d, "Unexpected scan format or byte order");
    const Index frames = integer();
    check(frames > 0 && frames <= 160000, "Invalid sample count");
    Surface actor, garment;
    Trees trees;
    actor.read(trees, true);
    garment.read(trees, false);
    std::cout << std::setprecision(10);
    for (Index tick = 0; tick < frames; ++tick) {
        actor.pose();
        garment.pose();
        for (auto &tree : trees) tree.refit();
        std::cout << tick;
        garment.ground();
        for (Index i = 0; i < groups; ++i)
            for (Index j = i+1; j < groups; ++j) {
                const Hit hit = trees[i].compare(trees[j]);
                std::cout << ' ' << hit.count << ' ' << hit.first.first << ' ' << hit.first.second;
            }
        std::cout << '\n';
    }
    check(std::cin.peek() == EOF, "Trailing data");
}
}  // namespace lab

int main() {
    std::ios_base::sync_with_stdio(false);
    std::cin.tie(nullptr);
    try {
        lab::scan();
        return 0;
    } catch (const std::exception &error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
}
