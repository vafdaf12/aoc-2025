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
    fn clone(self: BitGrid, alloc: std.mem.Allocator) !BitGrid {
        var grid: BitGrid = self;
        grid.data = try alloc.alloc(u8, grid.data.len);
        @memcpy(grid.data, self.data);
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

    fn unsetGrid(self: BitGrid, other: BitGrid) error{SizeMismatch}!void {
        if(self.width != other.width or self.height != other.height) {
            return error.SizeMismatch;
        }
        for (0..self.data.len) |i| {
            self.data[i] &= ~other.data[i];
        }
    }

    fn clear(self: BitGrid) void {
        @memset(self.data, 0);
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


fn countAccessible(grid: BitGrid, flags: BitGrid) !usize {
    var sum: usize = 0;
    for(0..grid.height) |y| {
        for(0..grid.width) |x| {
            if(!grid.get(@intCast(x), @intCast(y)).?) {
                continue;
            }

            const n = grid.getNeighbors(@intCast(x), @intCast(y)).?;
            if(@popCount(@as(u8, @bitCast(n))) < 4) {
                try flags.set(@intCast(x), @intCast(y));
                sum += 1;
            }
        }
    }
    return sum;
}


fn printGrid(writer: *std.io.Writer, grid: BitGrid, char: u8) !void {
    for(0..grid.height) |y| {
        try writer.writeByte('|');
        for(0..grid.width) |x| {
            switch(grid.get(@intCast(x), @intCast(y)).?) {
                true => try writer.writeByte(char),
                false => try writer.writeByte(' '),
            }
        }
        _ = try writer.write("|\n");
        try writer.flush();
    }
}

pub fn main() !void {
    // Open the file for reading
    var file = try std.fs.cwd().openFile("input.txt", .{});
    defer file.close();

    // Set up stdout buffer
    var stdout_buf: [256]u8 = undefined;
    var stdout_writer = std.fs.File.stdout().writer(&stdout_buf);
    var stdout = &stdout_writer.interface;

    // Initialize memory arena
    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer arena.deinit();
    const allocator = arena.allocator();

    // Create the grid
    const size = try calculateGridSize(&file);
    var grid = try BitGrid.init(size[0], size[1], allocator);
    defer grid.deinit(allocator);
    try parseGrid(&file, &grid);

    // Create flag grid
    var flagGrid = try BitGrid.init(size[0], size[1], allocator);
    defer flagGrid.deinit(allocator);


    try printGrid(stdout, grid, '@');

    const startTime = try Instant.now();
    var count = try countAccessible(grid, flagGrid);
    var sum: usize = 0;
    while(count > 0) {
        sum += count;
        try grid.unsetGrid(flagGrid);
        flagGrid.clear();
        count = try countAccessible(grid, flagGrid);
    }

    const endTime = try Instant.now();
    const millisTotal = endTime.since(startTime) / 1000 / 1000;


    // Print divider
    for (0..(grid.width+2)) |_| {
        try stdout.writeByte('-');
    }
    try stdout.writeByte('\n');
    try stdout.flush();

    try printGrid(stdout, grid, '@');


    try stdout.print("Grid size: {d}x{d}\n", .{grid.width, grid.height});
    try stdout.flush();


    // Set up stdout buffer
    try stdout.print("Result ({d}ms): {d}\n", .{millisTotal,  sum});
    try stdout.flush();

}
