const std = @import("std");
const lib = @import("lib");

const Cell = enum(u8) {
    source,
    splitter,
    empty,
    beam,

    fn toChar(cell: Cell) u8 {
        return switch (cell) {
            .source => 'S',
            .empty => ' ',
            .splitter => '<',
            .beam => '-',
        };
    }
};

const Pos = struct { x: u16, y: u16 };

const Splitter = struct {
    pos: Pos,
    left_index: ?usize = null,
    right_index: ?usize = null,
};

const ManifoldGraph = struct {
    root: usize,
    splitters: []Splitter,

    const ParseError = std.mem.Allocator.Error || error{ InvalidCharacter, GridTooLarge };

    fn parse(slice: []u8, alloc: std.mem.Allocator) ParseError!ManifoldGraph {
        const splitter_count = std.mem.count(u8, slice, "^");
        const data = try alloc.alloc(Splitter, splitter_count);

        var start_pos: Pos = undefined;

        var it = std.mem.splitScalar(u8, slice, '\n');
        var y: usize = 0;
        var i: usize = 0;
        while (it.next()) |line| : (y += 1) {
            for (line, 0..) |cell, x| {
                switch (cell) {
                    'S' => {
                        start_pos = .{ .x = @intCast(x), .y = @intCast(y) };
                    },
                    '^' => {
                        data[i] = .{ .pos = .{ .x = @intCast(x), .y = @intCast(y) } };
                        i += 1;
                    },
                    '.' => {},
                    else => return ParseError.InvalidCharacter,
                }
            }
        }

        var manifold = ManifoldGraph{
            .root = 0,
            .splitters = data,
        };
        manifold.root = manifold.castBeamIndex(start_pos).?;
        return manifold;
    }

    /// Connects the splitters together in a graph
    fn computeReachability(self: *ManifoldGraph) void {
        for (self.splitters) |*splitter| {
            if (splitter.pos.x > 0) {
                splitter.left_index = self.castBeamIndex(.{ .x = splitter.pos.x - 1, .y = splitter.pos.y });
            }
            splitter.right_index = self.castBeamIndex(.{ .x = splitter.pos.x + 1, .y = splitter.pos.y });
        }
    }

    /// Casts a beam downward in the manifold, returning the index of
    /// the first splitter that a beam collides with (if any).
    fn castBeamIndex(self: ManifoldGraph, source: Pos) ?usize {
        for (self.splitters, 0..) |splitter, i| {
            if (splitter.pos.x == source.x and splitter.pos.y > source.y) {
                return i;
            }
        }
        return null;
    }
};

pub fn solve(file: *std.fs.File) !usize {
    var alloc_state = std.heap.DebugAllocator(.{
        .safety = true,
        //.verbose_log = true,
    }).init;
    defer std.debug.assert(alloc_state.deinit() == .ok);

    var arena_state = std.heap.ArenaAllocator.init(alloc_state.allocator());
    defer arena_state.deinit();
    const alloc = arena_state.allocator();

    var manifold: ManifoldGraph = undefined;
    {
        var contents = try lib.readFile(file, alloc);
        defer alloc.free(contents);

        contents = lib.removeScalar(u8, contents, '\r');
        contents = @constCast(std.mem.trim(u8, contents, "\r\n "));

        manifold = try ManifoldGraph.parse(contents, alloc);
        manifold.computeReachability();
    }

    var reachable = try std.DynamicBitSet.initEmpty(alloc, manifold.splitters.len);
    defer reachable.deinit();

    var queue = try std.DynamicBitSet.initEmpty(alloc, manifold.splitters.len);
    defer queue.deinit();

    queue.set(manifold.root);
    while (queue.findFirstSet()) |i| {
        reachable.set(i);
        queue.unset(i);

        if (manifold.splitters[i].left_index) |j| {
            if (!reachable.isSet(j)) queue.set(j);
        }
        if (manifold.splitters[i].right_index) |j| {
            if (!reachable.isSet(j)) queue.set(j);
        }
    }

    return reachable.count();
}
