//! Byte-string wrapper over `FixedBuf(u8, capacity)`.
//!
//! Useful for names, paths and protocol tokens where the maximum size is
//! known at comptime and an allocator would be overhead.

const std = @import("std");
const fixedbuf = @import("fixedbuf.zig");

pub const Error = fixedbuf.Error;

pub fn FixedString(comptime capacity: usize) type {
    return struct {
        const Self = @This();

        buf: fixedbuf.FixedBuf(u8, capacity) = .{},

        pub const max_len = capacity;

        pub fn init(text: []const u8) Error!Self {
            var s = Self{};
            try s.append(text);
            return s;
        }

        pub fn append(self: *Self, text: []const u8) Error!void {
            try self.buf.appendSlice(text);
        }

        pub fn appendByte(self: *Self, byte: u8) Error!void {
            try self.buf.append(byte);
        }

        pub fn str(self: *const Self) []const u8 {
            return self.buf.constSlice();
        }

        pub fn eql(self: *const Self, other: []const u8) bool {
            return self.buf.eql(other);
        }

        pub fn remainingCapacity(self: *const Self) usize {
            return self.buf.remainingCapacity();
        }

        pub fn isFull(self: *const Self) bool {
            return self.buf.isFull();
        }
    };
}

test "fixed string stores text up to capacity" {
    var name = try FixedString(8).init("GET /");
    try name.append("x");
    try std.testing.expectEqualStrings("GET /x", name.str());
    try std.testing.expectEqual(@as(usize, 2), name.remainingCapacity());
}

test "fixed string rejects overflow without mutating" {
    var token = try FixedString(4).init("abcd");
    try std.testing.expectError(error.Overflow, token.appendByte('e'));
    try std.testing.expect(token.eql("abcd"));
}
