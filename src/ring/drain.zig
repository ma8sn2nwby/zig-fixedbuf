//! Draining helper for `RingBuf`.
//!
//! Keeps the emit policy at the call site: pass a comptime function and every
//! queued element is handed to it oldest-first until the ring is empty.

const std = @import("std");
const ring = @import("ring.zig");

pub fn drainAll(
    comptime T: type,
    comptime capacity: usize,
    buf: *ring.RingBuf(T, capacity),
    comptime emit: fn (T) void,
) void {
    while (buf.pop()) |value| emit(value);
}

test "drainAll visits every element oldest-first, then empties" {
    const Sink = struct {
        var out: [4]u8 = undefined;
        var len: usize = 0;

        fn emit(value: u8) void {
            out[len] = value;
            len += 1;
        }
    };

    var buf = ring.RingBuf(u8, 4).init();
    try buf.push('w');
    try buf.push('x');
    try buf.push('y');

    drainAll(u8, 4, &buf, Sink.emit);

    try std.testing.expectEqualStrings("wxy", Sink.out[0..Sink.len]);
    try std.testing.expect(buf.isEmpty());
}
