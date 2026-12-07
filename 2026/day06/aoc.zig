const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len < 2) {
        return error.MissingInputFile;
    }

    const file = try std.Io.Dir.cwd().openFile(init.io, args[1], .{ .mode = .read_only });
    defer file.close(init.io);

    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer arena.deinit();
    const gpa = arena.allocator();

    var node_map: std.AutoHashMap(usize, usize) = .init(gpa);
    var edges_vec: std.ArrayList([2]usize) = .empty;

    var buf: [4096]u8 = undefined;
    var reader = file.reader(init.io, &buf);

    while (try reader.interface.takeDelimiter('\n')) |line| {
        var pivot: usize = 0;
        while (line[pivot] != '-') : (pivot += 1) {}
        const idx = try std.fmt.parseUnsigned(usize, line[0..pivot], 10);
        try node_map.put(idx, 0);
        var iter = std.mem.splitScalar(u8, line[pivot + 1 ..], ',');
        while (iter.next()) |p| {
            const other_idx = try std.fmt.parseUnsigned(usize, p, 10);
            try node_map.put(other_idx, 0);
            try edges_vec.append(gpa, .{ idx, other_idx });
        }
    }

    const edges = try edges_vec.toOwnedSlice(gpa);

    const n_node = node_map.count();
    var nodes: []usize = try gpa.alloc(usize, n_node);
    var key_iter = node_map.keyIterator();
    var inode: usize = 0;
    while (key_iter.next()) |key_ptr| : (inode += 1) {
        nodes[inode] = key_ptr.*;
    }
    std.mem.sort(usize, nodes, {}, std.sort.asc(usize));
    for (nodes, 0..) |node, i| {
        try node_map.put(node, i);
    }

    var adj = try gpa.alloc([]u2, n_node);
    var shortest = try gpa.alloc([]u32, n_node);
    for (0..n_node) |i| {
        adj[i] = try gpa.alloc(u2, n_node);
        shortest[i] = try gpa.alloc(u32, n_node);
        @memset(adj[i], 0);
    }

    var degree: []u8 = try gpa.alloc(u8, n_node);
    @memset(degree, 0);
    for (0..edges.len) |ie| {
        const i = node_map.get(edges[ie][0]).?;
        const j = node_map.get(edges[ie][1]).?;
        adj[i][j] = 1;
        adj[j][i] = 1;
        degree[i] += 1;
        degree[j] += 1;
        edges[ie] = .{ i, j };
    }

    var n_bnd_node: usize = 0;
    for (degree) |d| {
        if (d < 4) n_bnd_node += 1;
    }

    // sort edges by degree if the nodes so that boundary edges are first
    std.mem.sort([2]usize, edges, degree, struct {
        pub fn less_than(degrees: []const u8, a: [2]usize, b: [2]usize) bool {
            if (@max(degrees[a[0]], degrees[a[1]]) < @max(degrees[b[0]], degrees[b[1]])) {
                return true;
            }
            return @min(degrees[a[0]], degrees[a[1]]) < @min(degrees[b[0]], degrees[b[1]]);
        }
    }.less_than);

    const outer = try gpa.alloc(usize, n_bnd_node);
    try get_loop(gpa, outer, edges[0..n_bnd_node], degree);

    var iout: usize = 1;
    while (degree[outer[iout]] > 2) : (iout += 1) {}
    const n1 = iout + 1;
    iout += 1;
    while (degree[outer[iout]] > 2) : (iout += 1) {}
    const n2 = iout - n1 + 2;

    var grid: [][]usize = try gpa.alloc([]usize, n1);
    var coords: [][2]usize = try gpa.alloc([2]usize, n_node);
    var touched: []bool = try gpa.alloc(bool, n_node);
    @memset(touched, false);

    for (0..n1) |i| {
        grid[i] = try gpa.alloc(usize, n2);
    }

    for (0..n1) |j| {
        const node = outer[j];
        grid[0][j] = node;
        touched[node] = true;
        coords[node] = .{ 0, j };
    }
    for (1..n2) |i| {
        const node = outer[n1 + i - 1];
        grid[i][n1 - 1] = node;
        touched[node] = true;
        coords[node] = .{ i, n1 - 1 };
    }
    for (1..n1) |i| {
        var j: usize = n2 - 1;
        while (j > 0) : (j -= 1) {
            const top = grid[i - 1][j - 1];
            const right = grid[i][j];
            var node: usize = 0;
            while (node < nodes.len) : (node += 1) {
                if (touched[node]) continue;
                if (adj[top][node] == 1 and adj[right][node] == 1) break;
            }
            if (node == nodes.len) {
                return error.CouilleDansLePotage;
            }
            grid[i][j - 1] = node;
            coords[node] = .{ i, j - 1 };
            touched[node] = true;
        }
    }

    var writer = std.Io.File.stdout().writer(init.io, &buf);

    const part1 = nodes[grid[n1 / 2][n2 / 2]];
    try writer.interface.print("Part 1: {}\n", .{part1});

    const part2 = coords_to_position(coords[node_map.get(2026).?]);
    try writer.interface.print("Part 2: {},{}\n", .{ part2[0], part2[1] });

    // compute_shortest_distance(shortest, adj);
    //
    // var min_max: u32 = @intCast(n_node);
    // var part1: usize = n_node;
    // for (nodes, 0..) |node_id, i| {
    //     const max_i = std.mem.max(u32, shortest[i]);
    //     if (max_i < min_max) {
    //         part1 = node_id;
    //         min_max = max_i;
    //     }
    // }
    // try writer.interface.print("Part 1: {}\n", .{part1});

    try writer.flush();
}

pub fn get_loop(gpa: std.mem.Allocator, outer: []usize, bndedges: []const [2]usize, degrees: []const u8) !void {
    const edge0 = bndedges[0];
    var touched = try gpa.alloc(bool, bndedges.len);
    defer gpa.free(touched);
    @memset(touched, false);
    touched[0] = true;
    if (degrees[edge0[0]] < degrees[edge0[1]]) {
        outer[0] = edge0[0];
        outer[1] = edge0[1];
    } else {
        outer[0] = edge0[1];
        outer[1] = edge0[0];
    }
    for (2..outer.len) |idx| {
        const node = outer[idx - 1];
        var found = false;
        for (bndedges, 0..) |edge, ie| {
            if (touched[ie]) continue;
            found = edge[0] == node or edge[1] == node;
            if (found) {
                touched[ie] = true;
                outer[idx] = if (edge[0] == node) edge[1] else edge[0];
                break;
            }
        }
        if (!found) {
            return error.LoopDidNotConverge;
        }
    }
}

pub fn coords_to_position(ij: [2]usize) [2]usize {
    // Custom function based on input...
    return [_]usize{ ij[1] + 20, 66 - ij[0] };
}

fn compute_shortest_distance(shortest: [][]u32, adj: []const []const u2) void {
    const n_node = shortest.len;
    const inf: u32 = @intCast(n_node);
    for (0..n_node) |i| {
        for (i..n_node) |j| {
            const d = if (i == j) 0 else if (adj[i][j] == 1) 1 else inf;
            shortest[i][j] = d;
            shortest[j][i] = d;
        }
    }

    for (0..n_node) |k| {
        const row_k = shortest[k];
        for (0..n_node) |i| {
            const ik = shortest[i][k];
            if (ik == inf) continue;
            const row_i = shortest[i];
            for (i + 1..n_node) |j| {
                const kj = row_k[j];
                if (kj == inf) continue;
                const d = ik + kj;
                if (d < row_i[j]) {
                    row_i[j] = d;
                    shortest[j][i] = d;
                }
            }
        }
    }
}
