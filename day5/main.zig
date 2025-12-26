const std = @import("std");

const Instant = std.time.Instant;
const File = std.fs.File;

const Range = struct {
    start: usize,
    end: usize,

    fn merge(a: Range, b: Range) ?Range {
        // Cannot merge if ranges do not overlap
        if (@min(a.end, b.end) < @max(a.start, b.start)) {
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

    try std.testing.expectEqual(Range{ .start = 0, .end = 2 }, merged);
}

test "Merge overlapping ranges" {
    const a = Range{ .start = 0, .end = 2 };
    const b = Range{ .start = 1, .end = 3 };
    const merged = a.merge(b);

    try std.testing.expectEqual(Range{ .start = 0, .end = 3 }, merged);
}

test "Merge subset ranges" {
    const a = Range{ .start = 0, .end = 3 };
    const b = Range{ .start = 1, .end = 2 };
    const merged = a.merge(b);

    try std.testing.expectEqual(Range{ .start = 0, .end = 3 }, merged);
}

const LineReader = struct {
    iterator: std.mem.SplitIterator(u8, .scalar),
    contents: []u8,

    fn init(file: *File, allocator: std.mem.Allocator) !LineReader {
        const stat = try file.stat();
        const buf = try allocator.alloc(u8, stat.size);
        std.debug.assert(try file.read(buf) == stat.size);

        const it = std.mem.splitScalar(u8, buf, '\n');

        return .{ .contents = buf, .iterator = it };
    }
    fn deinit(self: LineReader, allocator: std.mem.Allocator) void {
        allocator.free(self.contents);
    }

    fn next(self: *LineReader) ?[]const u8 {
        const line = self.iterator.next() orelse return null;
        if (line.len == 0) {
            return line;
        }
        if (line[line.len - 1] == '\r') {
            return line[0..(line.len - 1)];
        }
        return line;
        //const trimmed = std.mem.trim(u8, line, "\r\n");
        //return trimmed;
    }

    fn reset(self: *LineReader) void {
        self.iterator.reset();
    }
};

const Allocator = std.heap.DebugAllocator(.{});

pub fn part2(file: *std.fs.File) !usize {
    var allocator_state = std.heap.DebugAllocator(.{
        .safety = true,
        //.verbose_log = true
    }).init;
    defer std.debug.assert(allocator_state.deinit() == .ok);

    //var arena = Allocator.init(std.heap.page_allocator);
    //defer arena.deinit();
    const allocator = allocator_state.allocator();

    var lines = try LineReader.init(file, allocator);
    defer lines.deinit(allocator);

    // Count parts of the file
    var range_count: usize = 0;
    while (lines.next()) |line| {
        if (line.len == 0) break;
        if (std.mem.indexOfScalar(u8, line, '-')) |_| {
            range_count += 1;
        }
    }

    const ranges = try allocator.alloc(Range, range_count);
    defer allocator.free(ranges);

    // Parse file contents
    lines.reset();
    for (0..range_count) |i| {
        const line = lines.next().?;
        const split = std.mem.indexOfScalar(u8, line, '-') orelse unreachable;
        ranges[i] = .{
            .start = try std.fmt.parseUnsigned(usize, line[0..split], 10),
            .end = try std.fmt.parseUnsigned(usize, line[(split + 1)..], 10),
        };
    }

    // Merge overlapping ranges into one
    //const merged_count = ranges.len;
    const merged_count = mergeOverlapping(ranges);

    var fresh_total: usize = 0;
    for (ranges[0..merged_count]) |r| {
        fresh_total += r.end - r.start + 1;
    }
    return fresh_total;
}

pub fn part1(file: *std.fs.File) !usize {
    //std.heap.DebugAllocator(comptime config: Config)

    var allocator_state = std.heap.DebugAllocator(.{
        .safety = true,
        //.verbose_log = true
    }).init;
    defer std.debug.assert(allocator_state.deinit() == .ok);

    //var arena = Allocator.init(std.heap.page_allocator);
    //defer arena.deinit();
    const allocator = allocator_state.allocator();

    var lines = try LineReader.init(file, allocator);
    defer lines.deinit(allocator);

    // Count parts of the file
    var startTime: Instant = undefined;

    startTime = try Instant.now();
    var range_count: usize = 0;
    while (lines.next()) |line| {
        if (line.len == 0) break;
        if (std.mem.indexOfScalar(u8, line, '-')) |_| {
            range_count += 1;
        }
    }

    const time_count = (try Instant.now()).since(startTime);

    const ranges = try allocator.alloc(Range, range_count);
    defer allocator.free(ranges);

    startTime = try Instant.now();
    // Parse file contents
    lines.reset();
    for (0..range_count) |i| {
        const line = lines.next().?;
        const split = std.mem.indexOfScalar(u8, line, '-') orelse unreachable;
        ranges[i] = .{
            .start = try std.fmt.parseUnsigned(usize, line[0..split], 10),
            .end = try std.fmt.parseUnsigned(usize, line[(split + 1)..], 10),
        };
    }
    const time_parse = (try Instant.now()).since(startTime);

    // Merge overlapping ranges into one
    //const merged_count = ranges.len;
    startTime = try Instant.now();
    const merged_count = mergeOverlapping(ranges);
    const time_merge = (try Instant.now()).since(startTime);

    _ = lines.next();

    startTime = try Instant.now();
    var fresh_food: usize = 0;
    while (lines.next()) |line| {
        //const id = fastParse(usize, line);
        const id = std.fmt.parseUnsigned(usize, line, 10) catch break;

        if (isFreshBinary(ranges[0..merged_count], id)) {
            fresh_food += 1;
        }
    }
    const time_check = (try Instant.now()).since(startTime);

    _ = time_count;
    _ = time_parse;
    _ = time_merge;
    _ = time_check;



    //std.debug.print("Count time: {d}us\n", .{time_count / 1000});
    //std.debug.print("Parse time: {d}us\n", .{time_parse / 1000});
    //std.debug.print("Merge time: {d}us\n", .{time_merge / 1000});
    //std.debug.print("Check time: {d}us\n", .{time_check / 1000});

    return fresh_food;
}


fn lessThan(_: void, a: Range, b: Range) bool {
    return a.start < b.start;
}

fn isFreshLinear(ranges: []Range, id: usize) bool {
    for (ranges) |r| {
        if (id >= r.start and id <= r.end) {
            return true;
        }
    }
    return false;
}

fn isFreshBinary(ranges: []Range, id: usize) bool {
    var slice = ranges;
    while (true) {
        if (slice.len == 0) return false;

        const i = slice.len / 2;
        const middle = slice[i];
        if (id >= middle.start and id <= middle.end) {
            return true;
        } else if (id < middle.start) {
            slice = slice[0..i];
        } else {
            slice = slice[(i + 1)..];
        }
    }
}

fn mergeOverlapping(ranges: []Range) usize {

    // Make sure overlapping regions are adjacent
    std.mem.sort(Range, ranges, {}, comptime lessThan);

    var cur_merge: usize = 0;
    var i: usize = 1;
    var merged_count: usize = 0;
    while ((i + merged_count) < ranges.len) {
        ranges[i] = ranges[i + merged_count];
        if (ranges[cur_merge].merge(ranges[i])) |merged| {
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
    while (true) {
        const line_length = try reader.discardDelimiterExclusive('\n');
        if (line_length == 0) {
            break;
        }
        max_length = @max(max_length, line_length);
        _ = reader.discard(@enumFromInt(1)) catch |err| switch (err) {
            // TODO: For some reason this EndOfStream is never detected. Strange...
            error.EndOfStream => break,
            else => return err,
        };
    }
    return max_length;
}
