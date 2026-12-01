//! Public module surface.
//!
//! Consumers import this file as the `fixedbuf` module:
//!
//!     const fixedbuf = @import("fixedbuf");
//!     var header = fixedbuf.FixedString(64).init("HTTP/1.1 ") catch unreachable;

pub const fixedbuf = @import("fixedbuf.zig");
pub const fixed_string = @import("fixed_string.zig");
pub const ring = @import("ring/ring.zig");
pub const drain = @import("ring/drain.zig");

pub const FixedBuf = fixedbuf.FixedBuf;
pub const FixedString = fixed_string.FixedString;
pub const RingBuf = ring.RingBuf;

test {
    @import("std").testing.refAllDecls(@This());
}
