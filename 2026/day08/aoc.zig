const std = @import("std");

pub fn main(init: std.process.Init) !void {
    const file = @embedFile("input.txt");
    var lines: [3][]const u8 = undefined;
    var iter = std.mem.splitScalar(u8, file, '\n');
    var line_idx: usize = 0;
    while (iter.next()) |line| : (line_idx += 1) {
        if (line_idx >= 3) break;
        lines[line_idx] = line;
    }

    const pw_seed = std.mem.cut(u8, lines[0], ": ").?[1];
    const pw_start = try std.fmt.parseUnsigned(usize, std.mem.cut(u8, lines[1], ": ").?[1], 10);
    const pw_length = try std.fmt.parseUnsigned(usize, std.mem.cut(u8, lines[2], ": ").?[1], 10);

    var left: usize = 0;
    var right: usize = pw_seed.len;
    var n: usize = 1;

    var buffer: [4096]u8 = undefined;
    @memcpy(buffer[0..pw_seed.len], pw_seed);
    while (right < pw_start + pw_length) {
        var i: usize = n;
        while (i > 0) : (i -= 1) {
            const letter = buffer[left + i - 1];
            buffer[right] = letter;
            right += 1;
        }
        left += 1;
        n += 1;
    }

    var buf: [256]u8 = undefined;
    var writer = std.Io.File.stdout().writer(init.io, &buf);

    try writer.interface.print("Part 1: {s}\n", .{buffer[pw_start - 1 .. pw_start + pw_length - 1]});

    const new_pw_start = pw_start - 1 + 100000000000000;
    var interval: [2]usize = [_]usize{ new_pw_start, new_pw_start + pw_length - 1 };
    var mirror = false;
    while (true) {
        const rho: f64 = @floatFromInt(1 + 8 * (interval[0] - pw_seed.len));
        const step_idx: usize = @intFromFloat(0.5 * (std.math.sqrt(rho) - 1.0));
        const step_start = pw_seed.len + step_idx * (step_idx + 1) / 2;
        const rel_start = interval[0] - step_start;
        const rel_end = interval[1] - step_start;
        if (rel_end >= step_idx) break;
        interval[0] = step_idx + step_idx - rel_end;
        interval[1] = step_idx + step_idx - rel_start;
        // std.debug.print("{any}\n", .{interval});
        mirror = !mirror;
    }

    const part2 = buffer[interval[0] .. interval[1] + 1];
    if (mirror) {
        std.mem.reverse(u8, part2);
    }

    try writer.interface.print("Part 2: {s}\n", .{part2});
    try writer.flush();
}
