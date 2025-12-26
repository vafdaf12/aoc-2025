const std = @import("std");

const File = std.fs.File;
const Allocator = std.mem.Allocator;

/// Reads the entirety of a file into memory, returning the allocated bytes.
pub fn readFile(file: *File, allocator: Allocator) ![]u8 {
    const stat = try file.stat();
    const buf = try allocator.alloc(u8, stat.size);
    std.debug.assert(try file.read(buf) == stat.size);

    return buf;
}

/// Removes a scalar from a slice in-place.
pub fn removeScalar(comptime T: type, contents: []T, match: T) []const T {
    var i: usize = 0;
    var j: usize = 0;
    while (j < contents.len) {
        contents[i] = contents[j];
        if (contents[j] != match) {
            i += 1;
        }
        j += 1;
    }
    return contents[0..i];
}
