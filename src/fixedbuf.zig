//! Fixed-capacity buffer with compile-time validation.
//!
//! Storage is inline in the returned struct: no allocator, no heap. Element
//! size and capacity are checked while compiling, so a bad instantiation is a
//! compile error instead of a runtime surprise.

const std = @import("std");

pub const Error = error{Overflow};

pub fn FixedBuf(comptime T: type, comptime capacity: usize) type {
    comptime {
        if (@sizeOf(T) == 0) {
            @compileError("FixedBuf requires an element type with a nonzero size");
        }
        if (capacity == 0) {
            @compileError("FixedBuf requires capacity >= 1");
        }
        if (capacity > std.math.maxInt(usize) / @sizeOf(T)) {
            @compileError("FixedBuf backing array size overflows usize");
        }
    }

    return struct {
        const Self = @This();

        items: [capacity]T = undefined,
        len: usize = 0,

        pub const Element = T;
        pub const max_len = capacity;

        pub fn init() Self {
            return .{};
        }

        /// Copies `values` into a new buffer. On `error.Overflow` the returned
        /// value is discarded, so there is no partially initialized buffer.
        pub fn fromSlice(values: []const T) Error!Self {
            var buf = Self.init();
            try buf.appendSlice(values);
            return buf;
        }

        pub fn append(self: *Self, value: T) Error!void {
            if (self.len == capacity) return error.Overflow;
            self.items[self.len] = value;
            self.len += 1;
        }

        /// Appends all of `values` or none of them. `values` may alias `self`.
        pub fn appendSlice(self: *Self, values: []const T) Error!void {
            if (values.len > self.remainingCapacity()) return error.Overflow;
            std.mem.copyForwards(T, self.items[self.len..][0..values.len], values);
            self.len += values.len;
        }

        /// Appends without a bounds check; the caller guarantees spare room.
        pub fn appendAssumeCapacity(self: *Self, value: T) void {
            std.debug.assert(self.len < capacity);
            self.items[self.len] = value;
            self.len += 1;
        }

        /// Removes and returns the last element, or null when empty.
        pub fn pop(self: *Self) ?T {
            if (self.len == 0) return null;
            self.len -= 1;
            return self.items[self.len];
        }

        pub fn clearRetainingCapacity(self: *Self) void {
            self.len = 0;
        }

        pub fn remainingCapacity(self: *const Self) usize {
            return capacity - self.len;
        }

        pub fn isFull(self: *const Self) bool {
            return self.len == capacity;
        }

        pub fn isEmpty(self: *const Self) bool {
            return self.len == 0;
        }

        /// Mutable view of the initialized region.
        pub fn slice(self: *Self) []T {
            return self.items[0..self.len];
        }

        /// Immutable view of the initialized region.
        pub fn constSlice(self: *const Self) []const T {
            return self.items[0..self.len];
        }

        pub fn eql(self: *const Self, other: []const T) bool {
            return std.mem.eql(T, self.constSlice(), other);
        }

        pub fn iterator(self: *const Self) Iterator {
            return .{ .items = self.constSlice() };
        }

        pub const Iterator = struct {
            items: []const T,
            index: usize = 0,

            pub fn next(self: *Iterator) ?T {
                if (self.index == self.items.len) return null;
                defer self.index += 1;
                return self.items[self.index];
            }
        };
    };
}

test "append fills the buffer, then reports overflow" {
    var buf = FixedBuf(u8, 3).init();
    try buf.append('a');
    try buf.append('b');
    try buf.append('c');
    try std.testing.expect(buf.isFull());
    try std.testing.expectError(error.Overflow, buf.append('d'));
    try std.testing.expectEqualStrings("abc", buf.constSlice());
}

test "appendSlice either copies everything or nothing" {
    var buf = FixedBuf(u8, 4).init();
    try buf.appendSlice("ab");
    try std.testing.expectError(error.Overflow, buf.appendSlice("cde"));
    try std.testing.expectEqualStrings("ab", buf.constSlice());
    try buf.appendSlice("cd");
    try std.testing.expectEqualStrings("abcd", buf.constSlice());
}

test "appendSlice accepts its own contents" {
    var buf = try FixedBuf(u8, 8).fromSlice("ab");
    try buf.appendSlice(buf.constSlice());
    try std.testing.expectEqualStrings("abab", buf.constSlice());
}

test "pop walks back to empty" {
    var buf = try FixedBuf(u16, 2).fromSlice(&.{ 7, 9 });
    try std.testing.expectEqual(@as(?u16, 9), buf.pop());
    try std.testing.expectEqual(@as(?u16, 7), buf.pop());
    try std.testing.expectEqual(@as(?u16, null), buf.pop());
    try std.testing.expect(buf.isEmpty());
}

test "iterator yields insertion order" {
    const buf = try FixedBuf(u8, 3).fromSlice("xyz");
    var it = buf.iterator();
    try std.testing.expectEqual(@as(?u8, 'x'), it.next());
    try std.testing.expectEqual(@as(?u8, 'y'), it.next());
    try std.testing.expectEqual(@as(?u8, 'z'), it.next());
    try std.testing.expectEqual(@as(?u8, null), it.next());
}
