const std = @import("std");
const solution = @import("solution");
const config = @import("config");

const Instant = std.time.Instant;

pub fn main() !void {
    // Set up allocator state
    var alloc_state = std.heap.DebugAllocator(.{}).init;
    defer std.debug.assert(alloc_state.deinit() == .ok);
    const allocator = alloc_state.allocator();

    // Read filename from the CLI
    const name = readFilename(allocator) catch |err| switch(err) {
        error.MissingPath => {
            std.debug.print("You forgot the file name, silly billy :)\n", .{});
            std.process.exit(1);
        },
        else  => |e| @panic(@errorName(e))
    };
    defer allocator.free(name);


    // Open the file for reading
    const cwd = try std.fs.cwd().openDir(config.day, .{});
    var file = try cwd.openFile(name, .{});
    defer file.close();

    if(!@hasDecl(solution, "part1") and !@hasDecl(solution, "part2")) {
        @compileError("Day has no executable solutions");
    }

    if(@hasDecl(solution, "part1")) {
        try file.seekTo(0);

        const startTime = try Instant.now();

        const value = try solution.part1(&file);
        const endTime = try Instant.now();

        const elapsed = endTime.since(startTime) / 1000 / 1000;

        std.debug.print("Part 1 ({d}ms): {d}\n", .{elapsed, value});
    }

    if(@hasDecl(solution, "part2")) {
        try file.seekTo(0);

        const startTime = try Instant.now();

        const value = try solution.part2(&file);
        const endTime = try Instant.now();

        const elapsed = endTime.since(startTime) / 1000 / 1000;

        std.debug.print("Part 2 ({d}ms): {d}\n", .{elapsed, value});
    }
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
