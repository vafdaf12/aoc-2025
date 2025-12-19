const std = @import("std");

pub fn build(b: *std.Build) !void {
    var dir = try std.fs.cwd().openDir(".", .{
        .access_sub_paths = false,
        .iterate = true,
        .no_follow = true
    });
    defer dir.close();

    var it = dir.iterate();
    while (try it.next()) |entry| {
        // Filter out entries that aren't candidates
        if(entry.kind != .directory) continue;
        if(!std.mem.startsWith(u8, entry.name, "day")) continue;

        try registerDay(b, entry.name);
    }
}


fn registerDay(b: *std.Build, name: []const u8) !void {
    var fmt_buffer: [64]u8 = undefined;

    // Add compilation step
    const exe = b.addExecutable(.{
        .name = name,
        .root_module = b.createModule(.{
            .root_source_file = b.path(try std.fmt.bufPrint(&fmt_buffer, "{s}/main.zig", .{name})),
            .target = b.graph.host
        }),
    });
    b.installArtifact(exe);


    // Add execution of compiled executable
    const run_exe = b.addRunArtifact(exe);
    run_exe.setCwd(.{ .cwd_relative = name });
    if(b.args) |args| {
        run_exe.addArgs(args);
    }

    // Create a build step within zig build
    const day = std.fmt.parseInt(u8, name[3..], 10) catch unreachable;
    const desc = try std.fmt.bufPrint(&fmt_buffer, "Compiles and run Day {d}", .{day});
    var step = b.step(name, desc);
    step.dependOn(&run_exe.step);
}

