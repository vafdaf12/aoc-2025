const std = @import("std");
const Instant = std.time.Instant;

const Solution = [12]usize;

fn computeValue(bank: []u8, sol: Solution) usize {
    var value: usize = 0;
    for (sol) |i| {
        const v = bank[i];
        if (v >= 10) std.debug.panic("Invalid digit {d}\n", .{v});
        value = value*10 + v;
    }
    return value;
}

pub fn main() !void {
    // Open the file for reading
    var cwd = std.fs.cwd();
    var file = try cwd.openFile("input.txt", .{});
    defer file.close();

    var fileBuffer: [64]u8 = undefined;
    var fileReader = file.reader(&fileBuffer);

    const startTime = try Instant.now();

    // Determine the size of the banks
    const bankSize = try fileReader.interface.discardDelimiterExclusive('\r');
    std.debug.print("Bank Size: {d}\n", .{bankSize});

    // Allocate memory to store a single bank of batteries
    var allocator = std.heap.page_allocator;
    const bankBuffer = try allocator.alloc(u8, bankSize);
    defer allocator.free(bankBuffer);

    var sum: usize = 0;
    try file.seekTo(0);
    while(try file.getPos() != try file.getEndPos()) {
        // Read a full bank of batteries from disk, skipping the \r\n
        const n = try file.read(bankBuffer);
        if(n != bankSize) {
            std.debug.panic("Expected to read {d} bytes. Found {d} instead", .{bankSize, n});
        }
        try file.seekBy(2);

        var solution: [12]usize = undefined;
        for(0..solution.len) |i|  {

            const partsLeft = solution.len - i - 1;

            const startIndex = if(i == 0) 0 else solution[i-1]+1;
            const endIndex = bankBuffer.len - partsLeft;

            const index = std.mem.indexOfMax(u8, bankBuffer[startIndex..endIndex]);
            solution[i] = startIndex + index;
        }

        // Convert them to their numerical value
        for(0..bankBuffer.len) |i| {
            bankBuffer[i] -= '0';
        }
        const value = computeValue(bankBuffer, solution);
        sum += value;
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
