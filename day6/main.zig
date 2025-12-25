const std = @import("std");

const Instant = std.time.Instant;
const File = std.fs.File;

const OpType = enum(u2) { mul, add };

const ArgError = error{
    MissingPath
};




pub fn main() !void {
    // Set up allocator state
    var alloc_state = std.heap.DebugAllocator(.{
        .safety = true,
        //.verbose_log = true
    }).init;
    defer std.debug.assert(alloc_state.deinit() == .ok);

    var arena_state = std.heap.ArenaAllocator.init(alloc_state.allocator());
    defer arena_state.deinit();
    const alloc = arena_state.allocator();

    const name = readFilename(alloc) catch |err| switch(err) {
        error.MissingPath => {
            std.debug.print("You forgot the file name, silly billy :)\n", .{});
            std.process.exit(1);
        },
        else  => |e| @panic(@errorName(e))
    };

    // Open the file for reading
    var file = try std.fs.cwd().openFile(name, .{});
    defer file.close();


    const startTime = try Instant.now();

    // Read file and standardize newlines
    var contents = try readFile(&file, alloc);
    contents = @constCast(removeScalar(u8, contents, '\r'));
    contents = @constCast(std.mem.trim(u8, contents, "\n"));

    const op_start, const problems = parseProblems(contents);


    const rows = std.mem.count(u8, contents, "\n");
    const line_length = std.mem.indexOfScalar(u8, contents, '\n').? + 1;

    var sum: usize = 0;

    //var problem_buffer = try alloc.alloc(usize, rows);
    var offset: usize = 0;
    for(problems) |p| {

        var result: usize = switch(p.op) {
            .add => 0,
            .mul => 1,
        };

        // Extract the numbers in question
        for(0..rows) |i| {
            const start = offset + line_length*i;
            var buf: []const u8 = contents[start..(start + p.width)];
            buf = std.mem.trim(u8, buf, " ");

            const value = try std.fmt.parseUnsigned(usize, buf, 10);
            switch(p.op) {
                .add => result += value,
                .mul => result *= value,
            }
        }

        sum += result;
        offset += p.width + 1;
    }



    const endTime = try Instant.now();
    const elapsed = endTime.since(startTime) / 1000;




    //const reader = std.io.Reader.fixed(contents);

    std.debug.print("Input file: {s}!\n", .{name});
    std.debug.print("Contents: '''{s}'''\n", .{contents[0..(op_start-1)]});
    std.debug.print("Problems:\n", .{});
    for(problems) |p| {
        std.debug.print("| {any}\n", .{p});
    }
    std.debug.print("Result({d}us): {d}\n", .{elapsed, sum});
}

fn removeScalar(comptime T: type, contents: []T, match: T) []const T {
    var i: usize = 0;
    var j: usize = 0;
    while(j < contents.len) {
        contents[i] = contents[j];
        if(contents[j] == match) {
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

fn readFilename(alloc: std.mem.Allocator) ![]u8 {
    const args = try std.process.argsAlloc(alloc);
    defer std.process.argsFree(alloc, args);
    if(args.len <= 1) {
        return error.MissingPath;
    }

    const arg = try alloc.alloc(u8, args[1].len);
    @memcpy(arg, args[1]);

    return arg;
}


const Operation = enum(u1) { add, mul };
const Problem = packed struct {
    op: Operation,
    width: u7
};


// Parses the problems, placing the result in-place of the original string array
fn parseProblems(contents: []u8) struct{usize, []Problem} {
    const op_start = std.mem.indexOfAny(u8, contents, "*+").?;
    const ops = contents[op_start..];

    std.debug.print("Operations: '{s}'\n", .{ops});
    const output = std.mem.bytesAsSlice(Problem, ops);


    var i: usize = 0;
    for (ops, 0..) |c, j| {
        if((c == '+' or c == '*')) {
            if(j != 0) i += 1;
            output[i] = @bitCast(@as(u8, 0));
        }

        switch(c) {
            '+' => output[i].op = .add ,
            '*' => output[i].op = .mul ,
            ' ' => output[i].width += 1 ,
            else => unreachable
        }
    }
    output[i].width += 1;
    return .{op_start, output[0..(i+1)]};
}
