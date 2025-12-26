const std = @import("std");
const config = @import("config");

pub fn build(b: *std.Build) !void {
    const day = b.option(u8, "day", "Which day to compile") orelse 1;
    const samples = b.option(u32, "samples", "How many benchmarking samples to take") orelse 0;
    const optimize = b.standardOptimizeOption(.{});

    const exe = b.addExecutable(.{
        .name = "aoc-2025",
        .root_module = b.createModule(.{
            .root_source_file = b.path("main.zig"),
            .target = b.graph.host,
            .optimize =  optimize
        }),
    });

    var buf: [5]u8 = undefined;
    const day_str =  try std.fmt.bufPrint(&buf, "day{d}", .{day});

    // Add compile-time configuration
    const options = b.addOptions();
    options.addOption([]const u8, "day", day_str);
    options.addOption(u32, "samples", samples);
    exe.root_module.addOptions("config", options);

    const lib_module = b.createModule(.{
        .root_source_file = b.path("lib/root.zig"),
        .target = b.graph.host,
        .optimize =  optimize
    });

    // Add compile-time module imports
    const sol_path = b.pathJoin(&.{ day_str, "main.zig" });
    const sol_module = b.createModule(.{
        .root_source_file = b.path(sol_path),
        .target = b.graph.host,
        .optimize =  optimize
    });
    sol_module.addImport("lib", lib_module);
    exe.root_module.addImport("solution", sol_module);

    const run_exe = b.addRunArtifact(exe);
    if (b.args) |args| {
        run_exe.addArgs(args);
    }

    var step = b.step("run", "Compiles and runs the program");
    step.dependOn(&run_exe.step);
}
