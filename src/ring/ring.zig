//! Fixed-capacity FIFO ring buffer over inline storage.
//!
//! `RingBuf` complements `FixedBuf`: appends are still O(1) and allocation
//! free, but removals happen at the front without shifting elements. The
//! read/write cursors wrap around the backing array.
//!
//! Comptime validation matches `FixedBuf`: nonzero element size, capacity of
//! at least one, and a backing array that fits in address space.

const std = @import("std");

pub const Error = error{Full};

pub fn RingBuf(comptime T: type, comptime capacity: usize) type {
    comptime {
        if (@sizeOf(T) == 0) {
            @compileError("RingBuf requires an element type with a nonzero size");
        }
        if (capacity == 0) {
            @compileError("RingBuf requires capacity >= 1");
        }
        if (capacity > std.math.maxInt(usize) / @sizeOf(T)) {
            @compileError("RingBuf backing array size overflows usize");
        }
    }

    return struct {
        const Self = @This();

        storage: [capacity]T = undefined,
        head: usize = 0,
        len: usize = 0,

        pub const Element = T;
        pub const max_len = capacity;

        pub fn init() Self {
            return .{};
        }

        /// Appends at the write end, wrapping the index. Fails when full.
        pub fn push(self: *Self, value: T) Error!void {
            if (self.isFull()) return error.Full;
            self.storage[(self.head + self.len) % capacity] = value;
            self.len += 1;
        }

        /// Removes and returns the oldest element, advancing the head.
        pub fn pop(self: *Self) ?T {
            if (self.isEmpty()) return null;
            const value = self.storage[self.head];
            self.head = (self.head + 1) % capacity;
            self.len -= 1;
            return value;
        }

        pub fn front(self: *const Self) ?T {
            if (self.isEmpty()) return null;
            return self.storage[self.head];
        }

        pub fn clearRetainingCapacity(self: *Self) void {
            self.head = 0;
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

        /// Oldest-first iteration without consuming elements.
        pub fn iterator(self: *const Self) Iterator {
            return .{ .ring = self };
        }

        pub const Iterator = struct {
            ring: *const Self,
            index: usize = 0,

            pub fn next(self: *Iterator) ?T {
                if (self.index == self.ring.len) return null;
                defer self.index += 1;
                return self.ring.storage[(self.ring.head + self.index) % capacity];
            }
        };
    };
}

test "fifo order survives wrap-around" {
    var ring = RingBuf(u8, 3).init();
    try ring.push('a');
    try ring.push('b');
    try std.testing.expectEqual(@as(?u8, 'a'), ring.pop());
    try ring.push('c');
    try ring.push('d');
    try std.testing.expectEqualStrings("bcd", &.{ ring.pop().?, ring.pop().?, ring.pop().? });
    try std.testing.expect(ring.isEmpty());
}

test "push reports full without writing" {
    var ring = RingBuf(u8, 2).init();
    try ring.push(1);
    try ring.push(2);
    try std.testing.expectError(error.Full, ring.push(3));
    try std.testing.expectEqual(@as(?u8, 1), ring.front());
}

test "iterator is oldest-first" {
    var ring = RingBuf(u8, 3).init();
    try ring.push('x');
    try ring.push('y');
    var it = ring.iterator();
    try std.testing.expectEqual(@as(?u8, 'x'), it.next());
    try std.testing.expectEqual(@as(?u8, 'y'), it.next());
    try std.testing.expectEqual(@as(?u8, null), it.next());
}
