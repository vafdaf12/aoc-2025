const std = @import("std");

const Instant = std.time.Instant;
const File = std.fs.File;

const OpType = enum(u2) { mul, add };

const ArgError = error{MissingPath};



fn parseHorizontal(contents: []const u8, offset: usize, width: usize) usize {
    var value: usize = 0;
    for (0..width) |i| {
        const j = offset + i;
        if(contents[j] == ' ') {
            if(value != 0) {
                return value;
            }
            else continue;
        }
        value = value*10 + (contents[j] - '0');
    }
    return value;
}

fn parseVertical(contents: []const u8, offset: usize, line_length: usize, count: usize ) usize {
    var value: usize = 0;
    for (0..count) |i| {
        const j = offset + line_length*i;
        if(contents[j] == ' ') {
            if(value != 0) {
                return value;
            }
            else continue;
        }
        value = value*10 + (contents[j] - '0');
    }
    return value;
}

pub fn part1(file: *std.fs.File) !usize {
    // Set up allocator state
    var alloc_state = std.heap.DebugAllocator(.{
        .safety = true,
        //.verbose_log = true
    }).init;
    defer std.debug.assert(alloc_state.deinit() == .ok);

    var arena_state = std.heap.ArenaAllocator.init(alloc_state.allocator());
    defer arena_state.deinit();
    const alloc = arena_state.allocator();

    // Read file and standardize newlines
    var contents = try readFile(file, alloc);
    contents = @constCast(removeScalar(u8, contents, '\r'));
    contents = @constCast(std.mem.trim(u8, contents, "\n"));

    _, const problems = parseProblems(contents);

    const rows = std.mem.count(u8, contents, "\n");
    const line_length = std.mem.indexOfScalar(u8, contents, '\n').? + 1;

    var sum: usize = 0;

    //var problem_buffer = try alloc.alloc(usize, rows);
    var offset: usize = 0;
    for (problems) |p| {
        var result: usize = switch (p.op) {
            .add => 0,
            .mul => 1,
        };

        // Extract the numbers in question
        for (0..rows) |i| {
            const start = offset + line_length * i;
            const value = parseHorizontal(contents, start, p.width);
            switch (p.op) {
                .add => result += value,
                .mul => result *= value,
            }
        }

        sum += result;
        offset += p.width + 1;
    }

    return sum;
}

pub fn part2(file: *std.fs.File) !usize {
    // Set up allocator state
    var alloc_state = std.heap.DebugAllocator(.{
        .safety = true,
        //.verbose_log = true
    }).init;
    defer std.debug.assert(alloc_state.deinit() == .ok);

    var arena_state = std.heap.ArenaAllocator.init(alloc_state.allocator());
    defer arena_state.deinit();
    const alloc = arena_state.allocator();

    // Read file and standardize newlines
    var contents = try readFile(file, alloc);
    contents = @constCast(removeScalar(u8, contents, '\r'));
    contents = @constCast(std.mem.trim(u8, contents, "\n"));

    _, const problems = parseProblems(contents);
    const line_length = std.mem.indexOfScalar(u8, contents, '\n').? + 1;
    const rows = std.mem.count(u8, contents, "\n");

    var sum: usize = 0;
    var offset: usize = 0;
    for(problems) |p| {
        var result: usize = switch (p.op) {
            .add => 0,
            .mul => 1,
        };

        for (0..p.width) |i| {
            const value = parseVertical(contents, offset+i, line_length, rows);
            switch (p.op) {
                .add => result += value,
                .mul => result *= value,
            }
        }

        sum += result;
        offset += p.width + 1;
    }
    return sum;
}

fn removeScalar(comptime T: type, contents: []T, match: T) []const T {
    var i: usize = 0;
    var j: usize = 0;
    while (j < contents.len) {
        contents[i] = contents[j];
        if (contents[j] == match) {
            j += 1;
        } else {
            i += 1;
            j += 1;
        }
    }
    return contents[0..i];
}

fn readFile(file: *File, allocator: std.mem.Allocator) ![]u8 {
    const stat = try file.stat();
    const buf = try allocator.alloc(u8, stat.size);
    std.debug.assert(try file.read(buf) == stat.size);

    return buf;
}

const Operation = enum(u1) { add, mul };
const Problem = packed struct { op: Operation, width: u7 };

// Parses the problems, placing the result in-place of the original string array
fn parseProblems(contents: []u8) struct { usize, []Problem } {
    const op_start = std.mem.indexOfAny(u8, contents, "*+").?;
    const ops = contents[op_start..];

    const output = std.mem.bytesAsSlice(Problem, ops);

    var i: usize = 0;
    for (ops, 0..) |c, j| {
        if ((c == '+' or c == '*')) {
            if (j != 0) i += 1;
            output[i] = @bitCast(@as(u8, 0));
        }

        switch (c) {
            '+' => output[i].op = .add,
            '*' => output[i].op = .mul,
            ' ' => output[i].width += 1,
            else => unreachable,
        }
    }
    output[i].width += 1;
    return .{ op_start, output[0..(i + 1)] };
}
