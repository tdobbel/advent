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
    var conns: std.AutoHashMap(usize, std.ArrayList(usize)) = .init(gpa);

    var buf: [4096]u8 = undefined;
    var reader = file.reader(init.io, &buf);

    while (try reader.interface.takeDelimiter('\n')) |line| {
        var pivot: usize = 0;
        while (line[pivot] != '-') : (pivot += 1) {}
        const idx = try std.fmt.parseUnsigned(usize, line[0..pivot], 10);
        try node_map.put(idx, 0);
        const gop = try conns.getOrPut(idx);
        if (!gop.found_existing) {
            gop.value_ptr.* = .empty;
        }
        var iter = std.mem.splitScalar(u8, line[pivot + 1 ..], ',');
        while (iter.next()) |p| {
            const other_idx = try std.fmt.parseUnsigned(usize, p, 10);
            try node_map.put(other_idx, 0);
            try gop.value_ptr.append(gpa, other_idx);
        }
    }

    const n_node = node_map.count();
    var nodes: []usize = try gpa.alloc(usize, n_node);
    var key_iter = node_map.keyIterator();
    var inode: usize = 0;
    while (key_iter.next()) |key_ptr| : (inode += 1) {
        nodes[inode] = key_ptr.*;
    }
    std.mem.sort(usize, nodes, {}, std.sort.desc(usize));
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

    var iter = conns.iterator();
    while (iter.next()) |entry| {
        const i = node_map.get(entry.key_ptr.*).?;
        const vals = entry.value_ptr;
        for (vals.items) |val| {
            const j = node_map.get(val).?;
            adj[i][j] = 1;
            adj[j][i] = 1;
        }
    }

    compute_shortest_distance(shortest, adj);

    var min_max: u32 = @intCast(n_node);
    var part1: usize = n_node;
    for (nodes, 0..) |node_id, i| {
        const max_i = std.mem.max(u32, shortest[i]);
        if (max_i < min_max) {
            part1 = node_id;
            min_max = max_i;
        }
    }

    std.debug.print("Part 1: {}\n", .{part1});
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
