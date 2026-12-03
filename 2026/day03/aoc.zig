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

    var buf: [4096]u8 = undefined;
    var reader = file.reader(init.io, &buf);
    var grid_vec: std.ArrayList([]const u8) = .empty;

    while (try reader.interface.takeDelimiter('\n')) |line| {
        try grid_vec.append(gpa, try gpa.dupe(u8, line));
    }

    var writer = std.Io.File.stdout().writer(init.io, &buf);

    const grid = try grid_vec.toOwnedSlice(gpa);
    const part1 = count_squares(grid);
    try writer.interface.print("Part 1: {}\n", .{part1});

    const part2 = count_squares2(grid);
    try writer.interface.print("Part 2: {}\n", .{part2});

    try writer.flush();
}

pub fn count_squares(grid: [][]const u8) u32 {
    const n_row = grid.len;
    const n_col = grid[0].len;
    var n_squares: u32 = 0;
    for (0..n_row - 1) |i| {
        for (0..n_col - 1) |j| {
            if (grid[i][j] != '#') continue;
            const r = @min(n_col - j, n_row - i);
            for (1..r) |k| {
                if (grid[i][j + k] == '#' and grid[i + k][j] == '#' and grid[i + k][j + k] == '#') {
                    n_squares += 1;
                }
            }
        }
    }
    return n_squares;
}

pub fn count_squares2(grid: [][]const u8) u32 {
    const n_row = grid.len;
    const n_col = grid[0].len;
    var n_squares: u32 = 0;
    for (0..n_row - 1) |i| {
        const ii: isize = @intCast(i);
        for (0..n_col - 1) |j| {
            const jj: isize = @intCast(j);
            const topleft = grid[i][j];
            if (topleft != '#') continue;
            for (1..n_col - j) |k| {
                const k1: isize = @intCast(k);
                for (0..n_row - i) |l| {
                    const k2: isize = @intCast(l);
                    // top right
                    const topright = grid[@intCast(ii + k2)][@intCast(jj + k1)];
                    // bottom left
                    if (jj - k2 < 0 or jj - k2 >= n_col or ii + k1 >= n_row) {
                        continue;
                    }
                    const botleft = grid[i + k][@intCast(jj - k2)];
                    // bottom right
                    if (ii + k1 + k2 < 0 or ii + k1 + k2 >= n_row or jj + k1 - k2 < 0 or jj + k1 - k2 >= n_col) {
                        continue;
                    }
                    const botright = grid[@intCast(ii + k1 + k2)][@intCast(jj + k1 - k2)];
                    if (topright == '#' and botright == '#' and botleft == '#') {
                        n_squares += 1;
                    }
                }
            }
        }
    }
    return n_squares;
}
