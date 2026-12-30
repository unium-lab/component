const std = @import("std");
const ui = @import("ui");
const Color = ui.gfx.Color;

const disabled_zig = @import("../shared/disabled.zig");
const Disabled = disabled_zig.Disabled;
const Disabling = disabled_zig.Disabling;
const part = @import("../shared/part.zig");
const then = @import("../shared/then.zig");
const Outcome = then.Outcome;
const tokens = @import("../design/tokens.zig");
const Theme = tokens.Theme;

pub const height = tokens.Role.body.lineHeight();
pub const groove: f32 = 6;
pub const knob: f32 = 16;
pub const lifted: f32 = 20;
pub const stretched: f32 = 26;
pub const natural_width: f32 = 200;
pub const page: f32 = 10;

const Scale = struct {
    min: f32 = 0,
    max: f32 = 100,
    step: f32 = 1,

    fn ranged(self: Scale, min: f32, max: f32) Scale {
        return .{
            .min = min,
            .max = max,
            .step = self.step,
        };
    }

    fn stepped(self: Scale, by: f32) Scale {
        return .{
            .min = self.min,
            .max = self.max,
            .step = by,
        };
    }

    fn fractionOf(self: Scale, value: f32) f32 {
        return std.math.clamp((value - self.min) / (self.max - self.min), 0, 1);
    }

    fn snap(self: Scale, value: f32) f32 {
        const steps = @round((value - self.min) / self.step);

        return std.math.clamp(self.min + steps * self.step, self.min, self.max);
    }
};

fn Slider(
    Target: type,
    comptime action: anytype,
    comptime disabled: anytype,
    comptime scale: Scale,
    comptime width: f32,
) type {
    return struct {
        grab: ?f32 = null,
        direct: bool = false,

        const Self = @This();
        const travel = width - knob;

        const rest = ui.shape(.rectangle)
            .fill(ui.animate(restOf, tokens.motion))
            .radius(groove / 2)
            .frame(.{
            .width = width,
            .height = groove,
        });

        const filled = ui.shape(.rectangle)
            .fill(ui.animate(part.accentOf, tokens.motion))
            .radius(groove / 2)
            .frame(ui.animate(filledOf, paceOf));

        const handle = part.face(ui.shape(.rectangle)
            .fill(Color.transparent)
            .frame(ui.animate(handleOf, tokens.calm)), part.accentOf, lifted / 2)
            .frame(.{
                .width = stretched,
                .height = height,
            })
            .offset(ui.animate(placeOf, paceOf));

        pub const view = if (Target == void)
            @compileError("a slider needs .bind")
        else
            ui.provide(Disabling(disabled).ask, ui.stack(.{
                rest,
                filled,
                handle,
            })
                .alignment(.left)
                .frame(.{
                    .width = width,
                    .height = height,
                    .alignment = .left,
                })
                .onPointer(then.Then(Self, ui.input.Pointer, Target.Owner, drag, action).run)
                .onKey(then.Then(Self, ui.input.KeyPress, Target.Owner, press, action).run));

        pub fn bind(_: Self, comptime to: anytype) Slider(@TypeOf(to), action, disabled, scale, width) {
            return .{};
        }

        pub fn on(_: Self, comptime to: anytype) Slider(Target, to, disabled, scale, width) {
            return .{};
        }

        pub fn disable(_: Self, comptime to: anytype) Slider(Target, action, to, scale, width) {
            return .{};
        }

        pub fn range(
            _: Self,
            comptime min: f32,
            comptime max: f32,
        ) Slider(Target, action, disabled, scale.ranged(min, max), width) {
            if (min >= max) @compileError("the range of a slider goes up");

            return .{};
        }

        pub fn step(_: Self, comptime by: f32) Slider(Target, action, disabled, scale.stepped(by), width) {
            if (by <= 0) @compileError("the step of a slider is more than 0");

            return .{};
        }

        pub fn size(_: Self, comptime to: f32) Slider(Target, action, disabled, scale, to) {
            return .{};
        }

        fn drag(
            self: *Self,
            pointer: ui.input.Pointer,
            owner: *Target.Owner,
            disabling: *const Disabled,
        ) Outcome {
            if (pointer.button != .left or disabling.on) return .ignored;

            switch (pointer.phase) {
                .down => {
                    const off = pointer.at.x - centerOf(owner);
                    const is_on_knob = @abs(off) <= lifted / 2;
                    self.grab = if (is_on_knob) off else 0;
                    self.direct = is_on_knob;
                    if (is_on_knob) return .taken;
                },
                .move => {
                    if (self.grab == null) return .ignored;
                    self.direct = true;
                },
                .cancel, .up => {
                    self.grab = null;

                    return .taken;
                },
            }

            const fraction = (pointer.at.x - self.grab.? - knob / 2) / travel;

            return put(owner, scale.min + fraction * (scale.max - scale.min));
        }

        fn press(
            self: *Self,
            key: ui.input.KeyPress,
            owner: *Target.Owner,
            disabling: *const Disabled,
        ) Outcome {
            if (key.phase == .up or disabling.on) return .ignored;
            if (!key.modifiers.eql(.{})) return .ignored;

            const value = Target.get(owner);
            const next = switch (key.key) {
                .arrow_down, .arrow_left => value - scale.step,
                .arrow_right, .arrow_up => value + scale.step,
                .page_down => value - scale.step * page,
                .page_up => value + scale.step * page,
                .home => scale.min,
                .end => scale.max,
                else => return .ignored,
            };
            self.direct = false;

            return put(owner, next);
        }

        fn put(owner: *Target.Owner, value: f32) Outcome {
            const next = scale.snap(value);
            if (next == Target.get(owner)) return .taken;

            Target.set(owner, next);

            return .changed;
        }

        fn paceOf(self: *const Self) ui.motion.Motion {
            return if (self.direct) .instant else tokens.motion;
        }

        fn centerOf(owner: *const Target.Owner) f32 {
            return knob / 2 + travel * scale.fractionOf(Target.get(owner));
        }

        fn placeOf(owner: *const Target.Owner) ui.Point {
            return .{ .x = centerOf(owner) - stretched / 2 };
        }

        fn filledOf(owner: *const Target.Owner) ui.modifiers.FrameSize {
            return .{
                .width = centerOf(owner),
                .height = groove,
            };
        }

        fn handleOf(
            self: *const Self,
            disabling: *const Disabled,
            touch: *const ui.Interaction,
        ) ui.modifiers.FrameSize {
            if (self.grab != null) return .{
                .width = stretched,
                .height = lifted,
            };

            const side = if (touch.hovered and !disabling.on) lifted else knob;

            return .{
                .width = side,
                .height = side,
            };
        }

        fn restOf(theme: *const Theme) Color {
            return theme.palette().divider;
        }
    };
}

pub fn slider() Slider(void, part.nothing, part.never, .{}, natural_width) {
    return .{};
}
