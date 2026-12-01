//! Public module surface.
//!
//! Consumers import this file as the `fixedbuf` module:
//!
//!     const fixedbuf = @import("fixedbuf");
//!     var header = fixedbuf.FixedString(64).init("HTTP/1.1 ") catch unreachable;

pub const fixedbuf = @import("fixedbuf.zig");
pub const fixed_string = @import("fixed_string.zig");

pub const FixedBuf = fixedbuf.FixedBuf;
pub const FixedString = fixed_string.FixedString;

test {
    @import("std").testing.refAllDecls(@This());
}
