const ui = @import("ui");
const Border = ui.gfx.Border;
const Color = ui.gfx.Color;

pub const scales = @import("scales.zig");
const Scale = scales.Scale;

pub const Palette = struct {
    base: Color,
    surface: Color,
    sunken: Color,
    divider: Color,
    border: Color,
    text: Color,
    subtle: Color,
    disabled: Color,
    accent: Color,
    ink: Color,
    danger: Color,
    warning: Color,
    success: Color,
};

const Tints = struct {
    danger: comptime_int,
    warning: comptime_int,
    success: comptime_int,
};

fn paletteOf(comptime neutral: Scale, comptime tints: Tints) Palette {
    const base = neutral.step(0);
    const sunken = neutral.veil(base, 100);

    // Half a step, as the scale has none between 0 and 100.
    var surface = sunken;
    surface.a /= 2;

    return .{
        .base = base,
        .surface = surface,
        .sunken = sunken,
        .divider = neutral.veil(base, 300),
        .border = neutral.veil(base, 400),
        .text = neutral.step(900),
        .subtle = neutral.step(800),
        .disabled = neutral.step(600),
        .accent = neutral.step(900),
        .ink = base,
        .danger = scales.red.step(tints.danger),
        .warning = scales.orange.step(tints.warning),
        .success = scales.green.step(tints.success),
    };
}

pub const light: Palette = paletteOf(scales.white, .{
    .danger = 600,
    .warning = 600,
    .success = 600,
});
pub const dark: Palette = paletteOf(scales.black, .{
    .danger = 500,
    .warning = 500,
    .success = 500,
});

pub const Mode = enum {
    dark,
    light,
};

pub const Theme = struct {
    mode: Mode = .light,

    pub fn palette(self: Theme) Palette {
        return switch (self.mode) {
            .dark => dark,
            .light => light,
        };
    }
};

pub fn outline(palette: Palette) Border {
    return .{
        .width = line,
        .color = palette.divider,
    };
}

pub const space = struct {
    pub const xs: f32 = 4;
    pub const s: f32 = 8;
    pub const m: f32 = 12;
    pub const l: f32 = 16;
    pub const xl: f32 = 24;
    pub const xxl: f32 = 32;
    pub const page: f32 = 32;
};

pub const radius = struct {
    pub const s: f32 = 4;
    pub const m: f32 = 8;
    pub const l: f32 = 12;
    pub const xl: f32 = 20;
    pub const xxl: f32 = 28;
};

pub const ring = struct {
    pub const width: f32 = 2;
    pub const offset: f32 = 2;
};

pub const line: f32 = 1;
pub const height: f32 = 36;
pub const button_height: f32 = 32;
pub const icon: f32 = 16;

pub const ButtonSize = struct {
    height: f32,
    radius: f32,

    pub const l: ButtonSize = .{
        .height = 40,
        .radius = 16,
    };
    pub const md: ButtonSize = .{
        .height = button_height,
        .radius = radius.l,
    };
    pub const s: ButtonSize = .{
        .height = 24,
        .radius = radius.m,
    };
};

pub const press = struct {
    pub const by: f32 = 0.9;
    pub const inset: f32 = 1.5;
};

pub const motion = ui.tween(.{
    .duration = 0.125,
    .curve = .ease_out,
});

// Only for positions and sizes: a color that overshoots looks as if it
// blinked.
pub const spring = ui.spring(.{
    .damping = 0.45,
    .stiffness = 900,
});

pub const calm = ui.spring(.{
    .damping = 0.8,
    .stiffness = 900,
});

/// Content always fades in and out. This is what it does besides.
pub const Transition = struct {
    scale: f32 = 1,
    from: ui.Point = .{},
    duration: f32 = 0.15,
    curve: ui.motion.Curve = .ease_out,

    pub const fade: Transition = .{};
    pub const pop: Transition = .{ .scale = 0.95 };
    pub const slide: Transition = .{ .from = .{ .x = space.xl } };
};

pub const tracking: f32 = -0.02;

pub const Weight = enum {
    bold,
    regular,
};

pub const Role = enum {
    body,
    caption,
    display,
    h1,
    h2,
    h3,
    tiny,
    title,

    pub fn size(self: Role) f32 {
        return switch (self) {
            .display => 39,
            .title => 32,
            .h1 => 22,
            .h2 => 19,
            .h3 => 16,
            .body => 13,
            .caption => 11,
            .tiny => 9,
        };
    }

    pub fn lineHeight(self: Role) f32 {
        return switch (self) {
            .display => 48,
            .title => 40,
            .h1 => 28,
            .h2 => 24,
            .h3, .body => 20,
            .caption => 16,
            .tiny => 12,
        };
    }

    pub fn weight(self: Role) Weight {
        return switch (self) {
            .display, .title, .h1, .h2, .h3 => .bold,
            .body, .caption, .tiny => .regular,
        };
    }
};

pub const Tone = enum {
    accent,
    danger,
    disabled,
    ink,
    subtle,
    success,
    text,
    warning,

    pub fn color(self: Tone, palette: Palette) Color {
        return switch (self) {
            inline else => |tone| @field(palette, @tagName(tone)),
        };
    }
};

pub const fonts = struct {
    pub const regular = "DMSans-Medium";
    pub const bold = "DMSans-Bold";
    pub const regular_fallback = "NotoSansJP-Medium";
    pub const bold_fallback = "NotoSansJP-Bold";
    pub const icons = "Solar";
    pub const icons_fill = "Solar-Fill";

    pub fn of(weight: Weight) []const u8 {
        return switch (weight) {
            .bold => bold,
            .regular => regular,
        };
    }

    pub fn fallback(weight: Weight) []const u8 {
        return switch (weight) {
            .bold => bold_fallback,
            .regular => regular_fallback,
        };
    }

    pub fn paths(comptime assets: []const u8) []const [:0]const u8 {
        return &.{
            assets ++ "/" ++ regular ++ ".ttf",
            assets ++ "/" ++ bold ++ ".ttf",
            assets ++ "/" ++ regular_fallback ++ ".otf",
            assets ++ "/" ++ bold_fallback ++ ".otf",
            assets ++ "/" ++ icons ++ ".ttf",
            assets ++ "/" ++ icons_fill ++ ".ttf",
        };
    }
};
