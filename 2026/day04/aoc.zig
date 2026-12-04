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

    var arr: std.ArrayList(u8) = .empty;

    var buf: [4096]u8 = undefined;
    var reader = file.reader(init.io, &buf);

    var part1: usize = 0;

    while (try reader.interface.takeDelimiter('\n')) |line| {
        var nop: usize = 1;
        while (nop <= line.len and !possible_seq(line, nop)) : (nop += 1) {}
        part1 += nop;
        try arr.appendSlice(gpa, line);
    }

    var writer = std.Io.File.stdout().writer(init.io, &buf);
    try writer.interface.print("Part 1: {}\n", .{part1});

    var part2: usize = 1;
    const barcode = try arr.toOwnedSlice(gpa);
    while (part2 < barcode.len and !possible_seq(barcode, part2)) : (part2 += 1) {}

    try writer.interface.print("Part 2: {}\n", .{part2});

    try writer.flush();
}

pub fn color_match(c1: u8, c2: u8) bool {
    if (c1 == '?' or c2 == '?') return true;
    return c1 == c2;
}

pub fn possible_seq(barcode: []const u8, length: usize) bool {
    var n_slices = barcode.len / length;
    if (n_slices * length < barcode.len) {
        n_slices += 1;
    }
    for (0..length) |i| {
        var prev = barcode[i];
        for (1..n_slices) |k| {
            const idx = k * length + i;
            if (idx >= barcode.len) break;
            if (!color_match(prev, barcode[idx])) return false;
            if (prev == '?' and barcode[idx] != '?') {
                prev = barcode[idx];
            }
        }
    }
    return true;
}
