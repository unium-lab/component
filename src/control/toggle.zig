const ui = @import("ui");
const Color = ui.gfx.Color;

const Disabled = @import("../shared/disabled.zig").Disabled;
const ink = @import("../shared/ink.zig");
const part = @import("../shared/part.zig");
const tokens = @import("../design/tokens.zig");
const space = tokens.space;
const Theme = tokens.Theme;

pub const width: f32 = 38;
pub const height: f32 = 24;
pub const diameter: f32 = 18;
pub const inset: f32 = (height - diameter) / 2;

fn Toggle(
    comptime body: anytype,
    Target: type,
    comptime action: anytype,
    comptime disabled: anytype,
) type {
    return struct {
        const Self = @This();

        const knob = ui.shape(.circle)
            .fill(ui.animate(knobOf, tokens.motion))
            .frame(.{
                .width = diameter,
                .height = diameter,
            })
            .scale(ui.animate(part.shrinkOf, tokens.calm))
            .offset(ui.animate(placeOf, tokens.calm))
            .frame(.{
            .width = width,
            .height = height,
            .alignment = .left,
        });

        const track = part.outlined(
            knob,
            part.Switched(Target).fillOf,
            part.Switched(Target).edgeOf,
            height / 2,
        );

        const shown = if (body.len == 0)
            track
        else
            ui.row(.{
                ui.row(body)
                    .gap(space.s)
                    .flex(1),
                track,
            })
                .gap(space.s)
                .cross(.center);

        pub const view = if (Target == void)
            @compileError("a toggle needs .bind")
        else
            part.part(disabled, ink.dimmed, shown
                .onTap(part.guard)
                .onTap(part.Switched(Target).flip)
                .onTap(action));

        pub fn bind(_: Self, comptime to: anytype) Toggle(body, @TypeOf(to), action, disabled) {
            return .{};
        }

        pub fn on(_: Self, comptime to: anytype) Toggle(body, Target, to, disabled) {
            return .{};
        }

        pub fn disable(_: Self, comptime to: anytype) Toggle(body, Target, action, to) {
            return .{};
        }

        fn knobOf(disabling: *const Disabled, owner: *const Target.Owner, theme: *const Theme) Color {
            const palette = theme.palette();
            const is_on = Target.get(owner);

            if (disabling.on) {
                return if (is_on)
                    palette.sunken
                else
                    palette.disabled;
            }

            return if (is_on) palette.ink else palette.subtle;
        }

        fn placeOf(owner: *const Target.Owner) ui.Point {
            return .{ .x = if (Target.get(owner)) width - inset - diameter else inset };
        }
    };
}

pub fn toggle(comptime body: anytype) Toggle(body, void, part.nothing, part.never) {
    return .{};
}
