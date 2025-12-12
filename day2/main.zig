const std = @import("std");
const Instant = std.time.Instant;

var readBuffer: [256]u8 = undefined;

fn getPeriod(id: usize) u8 {
    const digitCount = countDigits(id);
    const shift = std.math.powi(usize, 10, digitCount-1) catch unreachable;
    var rotated: usize = id;
    for (0..(digitCount/2)) |i| {
        rotated = (rotated/shift) + @mod(rotated, shift)*10;
        if (rotated == id) {
            return @intCast(i+1);
        }
    }
    return 0;
}


inline fn countDigits(value: anytype) u8 {
    var digits: u8 = 0;
    var curValue = value;
    while(curValue != 0) {
        digits += 1;
        curValue /= 10;
    }
    return digits;
}


fn repeat(value: usize, n: u8) usize {
    const digits = countDigits(value);
    const factor = std.math.powi(usize, 10, digits) catch unreachable;
    var sum: usize = 0;
    for(0..n) |_| {
        sum = (sum * factor) + value;
    }
    return sum;
}



fn sumInvalid(start: usize, end: usize) usize {
    const startCount = countDigits(start);
    const endCount = countDigits(end);
    var count: usize = 0;

    for(startCount..(endCount+1)) |numLength| {
        inner: for(2..(numLength+1)) |nParts| {
            if(@mod(numLength, nParts) != 0) {
                continue :inner;
            }

            const partLength = numLength / nParts;
            const rangeStart = std.math.powi(usize, 10, partLength - 1) catch unreachable;
            const rangeEnd = (std.math.powi(usize, 10, partLength) catch unreachable) - 1 ;

            search: for(rangeStart..(rangeEnd+1)) |chunk| {
                const period = getPeriod(chunk);
                if(period != 0) {
                    continue :search;
                }
                const candidate = repeat(chunk, @truncate(nParts));
                if(candidate >= start and candidate <= end) {
                    count += candidate;
                }
            }
        }
    }

    return count;
}

pub fn main() !void {
    // Open the file for reading
    var cwd = std.fs.cwd();
    var file = try cwd.openFile("input.txt", .{});
    defer file.close();

    const startTime = try Instant.now();

    // Count the number of values to parse
    var rangeCount: usize = 0;
    while(try file.getPos() != try file.getEndPos()) {
        const n = try file.read(&readBuffer);
        rangeCount += std.mem.count(u8, readBuffer[0..n], "-");
    }

    // Begin the actual computation
    try file.seekTo(0);
    var fileReader = file.reader(&readBuffer);
    var reader = &fileReader.interface;
    var sum: usize = 0;
    for (0..rangeCount) |_| {

        var buf: []const u8 = try reader.takeDelimiter('-') orelse unreachable;
        buf = std.mem.trimEnd(u8, buf, "\r\n");
        const start = try std.fmt.parseUnsigned(usize, buf, 10);

        buf = try reader.takeDelimiter(',') orelse unreachable;
        buf = std.mem.trimEnd(u8, buf, "\r\n");
        const end = try std.fmt.parseUnsigned(usize, buf, 10);

        sum += sumInvalid(start, end);
    }
    const endTime = try Instant.now();
    const millisTotal = endTime.since(startTime) / 1000 / 1000;


    // Set up stdout buffer
    var stdoutBuf: [128]u8 = undefined;
    var stdoutWriter = std.fs.File.stdout().writer(&stdoutBuf);
    var stdout = &stdoutWriter.interface;
    try stdout.print("Result ({d}ms): {d}\n", .{millisTotal,  sum});
    try stdout.flush();
}
