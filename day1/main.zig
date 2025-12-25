const std = @import("std");

pub const part2 = @import("./part2.zig").part2;

pub fn part1(file: *std.fs.File) !usize {
    // Set up the reading buffer
    var readBuf: [8]u8 = undefined;
    var fileReader = file.reader(&readBuf);
    var reader = &fileReader.interface;

    var dialPosition: i32 = 50;
    var password: usize = 0;

    while (try reader.takeDelimiter('\n')) |line| {
        // Windows is horrid.
        const trimmed = std.mem.trimEnd(u8, line, "\r");

        const parsed = try std.fmt.parseUnsigned(i32, trimmed[1..], 10);
        if (trimmed[0] == 'R') {
            dialPosition = @mod(dialPosition + parsed, 100);
        } else {
            dialPosition = @mod(dialPosition - parsed, 100);
        }
        if (dialPosition == 0) {
            password += 1;
        }
    }
    return password;
}
