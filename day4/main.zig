const std = @import("std");
const Instant = std.time.Instant;


const BitGrid = struct{
    width: u32,
    height: u32,
    data: []u8,

    const Index = packed struct {
        offset: u3,
        byte: u29,
    };

    const Neighbor = packed struct {
        nw: u1,
        n: u1,
        ne: u1,
        sw: u1,
        s: u1,
        se: u1,
        w: u1,
        e: u1
    };

    fn init(width: u32, height: u32, alloc: std.mem.Allocator) !BitGrid {
        const total = width*height;
        const num_bytes = std.math.divCeil(usize, total, 8) catch unreachable;
        const grid = BitGrid{
            .width = width,
            .height = height,
            .data = try alloc.alloc(u8, num_bytes)
        };
        @memset(grid.data, 0);
        return grid;
    }

    fn deinit(self: *const BitGrid, alloc: std.mem.Allocator) void {
        alloc.free(self.data);
    }


    fn get(self: BitGrid, x: i32, y: i32) ?bool {
        if(x < 0 or x >= self.width) return null;
        if(y < 0 or y >= self.height) return null;

        const index = self.bitPosition(@bitCast(x), @bitCast(y));
        const mask = bitMask(index.offset);

        return self.data[index.byte] & mask != 0;
    }


    fn set(self: BitGrid, x: i32, y: i32) error{OutOfBounds}!void {
        if(x < 0 or x >= self.width) return error.OutOfBounds;
        if(y < 0 or y >= self.height) return error.OutOfBounds;

        const index = self.bitPosition(@bitCast(x), @bitCast(y));
        const mask = bitMask(index.offset);

        self.data[index.byte] |= mask;
    }

    fn unset(self: BitGrid, x: i32, y: i32) error{OutOfBounds}!void {
        if(x < 0 or x >= self.width) return error.OutOfBounds;
        if(y < 0 or y >= self.height) return error.OutOfBounds;

        const index = self.bitPosition(@bitCast(x), @bitCast(y));
        const mask = bitMask(index.offset);

        self.data[index.byte] &= ~mask;
    }

    fn getNeighbors(self: BitGrid, x: i32, y: i32) ?Neighbor {
        if(x < 0 or x >= self.width) return null;
        if(y < 0 or y >= self.height) return null;

        var neighbors: Neighbor = @bitCast(@as(u8, 0));
        if(x > 0) {
            neighbors.w = if(self.get(x-1, y).?) 1 else 0;
            if(y > 0) {
                neighbors.nw = if(self.get(x-1, y-1).?) 1 else 0;
            }
            if(y < self.height-1) {
                neighbors.sw = if(self.get(x-1, y+1).?) 1 else 0;
            }
        }
        if(x < self.width-1) {
            neighbors.e = if(self.get(x+1, y).?) 1 else 0;
            if(y > 0) {
                neighbors.ne = if(self.get(x+1, y-1).?) 1 else 0;
            }
            if(y < self.height-1) {
                neighbors.se = if(self.get(x+1, y+1).?) 1 else 0;
            }
        }

        if(y > 0) {
            neighbors.n = if(self.get(x, y-1).?) 1 else 0;
        }
        if(y < self.height-1) {
            neighbors.s= if(self.get(x, y+1).?) 1 else 0;
        }
        return neighbors;
    }


    inline fn bitPosition(self: BitGrid, x: u32, y: u32) Index {
        return @bitCast(self.width*y + x);
    }
    inline fn bitMask(offset: u3) u8 {
        return @as(u8, 1) << 7 - offset;
    }
};

fn calculateGridSize(file: *std.fs.File) !struct{u16, u16} {

    // Find the grid size
    var width_found = false;
    var width: u16 = 0;
    var height: u16 = 0;

    var buf: [64]u8 = undefined;
    try file.seekTo(0);
    while(try file.getPos() != try file.getEndPos()) {
        const n = try file.read(&buf);

        // TODO: Figure out a way to not have this branch
        if(!width_found) {
            const index = std.mem.indexOfAny(u8, buf[0..n], "\r\n");
            width += @truncate(index orelse n);
            width_found = index != null;
        }
        for(buf[0..n]) |c| {
            if(c == '\n') {
                height += 1;
            }
        }
    }

    return .{width, height};
}

fn parseGrid(file: *std.fs.File, out: *BitGrid) !void {
    try file.seekTo(0);
    var buf: [64]u8 = undefined;

    var x: u31 = 0;
    var y: u31 = 0;
    while(try file.getPos() != try file.getEndPos()) {
        const n = try file.read(&buf);
        chunk: for(buf[0..n]) |c| {
            if(c == '\r') continue :chunk;
            if(c == '\n') {
                y += 1;
                x = 0;
                continue :chunk;
            }

            switch(c) {
                '.' => out.unset(x, y) catch unreachable,
                '@' => out.set(x, y) catch unreachable,
                else => std.debug.panic("Invalid cell value: '{d}'\n", .{c})
            }
            x += 1;
        }
    }
}


pub fn main() !void {
    // Open the file for reading
    var file = try std.fs.cwd().openFile("input.txt", .{});
    defer file.close();


    // Initialize memory arena
    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer arena.deinit();
    const allocator = arena.allocator();


    // Create the grid
    const size = try calculateGridSize(&file);
    var grid = try BitGrid.init(size[0], size[1], allocator);
    defer grid.deinit(allocator);
    try parseGrid(&file, &grid);

    // Set up stdout buffer
    var stdoutBuf: [256]u8 = undefined;
    var stdoutWriter = std.fs.File.stdout().writer(&stdoutBuf);
    var stdout = &stdoutWriter.interface;



    var sum: usize = 0;
    for(0..grid.height) |y| {
        try stdout.writeByte('|');
        for(0..grid.width) |x| {

            switch(grid.get(@intCast(x), @intCast(y)).?) {
                true => try stdout.writeByte('@'),
                false => try stdout.writeByte(' '),
            }
        }
        _ = try stdout.write("|\n");
        try stdout.flush();
    }

    try stdout.print("Grid size: {d}x{d}\n", .{grid.width, grid.height});
    try stdout.flush();


    const startTime = try Instant.now();
    for(0..grid.height) |y| {
        for(0..grid.width) |x| {
            if(!grid.get(@intCast(x), @intCast(y)).?) {
                continue;
            }

            const n = grid.getNeighbors(@intCast(x), @intCast(y)).?;
            if(@popCount(@as(u8, @bitCast(n))) < 4) {
                sum += 1;
            }
        }
    }
    const endTime = try Instant.now();
    const millisTotal = endTime.since(startTime) / 1000 / 1000;

    // Set up stdout buffer
    try stdout.print("Result ({d}ms): {d}\n", .{millisTotal,  sum});
    try stdout.flush();

}
