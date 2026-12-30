const std = @import("std");
const ui = @import("ui");
const Color = ui.gfx.Color;

/// Goes from 0 to 900 in steps of 100.
pub const Scale = struct {
    colors: [10]Color,

    fn of(comptime values: [10]u24) Scale {
        var scale: Scale = undefined;
        for (&scale.colors, values) |*color, value| color.* = .rgb(value);

        return scale;
    }

    pub fn step(self: Scale, number: comptime_int) Color {
        if (number < 0 or number > 900 or number % 100 != 0)
            @compileError("a scale has the steps 0, 100, 200 and so on up to 900");

        return self.colors[number / 100];
    }

    /// Looks like the step while it lies on the base, and lets anything else
    /// shine through.
    pub fn veil(self: Scale, base: Color, number: comptime_int) Color {
        return veilOf(base, self.step(number));
    }
};

/// The most translucent color that looks like the given one on the base.
pub fn veilOf(base: Color, color: Color) Color {
    const from = channelsOf(base);
    const to = channelsOf(color);

    var alpha: f32 = 0;
    for (from, to) |low, high| {
        const room = if (high < low) low else 255 - low;
        if (room > 0) alpha = @max(alpha, @ceil(@abs(high - low) * 255 / room));
    }
    if (alpha == 0) return (if (base.r < 128) Color.white else Color.black).alpha(0);

    return .{
        .r = unmixed(from[0], to[0], alpha),
        .g = unmixed(from[1], to[1], alpha),
        .b = unmixed(from[2], to[2], alpha),
        .a = @round(alpha),
    };
}

fn unmixed(low: f32, high: f32, alpha: f32) u8 {
    return @round(std.math.clamp(low + (high - low) * 255 / alpha, 0, 255));
}

fn channelsOf(color: Color) [3]f32 {
    return .{
        @floatFromInt(color.r),
        @floatFromInt(color.g),
        @floatFromInt(color.b),
    };
}

pub const white: Scale = .of(.{
    0xffffff,
    0xf5f5f5,
    0xebebeb,
    0xe1e1e1,
    0xcecece,
    0xb7b7b7,
    0x9e9e9e,
    0x7d7d7d,
    0x5d5d5d,
    0x161616,
});

pub const black: Scale = .of(.{
    0x000000,
    0x161616,
    0x1f1f1f,
    0x292929,
    0x383838,
    0x4a4a4a,
    0x5d5d5d,
    0x7d7d7d,
    0x9e9e9e,
    0xe4e4e4,
});

pub const red: Scale = .of(.{
    0xfcf3f2,
    0xffdfdc,
    0xfcc4bf,
    0xfda29a,
    0xfb756e,
    0xf24244,
    0xc53637,
    0x9c2627,
    0x721c1c,
    0x4a1312,
});

pub const orange: Scale = .of(.{
    0xfdf3ec,
    0xfae3d2,
    0xf5cba9,
    0xefae79,
    0xe88a2d,
    0xcc7200,
    0xa55d0c,
    0x814706,
    0x603200,
    0x3e2004,
});

pub const green: Scale = .of(.{
    0xeef8f0,
    0xd8efdb,
    0xb4e2bc,
    0x89d298,
    0x42c169,
    0x1ca751,
    0x138840,
    0x056a2f,
    0x074d22,
    0x083216,
});

pub const blue: Scale = .of(.{
    0xeff6fe,
    0xdae9fd,
    0xbad7fd,
    0x94c1fa,
    0x67a7f8,
    0x378cf1,
    0x2971c6,
    0x1b589e,
    0x144073,
    0x0d294b,
});

test "a veil on its base looks like the step" {
    inline for (.{
        white,
        black,
        red,
        orange,
        green,
        blue,
    }) |scale| {
        for ([_]Color{
            .white,
            .black,
        }) |base| {
            inline for (0..10) |index| {
                const veil = channelsOf(scale.veil(base, index * 100));
                const alpha = @as(f32, @floatFromInt(scale.veil(base, index * 100).a)) / 255;
                for (channelsOf(base), veil, channelsOf(scale.step(index * 100))) |low, high, wanted|
                    try std.testing.expectApproxEqAbs(wanted, std.math.lerp(low, high, alpha), 1);
            }
        }
    }
}
