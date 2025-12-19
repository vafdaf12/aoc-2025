const std = @import("std");

const Instant = std.time.Instant;
const File = std.fs.File;

const Range = struct {
    start: usize,
    end: usize,

    fn merge(a: Range, b: Range) ?Range {
        // Cannot merge if ranges do not overlap
        if(@min(a.end, b.end) < @max(a.start, b.start)) {
            return null;
        }

        return Range{
            .start = @min(a.start, b.start),
            .end = @max(a.end, b.end),
        };

    }
};

test "Can not merge non-overlapping ranges" {
    const a = Range{ .start = 0, .end = 0 };
    const b = Range{ .start = 1, .end = 1 };
    try std.testing.expectEqual(null, a.merge(b));
}

test "Merge concatenated ranges" {
    const a = Range{ .start = 0, .end = 1 };
    const b = Range{ .start = 1, .end = 2 };

    const merged = a.merge(b);

    try std.testing.expectEqual(Range{.start=0, .end = 2 }, merged);
}

test "Merge overlapping ranges" {
    const a = Range{ .start = 0, .end = 2 };
    const b = Range{ .start = 1, .end = 3 };
    const merged = a.merge(b);

    try std.testing.expectEqual(Range{.start=0, .end = 3 }, merged);
}

test "Merge subset ranges" {
    const a = Range{ .start = 0, .end = 3 };
    const b = Range{ .start = 1, .end = 2 };
    const merged = a.merge(b);

    try std.testing.expectEqual(Range{.start=0, .end = 3 }, merged);
}

const LineReader =  struct {
    reader: std.fs.File.Reader,
    buffer: []u8,

    fn init(file: *File, allocator: std.mem.Allocator) !LineReader {
        const size = try getMaxBufferSize(file);
        const buf = try allocator.alloc(u8, size+1);
        return .{
            .reader = file.reader(buf),
            .buffer = buf
        };
    }
    fn deinit(self: LineReader, allocator: std.mem.Allocator) void {
        allocator.free(self.buffer);
    }

    fn next(self: *LineReader) !?[]const u8 {
        const line = try self.reader.interface.takeDelimiter('\n') orelse return null;
        const trimmed = std.mem.trim(u8, line, "\r\n");
        return trimmed;
    }

    fn getMaxBufferSize(file: *File) !usize {
        var buffer: [64]u8 = undefined;

        try file.seekTo(0);
        var reader_state = file.reader(&buffer);
        var reader = &reader_state.interface;

        var max_length: usize = 0;
        while(true) {
            const line_length = try reader.discardDelimiterExclusive('\n');
            if(line_length == 0) {
                break;
            }
            max_length = @max(max_length, line_length);
            _ = reader.discard(@enumFromInt(1)) catch |err| switch (err) {
                // TODO: For some reason this EndOfStream is never detected. Strange...
                error.EndOfStream => break,
                else  => return err
            };
        }
        return max_length;
    }
};


const Allocator = std.heap.DebugAllocator(.{});

pub fn main() !void {
    //std.heap.DebugAllocator(comptime config: Config)

    var allocator_state = std.heap.DebugAllocator(.{
        .safety = true,
        //.verbose_log = true
    }).init;
    defer {
        const state = allocator_state.deinit();
        if(state == .leak) @panic("Leak detected");
    }

    //var arena = Allocator.init(std.heap.page_allocator);
    //defer arena.deinit();
    const allocator = allocator_state.allocator();

    // Set up stdout buffer
    var stdout_buf: [256]u8 = undefined;
    var stdout_writer = std.fs.File.stdout().writer(&stdout_buf);
    var stdout = &stdout_writer.interface;

    // I do not like that Zig REQUIRES allocations to read CLI arguments.
    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);
    if(args.len == 1) {
        try stdout.writeAll("You numbskull! Supply a file name!");
        try stdout.flush();
        std.process.exit(1);
    }
    std.debug.print("Arguments:\n", .{});
    for(args) |arg| {
        std.debug.print("| '{s}'\n", .{arg});
    }

    const startTime = try Instant.now();


    // Open the file for reading
    var file = try std.fs.cwd().openFile(args[1], .{});
    defer file.close();


    var lines = try LineReader.init(&file, allocator);
    defer lines.deinit(allocator);


    // Count parts of the file
    var range_count: usize = 0;
    var food_count: usize = 0;
    while(try lines.next()) |line| {
        if(line.len == 0) continue;
        if(std.mem.indexOfScalar(u8, line, '-')) |_| {
            range_count += 1;
        } else {
            food_count += 1;
        }
    }

    const ranges = try allocator.alloc(Range, range_count);
    defer allocator.free(ranges);

    const food = try allocator.alloc(usize, food_count);
    defer allocator.free(food);


    // Parse file contents
    try lines.reader.seekTo(0);
    for(0..range_count) |i| {
        const line = try lines.next() orelse unreachable;
        const split = std.mem.indexOfScalar(u8, line, '-') orelse unreachable;
        ranges[i] = .{
            .start = try std.fmt.parseInt(usize, line[0..split], 10),
            .end = try std.fmt.parseInt(usize, line[(split+1)..], 10)
        };
    }

    _ = try lines.next();
    for(0..food_count) |i| {
        const line = try lines.next() orelse unreachable;
        food[i] =   try std.fmt.parseInt(usize, line, 10);
    }


    // Merge overlapping ranges into one
    //const merged_count = ranges.len;
    const merged_count = mergeOverlapping(ranges);

    // Check which IDs are fresh
    var fresh_food: usize = 0;
    for(food) |id| {
        if(isFreshBinary(ranges[0..merged_count], id)) {
            fresh_food += 1;
        }
    }

    var fresh_total: usize = 0;
    for(ranges[0..merged_count]) |r| {
        fresh_total += r.end - r.start + 1;
    }

    const endTime = try Instant.now();
    const millisTotal = endTime.since(startTime) / 1000;

    std.debug.print("Total Ranges: {d}\n", .{ranges.len});
    std.debug.print("Merged Ranges: {d}\n", .{merged_count});
    std.debug.print("Fresh Food: {d}\n", .{fresh_food});
    std.debug.print("Fresh Total: {d}\n", .{fresh_total});
    std.debug.print("Time Taken: {d}us \n", .{millisTotal});
}


fn lessThan(_: void, a: Range, b: Range) bool {
    return a.start < b.start;
}

fn isFreshBinary(ranges: []Range, id: usize) bool {
    var slice = ranges;
    while(true) {
        if(slice.len == 0) return false;

        const i = slice.len/2;
        const middle = slice[i];
        if(id >= middle.start and id <= middle.end ) {
            return true;
        }
        else if(id<middle.start) {
            slice = slice[0..i];
        }
        else {
            slice = slice[(i+1)..];
        }
    }
}


fn mergeOverlapping(ranges: []Range) usize {

    // Make sure overlapping regions are adjacent
    std.mem.sort(Range, ranges, {}, comptime lessThan);

    var cur_merge: usize = 0;
    var i: usize = 1;
    var merged_count: usize = 0;
    while((i+merged_count) < ranges.len) {
        ranges[i] = ranges[i+merged_count];
        if(ranges[cur_merge].merge(ranges[i])) |merged| {
            merged_count += 1;
            ranges[cur_merge] = merged;
        } else {
            cur_merge = i;
            i += 1;
        }
    }
    return ranges.len - merged_count;
}


fn calculateMaxLineLength(file: *std.fs.File) !usize {
    var buffer: [64]u8 = undefined;

    try file.seekTo(0);
    var reader_state = file.reader(&buffer);
    var reader = &reader_state.interface;

    var max_length: usize = 0;
    while(true) {
        const line_length = try reader.discardDelimiterExclusive('\n');
        if(line_length == 0) {
            break;
        }
        max_length = @max(max_length, line_length);
        _ = reader.discard(@enumFromInt(1)) catch |err| switch (err) {
            // TODO: For some reason this EndOfStream is never detected. Strange...
            error.EndOfStream => break,
            else  => return err
        };
    }
    return max_length;
}
