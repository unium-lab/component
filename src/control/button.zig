const ui = @import("ui");
const Color = ui.gfx.Color;

const Disabled = @import("../shared/disabled.zig").Disabled;
const ink_zig = @import("../shared/ink.zig");
const Ink = ink_zig.Ink;
const isIcon = @import("../display/icon.zig").isIcon;
const part = @import("../shared/part.zig");
const tokens = @import("../design/tokens.zig");
const ButtonSize = tokens.ButtonSize;
const space = tokens.space;
const Theme = tokens.Theme;

const Kind = enum {
    fill,
    ghost,
    outline,
    plain,
};

fn ghostOf(disabling: *const Disabled, theme: *const Theme, touch: *const ui.Interaction) Color {
    const palette = theme.palette();
    if (disabling.on) return palette.sunken.alpha(0);
    if (touch.pressed) return palette.divider;

    return if (touch.hovered) palette.sunken else palette.sunken.alpha(0);
}

// Looks like a tab that is not chosen.
fn hollowOf(disabling: *const Disabled, theme: *const Theme, touch: *const ui.Interaction) Color {
    const palette = theme.palette();
    if (disabling.on) return palette.surface.alpha(0);
    if (touch.pressed) return palette.sunken;

    return if (touch.hovered) palette.surface else palette.surface.alpha(0);
}

fn accentInk(theme: *const Theme) Ink {
    return .{ .color = theme.palette().ink };
}

fn subtleInk(disabling: *const Disabled, theme: *const Theme) Ink {
    const palette = theme.palette();

    return .{ .color = if (disabling.on) palette.disabled else palette.subtle };
}

const Shape = struct {
    size: ButtonSize = .md,
    square: bool = false,

    fn sized(self: Shape, size: ButtonSize) Shape {
        return .{
            .size = size,
            .square = self.square,
        };
    }

    fn squared(self: Shape) Shape {
        return .{
            .size = self.size,
            .square = true,
        };
    }
};

fn Button(
    comptime body: anytype,
    comptime kind: Kind,
    comptime action: anytype,
    comptime disabled: anytype,
    comptime shape: Shape,
) type {
    return struct {
        const Self = @This();

        const is_square = shape.square or (body.len == 1 and isIcon(body[0]));
        const height = shape.size.height;
        const side: ?f32 = if (is_square) height else null;
        const across = space.m * height / tokens.height;

        const content = ui.row(body)
            .gap(space.s)
            .cross(.center)
            .padding(if (is_square) ui.Insets{} else ui.Insets.xy(across, 0))
            .frame(.{
            .width = side,
            .height = side,
            .min_height = height,
        });

        const surface = switch (kind) {
            .fill => part.face(content, part.accentOf, shape.size.radius),
            .ghost => part.face(content, ghostOf, shape.size.radius),
            .outline => part.outlined(content, hollowOf, part.outlineOf, shape.size.radius),
            .plain => part.outlined(content, part.sunkenOf, part.outlineOf, shape.size.radius),
        };

        const inkOf = switch (kind) {
            .fill => accentInk,
            .ghost, .plain => ink_zig.dimmed,
            .outline => subtleInk,
        };

        pub const view = part.part(
            disabled,
            inkOf,
            surface
                .scale(ui.animate(part.insetOf, tokens.spring))
                .onTap(part.guard)
                .onTap(action),
        );

        pub fn on(_: Self, comptime to: anytype) Button(body, kind, to, disabled, shape) {
            return .{};
        }

        pub fn disable(_: Self, comptime to: anytype) Button(body, kind, action, to, shape) {
            return .{};
        }

        pub fn size(_: Self, comptime to: ButtonSize) Button(body, kind, action, disabled, shape.sized(to)) {
            return .{};
        }

        pub fn square(_: Self) Button(body, kind, action, disabled, shape.squared()) {
            return .{};
        }
    };
}

pub fn button(comptime body: anytype) Button(body, .plain, part.nothing, part.never, .{}) {
    return .{};
}

pub fn ghostButton(comptime body: anytype) Button(body, .ghost, part.nothing, part.never, .{}) {
    return .{};
}

pub fn outlineButton(comptime body: anytype) Button(body, .outline, part.nothing, part.never, .{}) {
    return .{};
}

pub fn fillButton(comptime body: anytype) Button(body, .fill, part.nothing, part.never, .{}) {
    return .{};
}
