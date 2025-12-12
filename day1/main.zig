const std = @import("std");

pub fn main() !void {
    // Open the file for reading
    var cwd = std.fs.cwd();
    var file = try cwd.openFile("input.txt", .{});
    defer file.close();

    // Set up the reading buffer
    var readBuf: [8]u8 = undefined;
    var fileReader = file.reader(&readBuf);
    var reader = &fileReader.interface;

    // Set up stdout buffer
    var stdoutBuf: [128]u8 = undefined;
    var stdoutWriter = std.fs.File.stdout().writer(&stdoutBuf);
    var stdout = &stdoutWriter.interface;

    var dialPosition: i32 = 50;
    var password: u32 = 0;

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
        try stdout.print("Rotate by {c}{d} -> {d}\n", .{ trimmed[0], parsed, dialPosition });
        try stdout.flush();
    }
    try stdout.print("Password = {d}\n", .{password});
    try stdout.flush();
}
