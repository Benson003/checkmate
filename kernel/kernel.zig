// Copyright (c) 2026 Onyedika Nwankwo Benson
// All rights reserved.
//
// This source code is licensed under the BSD 3-Clause License found in the
// LICENSE file in the root directory of this source tree.
const std = @import("std");
const MemoryType = std.os.uefi.tables.MemoryType;
pub const Elf = @import("elf.zig");
pub const E820_MAX_ENTRIES = 512;
pub const BootParams = extern struct {
    e820_table: [E820_MAX_ENTRIES]BootE820Entries,
    screen_info: ScreenInfo,
    acpi_rsp_addr: u64,
    e820_entries: u32,
    pool_base_ptr: u64,
    pool_len: u64,
};

pub const BootE820Entries = extern struct {
    address: u64,
    size: u64,
    type: MemoryType,
};

pub const ScreenInfo = extern struct {
    lfb_base: u64,
    lfb_size: u64,
    lfb_width: u32,
    lfb_height: u32,
    lfb_linelength: u32,
    lfb_depth: u16,
    red_size: u8,
    red_pos: u8,
    green_size: u8,
    green_pos: u8,
    blue_size: u8,
    blue_pos: u8,
    rsvd_size: u8,
    rsvd_pos: u8,
};

const AccessByte = bitpack struct(u8) {
    accessed_bit: u1,
    read_write: u1,
    direction_conformining: u1,
    excutable: u1,
    descriptor_type: u1,
    descriptor_privilege_level: u2 = 0,
    present: u1 = 1,
};

const Flags = bitpack struct(u4) {
    reserved: u1 = 0,
    longmode: u1 = 1,
    db: u1 = 0,
    granuality: u1 = 1,
};

const SegementDescriptor64 = bitpack struct(u128) {
    limit1: u16,
    base1: u24,
    accces_byte: AccessByte,
    limit2: u4,
    flags: Flags,
    base2: u40,
    reserved: u32,
};
const GDTR = bitpack struct(u80) {
    size: u16,
    offset: u64,
};

var boot_params_ptr: ?*BootParams = null;
pub export fn _start() callconv(.c) noreturn {
    boot_params_ptr = @ptrFromInt(asm ("mov %%rdi, %[r]"
        : [r] "=r" (-> u64),
    ));
    const boot_params = boot_params_ptr.?;

    const buff: [*]u8 = @ptrFromInt(boot_params.pool_base_ptr);
    var fba: std.heap.FixedBufferAllocator = .init(buff[0..boot_params.pool_len]);
    const alloc = fba.allocator();

    asm volatile ("hlt");
    unreachable;
}

fn putPixel(x: u32, y: u32, r: u8, g: u8, b: u8) void {
    const si = boot_params_ptr.?.screen_info;
    if (x > si.lfb_width or y > si.lfb_height) return;

    const bpp = si.lfb_depth >> 3;

    const red_chan: u32 = (@as(u32, r) << @intCast(si.red_pos));
    const green_chan: u32 = (@as(u32, g) << @intCast(si.green_pos));
    const blue_chan: u32 = (@as(u32, b) << @intCast(si.blue_pos));
    const color: u32 = red_chan | green_chan | blue_chan;
    const loc = (x * si.lfb_linelength) + (y * bpp);
    if (loc + bpp > si.lfb_base) return;
    const addr = si.lfb_base + loc;
    const ptr: *volatile u32 = @ptrFromInt(addr);
    ptr.* = color;
}

fn drawRect(
    x: u32,
    y: u32,
    w: u32,
    h: u32,
    r: u8,
    g: u8,
    b: u8,
) void {
    const si = boot_params_ptr.?.screen_info;
    if (x > si.lfb_width or y > si.lfb_height) return;
    if ((x + w) > si.lfb_width or (y + h) > si.lfb_height) return;
    const bpp = si.lfb_depth >> 3;

    const red_chan: u32 = (@as(u32, r) << @intCast(si.red_pos));
    const green_chan: u32 = (@as(u32, g) << @intCast(si.green_pos));
    const blue_chan: u32 = (@as(u32, b) << @intCast(si.blue_pos));
    const color: u32 = red_chan | green_chan | blue_chan;
    const loc = (x * si.lfb_linelength) + (y * bpp);
    if (loc + bpp > si.lfb_base) return;
    const addr = si.lfb_base + loc;
    const ptr: [*]volatile u32 = @ptrFromInt(addr);

    var where = ptr;
    var i: u32 = 0;
    while (i < w) : (i += 1) {
        var j: u32 = 0;
        while (j < h) : (j += 1) {
            where[j] = color;
        }
        where = @ptrFromInt(@intFromPtr(where) + @as(u32, si.lfb_linelength));
    }
}
