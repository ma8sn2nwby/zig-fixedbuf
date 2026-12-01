# fixedbuf

A fixed-capacity buffer for Zig that validates its type parameters at comptime.

A `FixedBuf(T, capacity)` owns `[capacity]T` inline and tracks an initialized
length. Appending never allocates. Instantiating with a zero-sized element type,
zero capacity, or a backing array whose byte size overflows `usize` is a
compile error rather than a debug assertion.

## Why

Small parsers and protocol code often know an upper bound up front: a header
name, a token, a chunk of path. Carrying an allocator through that code adds an
error channel and a deallocation rule for no benefit. The bound becomes a
comptime constant here, so overflow is an ordinary runtime error and the
storage is part of the struct.

## Allocation strategy

- Zero allocations. All elements live inside the value; copies are plain struct
  copies.
- `capacity` bytes (plus alignment padding and the `usize` length) define the
  footprint of the value. Keep buffers on the stack or in another arena-backed
  struct, not on a hot recursive path.
- `appendSlice` is all-or-nothing: on `error.Overflow` the length is unchanged,
  so callers never observe a partially written slice.
- Aliasing is allowed. `buf.appendSlice(buf.constSlice())` copies correctly
  because the destination starts at `len`.

## Requirements

Zig **0.14.1**. The package uses the 0.14 module and test APIs from `build.zig`.

## Install

With the Zig package manager:

```sh
zig fetch --save git+https://github.com/ma8sn2nwby/zig-fixedbuf
```

Then in `build.zig`:

```zig
const fixedbuf = b.dependency("fixedbuf", .{
    .target = target,
    .optimize = optimize,
});
your_module.addImport("fixedbuf", fixedbuf.module("fixedbuf"));
```

Or vendor `src/` and import the files directly.

## Usage

```zig
const fixedbuf = @import("fixedbuf");

var line = fixedbuf.FixedString(128).init("HTTP/1.1 200 OK\r\n") catch unreachable;
line.append("Content-Length: 0\r\n") catch {
    // 128 bytes was not enough; no partial write happened.
};

var values = fixedbuf.FixedBuf(u32, 16).init();
values.append(7) catch unreachable;
for (values.constSlice()) |v| {
    std.debug.print("{d}\n", .{v});
}
```

`FixedString(n)` is `FixedBuf(u8, n)` with string helpers. Both expose
`slice`/`constSlice`, `pop`, `clearRetainingCapacity`, `remainingCapacity`,
`isFull`, `isEmpty`, `eql` and an `Iterator`.

## Ring buffer

For FIFO work there is `RingBuf(T, capacity)` in `src/ring/ring.zig`. It uses the
same inline storage and comptime validation, but pops from the head instead of
the tail, so a consumer does not shift elements. `push` reports `error.Full`
rather than overwriting.

```zig
var queue = fixedbuf.RingBuf(u32, 8).init();
queue.push(7) catch unreachable;
if (queue.pop()) |value| std.debug.print("{d}\n", .{value});
```

`drainAll` in `src/ring/drain.zig` pops oldest-first into a comptime callback,
which keeps output policy out of the container.

## Layout

```
build.zig             module declaration and `test` step
build.zig.zon         package metadata
src/fixedbuf.zig      FixedBuf(T, capacity), comptime checks, tests
src/fixed_string.zig  FixedString(capacity) byte-string wrapper, tests
src/ring/ring.zig     RingBuf(T, capacity) wrap-around FIFO, tests
src/ring/drain.zig    drainAll callback drain, test
src/root.zig          public module surface
```

## Tests

```sh
zig build test
```

The suite covers the overflow paths, the all-or-nothing contract of
`appendSlice`, self-aliasing, LIFO pop, and wrap-around FIFO order.

## License

MIT. See `LICENSE`.
