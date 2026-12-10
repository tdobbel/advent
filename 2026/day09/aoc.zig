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

const Tile = struct { char: u8, sides: u4, time_ms: u8 };

const tile_defs = [_]Tile{
    .{ .char = '#', .sides = 0b0000, .time_ms = 0 },
    .{ .char = '|', .sides = 0b1010, .time_ms = 2 },
    .{ .char = '-', .sides = 0b0101, .time_ms = 3 },
    .{ .char = 'F', .sides = 0b0110, .time_ms = 5 },
    .{ .char = '7', .sides = 0b0011, .time_ms = 7 },
    .{ .char = 'L', .sides = 0b1100, .time_ms = 11 },
    .{ .char = 'J', .sides = 0b1001, .time_ms = 13 },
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

const mask_tile: [16]?u8 = blk: {
    var table: [16]?u8 = undefined;
    @memset(table[0..table.len], null);
    for (tile_defs) |t| {
        table[t.sides] = t.char;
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

    const grid: [][]u8 = try grid_vec.toOwnedSlice(gpa);
    const part1 = try fill_grid(grid);
    std.debug.print("Part 1: {}\n", .{part1});
    // display_grid(grid);
}

pub fn possible_tile(grid: [][]u8, y: usize, x: usize) !?u8 {
    var required: u4 = 0b0000;
    var has_info: u4 = 0b0000;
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
        if (t == '.') continue;
        has_info |= dir_val;
        const opp = std.math.rotl(u4, dir_val, 2);
        const mask = tile_mask[t].?;
        // Not zero, it has to be open
        if (mask & opp == opp) {
            required |= dir_val;
        }
    }
    // no information -> return null;
    if (has_info == 0b0000) return null;
    var n_possible: u8 = 0;
    var char: u8 = undefined;
    var base_time: u8 = undefined;
    for (tile_defs[1..]) |t| {
        if ((t.sides & has_info) == (required & has_info)) {
            char = t.char;
            base_time = t.time_ms;
            n_possible += 1;
        }
    }
    if (n_possible != 1) return null;
    grid[y][x] = char;
    return base_time;
}

pub fn display_grid(grid: [][]u8) void {
    for (grid) |row| {
        std.debug.print("{s}\n", .{row});
    }
}

pub fn fill_grid(grid: [][]u8) !usize {
    const ny = grid.len;
    const nx = grid[0].len;

    var total: usize = 0;
    for (0..ny) |y| {
        for (0..nx) |x| {
            const t = grid[y][x];
            if (t == '.') continue;
            total += @as(usize, @intCast(tile_base_time[t].?)) * (1 + y + x * 1000);
        }
    }

    var found: bool = true;
    while (found) {
        found = false;
        for (0..ny) |y| {
            for (0..nx) |x| {
                if (grid[y][x] != '.') continue;
                if (try possible_tile(grid, y, x)) |t| {
                    found = true;
                    total += @as(usize, @intCast(t)) * (1 + y + x * 1000);
                }
            }
        }
    }

    return total;
}
