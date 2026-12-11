const std = @import("std");

const Direction = enum { up, right, down, left };

pub fn direction_mask(d: Direction) u4 {
    return switch (d) {
        .up => 0b1000,
        .right => 0b0100,
        .down => 0b0010,
        .left => 0b0001,
    };
}

const Tile = struct { char: u8, sides: u4, time_ms: u8, mask: u6 };

const tile_defs = [_]Tile{
    .{ .char = '#', .sides = 0b0000, .time_ms = 0, .mask = 0b000000 },
    .{ .char = '|', .sides = 0b1010, .time_ms = 2, .mask = 0b000001 },
    .{ .char = '-', .sides = 0b0101, .time_ms = 3, .mask = 0b000010 },
    .{ .char = 'F', .sides = 0b0110, .time_ms = 5, .mask = 0b000100 },
    .{ .char = '7', .sides = 0b0011, .time_ms = 7, .mask = 0b001000 },
    .{ .char = 'L', .sides = 0b1100, .time_ms = 11, .mask = 0b010000 },
    .{ .char = 'J', .sides = 0b1001, .time_ms = 13, .mask = 0b100000 },
};

const tile_mask: [256]?u4 = blk: {
    var table: [256]?u4 = undefined;
    @memset(table[0..table.len], null);
    for (tile_defs) |t| {
        table[t.char] = t.sides;
    }
    break :blk table;
};

const tile_base_time: [256]?u8 = blk: {
    var table: [256]?u8 = undefined;
    @memset(table[0..table.len], null);
    for (tile_defs) |t| {
        table[t.char] = t.time_ms;
    }
    break :blk table;
};

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    if (args.len < 2) {
        return error.MissingInputFile;
    }

    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer arena.deinit();
    const gpa = arena.allocator();

    var grid_vec: std.ArrayList([]u8) = .empty;

    var file = try std.Io.Dir.cwd().openFile(init.io, args[1], .{ .mode = .read_only });
    defer file.close(init.io);

    var buf: [1024]u8 = undefined;
    var reader = file.reader(init.io, &buf);

    while (try reader.interface.takeDelimiter('\n')) |line| {
        try grid_vec.append(gpa, try gpa.dupe(u8, line));
    }

    var writer = std.Io.File.stdout().writer(init.io, &buf);

    const grid: [][]u8 = try grid_vec.toOwnedSlice(gpa);
    solve_part1(grid);
    // display_grid(grid);
    try writer.interface.print("Part 1: {}\n", .{compute_printing_time(grid)});

    var n_target: usize = 0;
    var cell_vec: std.ArrayList([2]usize) = .empty;
    for (0..grid.len) |y| {
        for (grid[y], 0..) |c, x| {
            if (c != '#') n_target += 1;
            if (c == '.') {
                try cell_vec.append(gpa, .{ x, y });
            }
        }
    }
    const n_damaged = count_damaged(grid);

    if (!solve_part2(grid, cell_vec.items, n_target, n_damaged)) {
        return error.PartTwoFailed;
    }
    // display_grid(grid);
    try writer.interface.print("Part 2: {}\n", .{compute_printing_time(grid)});

    try writer.flush();
}

pub fn get_all_possible_tiles(grid: []const []const u8, x: usize, y: usize, tags: *u6) usize {
    var required: u4 = 0b0000;
    var has_info: u4 = 0b0000;
    tags.* = 0b000000;
    for (std.enums.values(Direction)) |dir| {
        var yn: usize = y;
        var xn: usize = x;
        const dir_val = direction_mask(dir);
        switch (dir) {
            .up => {
                if (y == 0) {
                    has_info |= dir_val;
                    continue;
                }
                yn -= 1;
            },
            .right => {
                if (x == grid[0].len - 1) {
                    has_info |= dir_val;
                    continue;
                }
                xn += 1;
            },
            .down => {
                if (y == grid.len - 1) {
                    has_info |= dir_val;
                    continue;
                }
                yn += 1;
            },
            .left => {
                if (x == 0) {
                    has_info |= dir_val;
                    continue;
                }
                xn -= 1;
            },
        }
        const t = grid[yn][xn];
        const mask = tile_mask[t] orelse continue;
        has_info |= dir_val;
        const opp = std.math.rotl(u4, dir_val, 2);
        // Not zero, it has to be open
        if (mask & opp == opp) {
            required |= dir_val;
        }
    }
    // no information -> return null;
    if (has_info == 0b0000) {
        tags.* = 0b111111;
        return 6;
    }
    var n_possible: usize = 0;
    for (tile_defs[1..]) |t| {
        if ((t.sides & has_info) == (required & has_info)) {
            n_possible += 1;
            tags.* |= t.mask;
        }
    }
    return n_possible;
}

pub fn count_damaged(grid: []const []const u8) usize {
    var total: usize = 0;
    for (grid) |row| {
        for (row) |c| {
            if (c == '.') total += 1;
        }
    }
    return total;
}

pub fn compute_printing_time(grid: []const []const u8) usize {
    var total: usize = 0;
    for (0..grid.len) |y| {
        for (grid[y], 0..) |t, x| {
            const tms = tile_base_time[t] orelse continue;
            total += @as(usize, @intCast(tms)) * (1 + y + 1000 * x);
        }
    }
    return total;
}

pub fn put_only_possible_tile(grid: [][]u8, x: usize, y: usize) bool {
    var tags: u6 = 0b000000;
    const n_possible = get_all_possible_tiles(grid, x, y, &tags);
    if (n_possible != 1) return false;
    for (tile_defs[1..]) |t| {
        if (t.mask == tags) {
            grid[y][x] = t.char;
            return true;
        }
    }
    return false;
}

pub fn display_grid(grid: [][]u8) void {
    for (grid) |row| {
        std.debug.print("{s}\n", .{row});
    }
    std.debug.print("\n", .{});
}

pub fn solve_part1(grid: [][]u8) void {
    const ny = grid.len;
    const nx = grid[0].len;

    var found: bool = true;
    while (found) {
        found = false;
        for (0..ny) |y| {
            for (0..nx) |x| {
                if (grid[y][x] != '.') continue;
                if (put_only_possible_tile(grid, x, y)) {
                    found = true;
                }
            }
        }
    }
}

pub fn loop_len(grid: []const []const u8, x0: usize, y0: usize) ?usize {
    var x: usize = x0;
    var y: usize = y0;
    var len: usize = 0;
    var from: u4 = 0;

    while (true) {
        const m = tile_mask[grid[y][x]] orelse return null;
        var next_dir: Direction = undefined;
        var dir_mask: u4 = undefined;
        for (std.enums.values(Direction)) |dir| {
            dir_mask = direction_mask(dir);
            if (dir_mask == from) continue;
            if (dir_mask & m == 0) continue;
            next_dir = dir;
            break;
        }
        switch (next_dir) {
            .up => y -= 1,
            .right => x += 1,
            .down => y += 1,
            .left => x -= 1,
        }
        if (grid[y][x] == '.') return null;
        from = std.math.rotl(u4, dir_mask, 2);
        len += 1;
        if (x == x0 and y == y0) return len;
    }
}

pub fn solve_part2(
    grid: [][]u8,
    cells: []const [2]usize,
    n_target: usize,
    n_damaged: usize,
) bool {
    if (n_damaged == 0) return true;

    var min_possible: usize = 7;
    var x_sel: usize = 0;
    var y_sel: usize = 0;
    var options: u6 = 0b000000;

    for (cells) |cell| {
        const x = cell[0];
        const y = cell[1];
        if (grid[y][x] != '.') continue;
        var tags: u6 = 0b000000;
        const n_possible = get_all_possible_tiles(grid, x, y, &tags);
        if (n_possible == 0) return false;
        if (n_possible < min_possible) {
            min_possible = n_possible;
            options = tags;
            x_sel = x;
            y_sel = y;
            if (min_possible == 1) break;
        }
    }

    for (tile_defs) |t| {
        if (t.mask & options == 0) continue;
        grid[y_sel][x_sel] = t.char;
        var bad: bool = false;
        if (loop_len(grid, x_sel, y_sel)) |l| {
            bad = l != n_target;
        }
        if (!bad and solve_part2(grid, cells, n_target, n_damaged - 1)) return true;
        grid[y_sel][x_sel] = '.';
    }

    return false;
}
