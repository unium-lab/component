const ui = @import("ui");
const Color = ui.gfx.Color;

const icon = @import("../display/icon.zig").icon;
const ink = @import("../shared/ink.zig");
const part = @import("../shared/part.zig");
const tokens = @import("../design/tokens.zig");
const space = tokens.space;
const Theme = tokens.Theme;

pub const size = tokens.Role.body.lineHeight();

fn Checkbox(
    comptime body: anytype,
    Target: type,
    comptime action: anytype,
    comptime disabled: anytype,
) type {
    return struct {
        const Self = @This();

        const mark = icon(.check)
            .color(ui.animate(markOf, tokens.motion))
            .frame(.{
            .width = size,
            .height = size,
        });

        const box = part.outlined(
            mark,
            part.Switched(Target).fillOf,
            part.Switched(Target).edgeOf,
            tokens.radius.m,
        )
            .scale(ui.animate(part.shrinkOf, tokens.calm));

        pub const view = if (Target == void)
            @compileError("a checkbox needs .bind")
        else
            part.part(disabled, ink.dimmed, ui.row(.{box} ++ body)
                .gap(space.s)
                .onTap(part.guard)
                .onTap(part.Switched(Target).flip)
                .onTap(action));

        pub fn bind(_: Self, comptime to: anytype) Checkbox(body, @TypeOf(to), action, disabled) {
            return .{};
        }

        pub fn on(_: Self, comptime to: anytype) Checkbox(body, Target, to, disabled) {
            return .{};
        }

        pub fn disable(_: Self, comptime to: anytype) Checkbox(body, Target, action, to) {
            return .{};
        }

        fn markOf(owner: *const Target.Owner, theme: *const Theme) Color {
            const color = theme.palette().ink;

            return if (Target.get(owner)) color else color.alpha(0);
        }
    };
}

pub fn checkbox(comptime body: anytype) Checkbox(body, void, part.nothing, part.never) {
    return .{};
}
