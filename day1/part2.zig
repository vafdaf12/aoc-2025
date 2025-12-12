const std = @import("std");

const Dial = struct {
    position: u8,

    const SIZE = 100;

    fn init() Dial {
        return .{ .position = 50 };
    }

    fn turnLeft(self: *Dial, amount: u32) void {
        const delta: u8 = @truncate(100 - @mod(amount, SIZE));
        self.position = @mod(self.position + delta, 100);
    }
    fn turnRight(self: *Dial, amount: u32) void {
        const delta: u8 = @truncate(@mod(amount, SIZE));
        self.position = @mod(self.position + delta, 100);
    }

    fn countLeftCrossings(self: Dial, amount: u32) u32 {
        const revolutions = @divFloor(amount, SIZE);
        const netMovement = @mod(amount, SIZE);

        if(self.position == 0 or netMovement < self.position) {
            return revolutions;
        } else {
            return revolutions+1;
        }
    }

    fn countRightCrossings(self: Dial, amount: u32) u32 {
        const revolutions = amount / SIZE;
        const netMovement = @mod(amount, SIZE);
        const distance = 100-self.position;

        if(self.position == 0 or netMovement < distance) {
            return revolutions;
        } else {
            return revolutions+1;
        }
    }
};

pub fn main() !void {
    // Open the file for reading
    var file = try std.fs.cwd().openFile("input.txt", .{});
    defer file.close();

    // Set up the reading buffer
    var readBuf: [8]u8 = undefined;
    var fileReader = file.reader(&readBuf);
    var reader = &fileReader.interface;

    // Set up stdout buffer
    var stdoutBuf: [128]u8 = undefined;
    var stdoutWriter = std.fs.File.stdout().writer(&stdoutBuf);
    var stdout = &stdoutWriter.interface;

    var dial = Dial.init();
    var password: u32 = 0;

    while (try reader.takeDelimiter('\n')) |line| {
        // Windows is horrid.
        const trimmed = std.mem.trimEnd(u8, line, "\r");
        const parsed = try std.fmt.parseUnsigned(u16, trimmed[1..], 10);

        if (trimmed[0] == 'R'){
            password += dial.countRightCrossings(parsed);
            dial.turnRight(parsed);
        }else {
            password += dial.countLeftCrossings(parsed);
            dial.turnLeft(parsed);
        }
    }
    try stdout.print("Password = {d}\n", .{password});
    try stdout.flush();
}


