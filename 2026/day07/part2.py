from dataclasses import dataclass
import re
import numpy as np

positions = {}
betweens = []
relatives = []


@dataclass
class Node:
    pos: tuple[int, int] | None
    connections: list[tuple]


with open("input.txt", "r") as fp:
    lines = fp.read().splitlines()

for line in lines:
    words = line.split()
    name = words[0]
    if words[2] == "at":
        x_str, y_str = words[3].split(",")
        positions[name] = (int(x_str), int(y_str))
    elif words[2] == "between":
        betweens.append((name, words[3], words[5]))
        positions.setdefault(name, None)
        positions.setdefault(words[3], None)
        positions.setdefault(words[5], None)
    else:
        x_str, y_str = words[2].split(",")
        relatives.append((name, (int(x_str), int(y_str)), words[-1]))
        positions.setdefault(name, None)
        positions.setdefault(words[-1], None)


def rename_location(pair: tuple[str, str]) -> None:
    new, old = pair
    if old == "SHOVEL" or old == "X":
        old, new = new, old
    if positions[old] is not None and positions[new] is None:
        positions[new] = positions.pop(old)

    for i, b in enumerate(betweens):
        betweens[i] = tuple(new if x == old else x for x in b)

    for i, r in enumerate(relatives):
        relatives[i] = (
            new if r[0] == old else r[0],
            r[1],
            new if r[2] == old else r[2],
        )


# Here, we try to remove some duplicates...

print("Before:", len(positions), len(relatives), len(betweens))

while True:
    pairs = None
    irm = None
    for i in range(len(relatives) - 1):
        a1, (dx1, dy1), b1 = relatives[i]
        for j in range(i + 1, len(relatives)):
            a2, (dx2, dy2), b2 = relatives[j]
            if dx1 == -dx2 and dy2 == -dy1:
                a2, b2 = b2, a2
                dx2 = dx1
                dy2 = dy1
            if dx1 == dx2 and dy1 == dy2:
                pairs = [(a1, a2), (b1, b2)]
            if pairs is not None:
                irm = j
                break
        if pairs is not None:
            break

    found = pairs is not None
    if pairs is not None:
        del relatives[irm]
        _ = [rename_location(p) for p in pairs]

    pair = None
    irm = None

    for i, (c, b, a) in enumerate(betweens):
        if a == b:
            pair = (c, a)
            irm = i
            break

    found = found or (pair is not None)
    if pair is not None:
        del betweens[irm]
        rename_location(pair)

    pair = None
    irm = None

    for i in range(len(betweens) - 1):
        c1, a1, b1 = betweens[i]
        for j in range(i + 1, len(betweens)):
            c2, a2, b2 = betw = betweens[j]
            extr = betw[1:]
            if c1 == c2:
                # Same central point, one of the two etremities should match
                if a1 in extr:
                    pair = (a1, extr[(extr.index(a1) + 1) % 2])
                elif b1 in extr:
                    pair = (b1, extr[(extr.index(b1) + 1) % 2])
            elif a1 in extr and b1 in extr:
                # Different mid point, check if same extremities
                pair = (c1, c2)
            if pair is not None:
                irm = j
                break
        if pair is not None:
            break

    if pair is not None:
        del betweens[irm]
        rename_location(pair)
    if pair is None and (not found):
        break

print("After:", len(positions), len(relatives), len(betweens))

nodes: dict[str, Node] = {}
for k, p in positions.items():
    nodes[k] = Node(pos=p, connections=[])

for betw in betweens:
    c, a, b = betw
    for i in betw:
        nodes[i].connections.append(betw)

for rel in relatives:
    a, d, b = rel
    nodes[a].connections.append(rel)
    nodes[b].connections.append(rel)

# print(nodes)


def get_dependency(dst: str, dep: list[str], visited: set[str]) -> None:
    node = nodes[dst]
    visited.add(dst)
    for c in node.connections:
        match c:
            case (a, (dx, dy), b):
                for neigh in (a, b):
                    if neigh in visited:
                        continue
                    other = nodes[neigh]
                    if other.pos is not None:
                        dep.append(neigh)
                    elif len(other.connections) > 1:
                        dep.append(neigh)
                        get_dependency(neigh, dep, visited)
            case (c, a, b):
                for neigh in (a, b):
                    if neigh in visited:
                        continue
                    other = nodes[neigh]
                    if other.pos is not None:
                        dep.append(neigh)
                    elif len(other.connections) > 1:
                        dep.append(neigh)
                        get_dependency(neigh, dep, visited)


x_dep = []
visited = set()
get_dependency("X", x_dep, visited)

print(len(x_dep))


print("X", nodes["X"])

for k in x_dep:
    print(k, nodes[k])


while True:
    found = False
    for c, a, b in betweens:
        pos_a = positions.get(a, None)
        pos_b = positions.get(b, None)
        pos_c = positions.get(c, None)
        if pos_a is not None and pos_b is not None and pos_c is None:
            positions[c] = ((pos_a[0] + pos_b[0]) // 2, (pos_a[1] + pos_b[1]) // 2)
            found = True
        elif pos_a is not None and pos_b is None and pos_c is not None:
            positions[b] = (2 * pos_c[0] - pos_a[0], 2 * pos_c[1] - pos_a[1])
            found = True
        elif pos_a is None and pos_b is not None and pos_c is not None:
            positions[a] = (2 * pos_c[0] - pos_b[0], 2 * pos_c[1] - pos_b[1])
            found = True

    for a, (dx, dy), b in relatives:
        pos_a = positions.get(a, None)
        pos_b = positions.get(b, None)
        if pos_a is None and pos_b is not None:
            positions[a] = (pos_b[0] + dx, pos_b[1] + dy)
            found = True
        if pos_a is not None and pos_b is None:
            positions[b] = (pos_a[0] - dx, pos_a[1] - dy)
            found = True

    if not found:
        break

print(positions["SHOVEL"])
print(positions["X"])
#
# loc_map = {}
# idx = 0
# for loc in positions:
#     if positions[loc] is None:
#         loc_map[loc] = idx
#         idx += 1
#
# n_var = 2 * len(loc_map)
# n_constraints = 2 * (len(betweens) + len(relatives))
#
# ic = 0
# b_vec = np.zeros(n_constraints)
# a_mat = np.zeros((n_constraints, n_var))
#
# for betw in betweens:
#     c, a, b = betw
#     n_unknown = sum(x in loc_map for x in betw)
#     if n_unknown == 1:
#         raise ValueError("This should not be happening")
#     if n_unknown == 0:
#         continue
#     if a in loc_map and b in loc_map and c in loc_map:
#         cols = 2 * np.array([loc_map[c], loc_map[a], loc_map[b]], dtype=np.int32)
#         a_mat[ic, cols + 0] = [2, -1, -1]
#         ic += 1
#         a_mat[ic, cols + 1] = [2, -1, -1]
#         ic += 1
#     if b not in loc_map:
#         xb, yb = positions[b]
#         cols = 2 * np.array([loc_map[c], loc_map[a]], dtype=np.int32)
#         a_mat[ic, cols + 0] = [2, -1]
#         b_vec[ic] = xb
#         ic += 1
#         a_mat[ic, cols + 1] = [2, -1]
#         b_vec[ic] = yb
#         ic += 1
#     if a not in loc_map:
#         xa, ya = positions[a]
#         cols = 2 * np.array([loc_map[c], loc_map[b]], dtype=np.int32)
#         a_mat[ic, cols + 0] = [2, -1]
#         b_vec[ic] = xa
#         ic += 1
#         a_mat[ic, cols + 1] = [2, -1]
#         b_vec[ic] = ya
#         ic += 1
#     if c not in loc_map:
#         xc, yc = positions[c]
#         cols = 2 * np.array([loc_map[a], loc_map[b]], dtype=np.int32)
#         a_mat[ic, cols + 0] = [1, 1]
#         b_vec[ic] = 2 * xc
#         ic += 1
#         a_mat[ic, cols + 1] = [1, 1]
#         b_vec[ic] = 2 * yc
#         ic += 1
#
# for a, (dx, dy), b in relatives:
#     if (a not in loc_map and b in loc_map) or (a in loc_map and b not in loc_map):
#         raise ValueError("This should not be happening")
#     if a in loc_map and b in loc_map:
#         cols = 2 * np.array([loc_map[b], loc_map[a]], dtype=np.int32)
#         a_mat[ic, cols + 0] = [1, -1]
#         b_vec[ic] = dx
#         ic += 1
#         a_mat[ic, cols + 1] = [1, -1]
#         b_vec[ic] = dy
#         ic += 1
#
# # a_mat = a_mat[:ic]
# # b_vec = b_vec[:ic]
# #
# # x = np.linalg.lstsq(a_mat, b_vec)[0]
# # ix = loc_map["X"]
# # print(x[2 * ix + 0], x[2 * ix + 1])
