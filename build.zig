const std = @import("std");
const config = @import("config");

pub fn build(b: *std.Build) !void {
    const exe = b.addExecutable(.{
        .name = "aoc-2025",
        .root_module = b.createModule(.{
            .root_source_file = b.path("main.zig"),
            .target = b.graph.host,
        }),
    });

    const day = b.option([]const u8, "day", "Which day to compile") orelse "day1";
    const samples = b.option(u32, "samples", "How many benchmarking samples to take") orelse 30;

    // Add compile-time configuration
    const options = b.addOptions();
    options.addOption([]const u8, "day", day);
    options.addOption(u32, "samples", samples);
    exe.root_module.addOptions("config", options);

    // Add compile-time module imports
    const root_path = b.pathJoin(&.{ day, "main.zig" });
    exe.root_module.addImport("solution", b.createModule(.{
        .root_source_file = b.path(root_path),
        .target = b.graph.host,
    }));

    const run_exe = b.addRunArtifact(exe);
    if (b.args) |args| {
        run_exe.addArgs(args);
    }

    var step = b.step("run", "Compiles and runs the program");
    step.dependOn(&run_exe.step);
}
